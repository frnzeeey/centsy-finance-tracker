import 'dart:io';
import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/ledger/application/financial_summary_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_query_repository.dart';
import 'package:centsy_finance_tracker/features/profile/data/profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../support/fake_key_store.dart';

/// PRODUCT_REQUIREMENTS §7: dashboard figures in < 150 ms at 50k
/// transactions. Host run here; device run in integration_test.
///
/// Dataset: 50,000 transactions = 100,000 postings over two years, in an
/// encrypted file database opened the production way (background isolate).
const _budgetMs = 150;

Future<({int sheetMs, int flowMs, int integrityMs, int ledgerCheckMs})>
seedAndMeasure(CentsyDatabase db) async {
  final clock = FixedClock(1763700000000);
  final ids = UuidV7Generator(clock: clock);
  final profile = await ProfileRepository(
    db,
    clock: clock,
    ids: ids,
  ).createProfile();
  final rng = Random(42);
  final now = clock.nowMillis();

  final accounts = List.generate(10, (_) => ids.newId());
  final categories = List.generate(15, (_) => ids.newId());
  await db.batch((b) {
    for (final (i, a) in accounts.indexed) {
      b.customStatement(
        'INSERT INTO accounts (id, profile_id, name, kind, account_class, currency_code, '
        'is_spendable, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          a,
          profile,
          'A$i',
          i < 8 ? 'bank' : 'credit_card',
          i < 8 ? 'asset' : 'liability',
          'PHP',
          i < 5 ? 1 : 0,
          now,
          now,
        ],
      );
    }
    for (final (i, c) in categories.indexed) {
      b.customStatement(
        'INSERT INTO categories (id, profile_id, name, kind, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)',
        [c, profile, 'C$i', i < 12 ? 'expense' : 'income', now, now],
      );
    }
  });

  for (var chunk = 0; chunk < 10; chunk++) {
    await db.batch((b) {
      for (var i = 0; i < 5000; i++) {
        final tx = ids.newId();
        final d = CalendarDate(
          2025 + rng.nextInt(2),
          rng.nextInt(12) + 1,
          rng.nextInt(28) + 1,
        );
        final cat = rng.nextInt(categories.length);
        final amount = rng.nextInt(500000) + 1;
        final signed = cat < 12 ? -amount : amount; // expense out, income in
        b
          ..customStatement(
            'INSERT INTO transactions (id, profile_id, type, occurred_on, created_at, updated_at) '
            'VALUES (?, ?, ?, ?, ?, ?)',
            [tx, profile, cat < 12 ? 'expense' : 'income', d.toIso(), now, now],
          )
          ..customStatement(
            'INSERT INTO ledger_entries (id, transaction_id, line_no, account_id, '
            'amount_minor, currency_code, occurred_on, is_live) '
            'VALUES (?, ?, 0, ?, ?, ?, ?, 1)',
            [
              ids.newId(),
              tx,
              accounts[rng.nextInt(accounts.length)],
              signed,
              'PHP',
              d.toIso(),
            ],
          )
          ..customStatement(
            'INSERT INTO ledger_entries (id, transaction_id, line_no, category_id, '
            'amount_minor, currency_code, occurred_on, is_live) '
            'VALUES (?, ?, 1, ?, ?, ?, ?, 1)',
            [ids.newId(), tx, categories[cat], -signed, 'PHP', d.toIso()],
          );
      }
    });
  }

  final summary = FinancialSummaryService(LedgerQueryRepository(db));
  final today = CalendarDate(2026, 11, 21);
  final month = DatePeriod.month(2026, 11);

  // Warm up, then take the median of 7 runs.
  await summary.balanceSheet(profile, asOf: today);
  await summary.cashFlow(profile, month);
  int median(List<int> xs) => (xs..sort())[xs.length ~/ 2];
  final sheet = <int>[];
  final flow = <int>[];
  for (var i = 0; i < 7; i++) {
    final sw = Stopwatch()..start();
    await summary.balanceSheet(profile, asOf: today);
    sheet.add(sw.elapsedMilliseconds);
    sw.reset();
    await summary.cashFlow(profile, month, rollUpToParent: true);
    flow.add(sw.elapsedMilliseconds);
  }
  final checker = LedgerIntegrityService(db);
  final sw = Stopwatch()..start();
  final full = await checker.check();
  final fullMs = sw.elapsedMilliseconds;
  sw.reset();
  final ledger = await checker.check(depth: IntegrityCheckDepth.ledgerOnly);
  final ledgerMs = sw.elapsedMilliseconds;
  if (!full.isHealthy || !ledger.isHealthy) {
    throw StateError('benchmark data unhealthy: $full');
  }
  return (
    sheetMs: median(sheet),
    flowMs: median(flow),
    integrityMs: fullMs,
    ledgerCheckMs: ledgerMs,
  );
}

void main() {
  test(
    'dashboard figures at 50k transactions / 100k postings',
    () async {
      final dir = Directory.systemTemp.createTempSync('centsy_bench_');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // best effort on Windows
        }
      });
      final db = await CentsyDatabase.open(
        File(p.join(dir.path, 'bench.db')),
        FakeKeyStore(),
      );
      addTearDown(db.close);

      final r = await seedAndMeasure(db);
      expect(
        await db
            .customSelect('SELECT count(*) AS c FROM ledger_entries')
            .getSingle()
            .then((x) => x.read<int>('c')),
        100000,
      );
      // ignore: avoid_print
      print(
        'BENCH host: balanceSheet=${r.sheetMs}ms cashFlow(month)=${r.flowMs}ms '
        '(budget ${_budgetMs}ms combined), integrity full=${r.integrityMs}ms '
        'ledgerOnly=${r.ledgerCheckMs}ms',
      );
      expect(r.sheetMs + r.flowMs, lessThan(_budgetMs));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
