// On-device checks for the encrypted Centsy database (Android / Windows).
//
// Run twice to prove persistence across process restarts:
//   flutter test integration_test/database_test.dart -d <device> --no-uninstall
//     --dart-define=DB_TEST_RESET=true --dart-define=DB_TEST_EXPECT_RUN=1
//   flutter test integration_test/database_test.dart -d <device> --no-uninstall
//     --dart-define=DB_TEST_EXPECT_RUN=2
// --no-uninstall matters on Android: the default uninstall wipes app data.
import 'dart:convert';
import 'dart:io';

import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../test/features/ledger/calculation_benchmark_test.dart' as bench;

const _reset = bool.fromEnvironment('DB_TEST_RESET');
const _expectRun = int.fromEnvironment('DB_TEST_EXPECT_RUN');
const _keyName = 'centsy.integration_test.db.key';
const _profile = '00000000-0000-7000-8000-000000000001';
const _cash = '00000000-0000-7000-8000-000000000002';
const _food = '00000000-0000-7000-8000-000000000003';
const _t = 1763700000000;

String _id(String prefix, int n) =>
    '$prefix-0000-7000-8000-${n.toString().padLeft(12, '0')}';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late File file;
  late DatabaseKeyStore keyStore;

  setUpAll(() async {
    // Separate file and key name: never touches a real Centsy database.
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    )..createSync(recursive: true);
    file = File(p.join(dir.path, 'centsy_test.db'));
    const storage = FlutterSecureStorage();
    keyStore = SecureStorageDatabaseKeyStore(
      storage: storage,
      keyName: _keyName,
    );
    if (_reset) {
      for (final f in dir.listSync(recursive: true)) {
        if (f is File) f.deleteSync();
      }
      await storage.delete(key: _keyName);
    }
  });

  testWidgets('environment report', (tester) async {
    final db = sqlite3.openInMemory();
    final mc = db.select('SELECT sqlite3mc_version() AS v').single['v'];
    db.close();
    debugPrint(
      'DBTEST env: ${Platform.operatingSystem} '
      '${Platform.operatingSystemVersion} | $mc | '
      'sqlite=${sqlite3.version.libVersion}',
    );
  });

  testWidgets('persists across launches (key from real secure storage)', (
    tester,
  ) async {
    final db = await CentsyDatabase.open(file, keyStore);
    final row = await (db.select(
      db.appSettingTable,
    )..where((t) => t.key.equals('test.run_counter'))).getSingleOrNull();
    final run = row == null ? 1 : int.parse(row.value) + 1;
    await db
        .into(db.appSettingTable)
        .insertOnConflictUpdate(
          AppSettingTableCompanion.insert(
            key: 'test.run_counter',
            scope: 'device',
            value: '$run',
            updatedAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
    await db.close();
    debugPrint('DBTEST run number: $run');
    if (_expectRun != 0) expect(run, _expectRun);
  });

  testWidgets('file on disk is encrypted', (tester) async {
    final bytes = file.readAsBytesSync();
    expect(latin1.decode(bytes.sublist(0, 16)), isNot('SQLite format 3\u0000'));
    expect(latin1.decode(bytes).contains('test.run_counter'), isFalse);
  });

  testWidgets('schema rules enforced on device', (tester) async {
    final db = await CentsyDatabase.open(file, keyStore);
    addTearDown(db.close);
    await db.customStatement('DELETE FROM transactions');
    await db.customStatement(
      'INSERT OR IGNORE INTO profiles (id, created_at, updated_at, '
      'base_currency) VALUES (?, ?, ?, ?)',
      [_profile, _t, _t, 'PHP'],
    );
    await db.customStatement(
      'INSERT OR IGNORE INTO accounts (id, profile_id, name, kind, '
      'account_class, currency_code, created_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [_cash, _profile, 'Cash', 'cash', 'asset', 'PHP', _t, _t],
    );
    await db.customStatement(
      'INSERT OR IGNORE INTO categories (id, profile_id, name, kind, '
      'created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)',
      [_food, _profile, 'Food', 'expense', _t, _t],
    );

    // Trigger check on device: wrong-currency posting is rejected.
    final probe = _id('aaaaaaaa', 1);
    await db.customStatement(
      'INSERT INTO transactions (id, profile_id, type, occurred_on, '
      'created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)',
      [probe, _profile, 'expense', '2026-11-21', _t, _t],
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO ledger_entries (id, transaction_id, line_no, account_id, '
        'amount_minor, currency_code, occurred_on, is_live) '
        'VALUES (?, ?, 0, ?, -100, ?, ?, 1)',
        [_id('bbbbbbbb', 1), probe, _cash, 'USD', '2026-11-21'],
      ),
      throwsA(predicate((e) => '$e'.contains('currency'))),
    );
    await db.customStatement('DELETE FROM transactions');
  });

  testWidgets(
    'benchmark: dashboard figures at 50k transactions',
    (tester) async {
      final benchFile = File(p.join(file.parent.path, 'bench.db'));
      for (final f in file.parent.listSync()) {
        if (f is File && p.basename(f.path).startsWith('bench.db')) {
          f.deleteSync();
        }
      }
      final db = await CentsyDatabase.open(benchFile, keyStore);
      addTearDown(db.close);
      final sw = Stopwatch()..start();
      final r = await bench.seedAndMeasure(db);
      debugPrint(
        'DBTEST bench: seed 50k txns/100k entries=${sw.elapsedMilliseconds}ms, '
        'balanceSheet=${r.sheetMs}ms, cashFlow(month)=${r.flowMs}ms, '
        'integrity full=${r.integrityMs}ms ledgerOnly=${r.ledgerCheckMs}ms',
      );
      expect(r.sheetMs + r.flowMs, lessThan(150));
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
