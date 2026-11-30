import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../drift/centsy/generated/schema.dart';

const t0 = 1763700000000;
const profileId = '00000000-0000-7000-8000-000000000001';

String uid(int n) => '00000000-0000-7000-8000-${n.toString().padLeft(12, '0')}';

CentsyDatabase openTestDb() =>
    CentsyDatabase(NativeDatabase.memory(setup: configureConnection));

/// Fails with a SQLite constraint/trigger error, optionally containing [msg].
Matcher rejects([String msg = '']) => throwsA(
  isA<SqliteException>().having((e) => e.toString(), 'message', contains(msg)),
);

extension on CentsyDatabase {
  Future<void> put(String table, Map<String, Object?> row) {
    final cols = row.keys.join(', ');
    final marks = List.filled(row.length, '?').join(', ');
    return customStatement(
      'INSERT INTO $table ($cols) VALUES ($marks)',
      row.values.toList(),
    );
  }

  Future<void> profile() => put('profiles', {
    'id': profileId,
    'created_at': t0,
    'updated_at': t0,
    'base_currency': 'PHP',
  });

  Future<void> account(
    int n, {
    String kind = 'cash',
    String cls = 'asset',
    String currency = 'PHP',
    Map<String, Object?> extra = const {},
  }) => put('accounts', {
    'id': uid(n),
    'profile_id': profileId,
    'name': 'Account $n',
    'kind': kind,
    'account_class': cls,
    'currency_code': currency,
    'created_at': t0,
    'updated_at': t0,
    ...extra,
  });

  Future<void> category(
    int n, {
    String kind = 'expense',
    String? systemKey,
    int? parent,
    Map<String, Object?> extra = const {},
  }) => put('categories', {
    'id': uid(n),
    'profile_id': profileId,
    'name': 'Category $n',
    'kind': kind,
    'system_key': systemKey,
    'parent_id': parent == null ? null : uid(parent),
    'created_at': t0,
    'updated_at': t0,
    ...extra,
  });

  Future<void> txn(
    int n, {
    String type = 'expense',
    Map<String, Object?> extra = const {},
  }) => put('transactions', {
    'id': uid(n),
    'profile_id': profileId,
    'type': type,
    'occurred_on': '2026-11-21',
    'created_at': t0,
    'updated_at': t0,
    ...extra,
  });

  Future<void> entry(
    int n, {
    required int txn,
    int line = 0,
    int? account,
    int? category,
    int amount = 100,
    String currency = 'PHP',
    String? clearStatus,
    int? reconciliation,
  }) => put('ledger_entries', {
    'id': uid(n),
    'transaction_id': uid(txn),
    'line_no': line,
    'account_id': account == null ? null : uid(account),
    'category_id': category == null ? null : uid(category),
    'amount_minor': amount,
    'currency_code': currency,
    'clear_status': ?clearStatus,
    'reconciliation_id': reconciliation == null ? null : uid(reconciliation),
    'occurred_on': '2026-11-21',
    'is_live': 1,
  });

  Future<void> reconciliation(
    int n, {
    required int account,
    String status = 'in_progress',
    String statementOn = '2026-11-30',
  }) => put('reconciliations', {
    'id': uid(n),
    'profile_id': profileId,
    'account_id': uid(account),
    'statement_on': statementOn,
    'statement_balance_minor': 0,
    'status': status,
    'completed_at': status == 'completed' ? t0 : null,
    'created_at': t0,
    'updated_at': t0,
  });

  Future<int> count(String table) async => (await customSelect(
    'SELECT count(*) AS c FROM $table',
  ).getSingle()).read<int>('c');
}

void main() {
  late CentsyDatabase db;

  setUp(() async {
    db = openTestDb();
    await db.profile();
  });
  tearDown(() => db.close());

  group('schema', () {
    test('code matches the latest committed snapshot', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final connection = await verifier.schemaAt(
        CentsyDatabase.latestSchemaVersion,
      );
      connection.rawDatabase.execute('PRAGMA foreign_keys = ON');
      final fromSnapshot = CentsyDatabase(connection.newConnection());
      addTearDown(fromSnapshot.close);
      await verifier.migrateAndValidate(
        fromSnapshot,
        CentsyDatabase.latestSchemaVersion,
      );
    });

    // Drift's validator compares columns but not CHECK constraints or
    // triggers, so also compare the exact schema SQL.
    test(
      'snapshot SQL (tables, CHECKs, indexes, triggers) equals code',
      () async {
        Future<Map<String, String>> schemaSql(CentsyDatabase d) async {
          final rows = await d
              .customSelect(
                'SELECT type, name, sql FROM sqlite_master '
                "WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'",
              )
              .get();
          return {
            for (final r in rows)
              // Canonical form: drift's writers differ in identifier quoting
              // and whitespace; the content itself must be identical.
              '${r.read<String>('type')}:${r.read<String>('name')}': r
                  .read<String>('sql')
                  .replaceAll(RegExp(r'[\s"]'), '')
                  .toLowerCase(),
          };
        }

        final verifier = SchemaVerifier(GeneratedHelper());
        final connection = await verifier.schemaAt(
          CentsyDatabase.latestSchemaVersion,
        );
        connection.rawDatabase.execute('PRAGMA foreign_keys = ON');
        final fromSnapshot = CentsyDatabase(connection.newConnection());
        addTearDown(fromSnapshot.close);

        final expected = await schemaSql(fromSnapshot);
        final actual = await schemaSql(db);
        expect(actual.keys.toSet(), expected.keys.toSet());
        for (final k in expected.keys) {
          expect(actual[k], expected[k], reason: k);
        }
        expect(
          actual.keys.where((k) => k.startsWith('trigger:')),
          hasLength(66), // 36 integrity rules + 30 sync capture (v10)
        );
      },
    );

    test('fresh database validates against the Dart definition', () async {
      await db.validateDatabaseSchema();
    });

    test('foreign keys are on; refuses a connection without them', () async {
      final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fk.data.values.first, 1);

      final noFk = CentsyDatabase(NativeDatabase.memory());
      addTearDown(noFk.close);
      await expectLater(noFk.customSelect('SELECT 1').get(), throwsStateError);
    });

    test('currencies are seeded from the engine registry', () async {
      final rows = await db.select(db.currencyTable).get();
      expect(
        rows.map((r) => r.code).toSet(),
        Currencies.all.map((c) => c.code).toSet(),
      );
      final php = rows.singleWhere((r) => r.code == 'PHP');
      expect((php.exponent, php.symbol), (2, '₱'));
    });

    test('each open restores the registry and writes nothing when it is '
        'unchanged (M7.3)', () async {
      final dir = Directory.systemTemp.createTempSync('centsy_cur_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File(p.join(dir.path, 'c.db'));
      CentsyDatabase open() =>
          CentsyDatabase(NativeDatabase(file, setup: configureConnection));

      var d = open();
      await d.customSelect('SELECT 1').get();
      await d.customStatement(
        "UPDATE currencies SET symbol = 'P', name = 'x' WHERE code = 'PHP'",
      );
      await d.customStatement("DELETE FROM currencies WHERE code = 'JPY'");
      await d.close();

      d = open();
      final rows = await d.select(d.currencyTable).get();
      expect(rows.map((r) => r.code).toSet(), {
        for (final c in Currencies.all) c.code,
      });
      final php = rows.singleWhere((r) => r.code == 'PHP');
      expect(
        (php.symbol, php.name),
        (Currencies.php.symbol, Currencies.php.name),
      );
      await d.close();

      // An unchanged registry: opening writes no row (an upsert of every
      // currency cost 1 s per start at 50,000 transactions).
      d = open();
      addTearDown(d.close);
      final changes = await d
          .customSelect('SELECT total_changes() AS n')
          .getSingle();
      expect(changes.read<int>('n'), 0);
    });

    test('typed access: enums round-trip through codes', () async {
      await db.account(1, kind: 'credit_card', cls: 'liability');
      final row = await db.select(db.accountTable).getSingle();
      expect(row.kind, AccountKind.creditCard);
      expect(row.accountClass, AccountClass.liability);
      expect(row.isArchived, isFalse);
      expect(row.includeInNetWorth, isTrue);
      expect(row.version, 1);
    });
  });

  group('enum CHECKs match the engine enums exactly', () {
    test('account kinds (with their class)', () async {
      var n = 100;
      for (final k in AccountKind.values) {
        await db.account(n++, kind: k.code, cls: k.accountClass.code);
      }
      await expectLater(db.account(n++, kind: 'bogus'), rejects());
      await expectLater(db.account(n++, cls: 'equity'), rejects());
    });

    test('category kinds', () async {
      await db.category(1, kind: 'income');
      await db.category(2, kind: 'expense');
      var n = 10;
      for (final key in SystemCategoryKey.values) {
        await db.category(n++, kind: 'equity', systemKey: key.code);
      }
      await expectLater(db.category(3, kind: 'transfer'), rejects());
    });

    test('transaction types and statuses', () async {
      var n = 1;
      for (final t in TransactionType.values) {
        if (t == TransactionType.refund) continue; // needs no refund_of_id
        await db.txn(n++, type: t.code);
      }
      await db.txn(n++, type: 'refund');
      for (final s in TransactionStatus.values) {
        await db.txn(n++, extra: {'status': s.code});
      }
      await expectLater(db.txn(n++, type: 'bogus'), rejects());
      await expectLater(db.txn(n++, extra: {'status': 'void'}), rejects());
    });

    test('clear statuses', () async {
      await db.account(1);
      await db.category(2);
      await db.txn(3);
      var n = 10;
      await db.reconciliation(4, account: 1, status: 'completed');
      for (final s in ClearStatus.values) {
        await db.entry(
          n++,
          txn: 3,
          line: n,
          account: 1,
          clearStatus: s.code,
          reconciliation: s == ClearStatus.reconciled ? 4 : null,
        );
      }
      await expectLater(
        db.entry(n++, txn: 3, line: n, account: 1, clearStatus: 'void'),
        rejects(),
      );
    });
  });

  group('common columns', () {
    test(
      'id must be 36 chars; updated_at >= created_at; version >= 1',
      () async {
        await expectLater(
          db.put('categories', {
            'id': 'short',
            'profile_id': profileId,
            'name': 'x',
            'kind': 'expense',
            'created_at': t0,
            'updated_at': t0,
          }),
          rejects(),
        );
        await expectLater(
          db.category(1, extra: {'updated_at': t0 - 1}),
          rejects(),
        );
        await expectLater(db.category(2, extra: {'version': 0}), rejects());
      },
    );

    test('names must be non-blank and bounded', () async {
      await expectLater(db.category(1, extra: {'name': '   '}), rejects());
      await expectLater(db.category(2, extra: {'name': 'x' * 101}), rejects());
    });
  });

  group('accounts', () {
    test('kind and class must agree', () async {
      await expectLater(
        db.account(1, kind: 'credit_card', cls: 'asset'),
        rejects(),
      );
      await expectLater(
        db.account(2, kind: 'cash', cls: 'liability'),
        rejects(),
      );
    });

    test('credit fields only on credit cards, and in range', () async {
      await db.account(
        1,
        kind: 'credit_card',
        cls: 'liability',
        extra: {
          'credit_limit_minor': 5000000,
          'statement_day': 15,
          'due_day': 5,
        },
      );
      await expectLater(
        db.account(2, extra: {'credit_limit_minor': 1}),
        rejects(),
      );
      await expectLater(
        db.account(
          3,
          kind: 'credit_card',
          cls: 'liability',
          extra: {'due_day': 32},
        ),
        rejects(),
      );
      await expectLater(
        db.account(
          4,
          kind: 'credit_card',
          cls: 'liability',
          extra: {'credit_limit_minor': -1},
        ),
        rejects(),
      );
    });

    test('unknown profile or currency rejected (FK)', () async {
      await expectLater(db.account(1, currency: 'XXX'), rejects());
      await expectLater(
        db.put('accounts', {
          'id': uid(2),
          'profile_id': uid(999),
          'name': 'x',
          'kind': 'cash',
          'account_class': 'asset',
          'currency_code': 'PHP',
          'created_at': t0,
          'updated_at': t0,
        }),
        rejects(),
      );
    });

    test('currency and class immutable once the account has entries', () async {
      await db.account(1);
      await db.account(2); // unused
      await db.customStatement(
        "UPDATE accounts SET currency_code = 'USD' WHERE id = ?",
        [uid(2)],
      );
      await db.category(3);
      await db.txn(4);
      await db.entry(5, txn: 4, account: 1, amount: -100);
      await db.entry(6, txn: 4, line: 1, category: 3, amount: 100);
      await expectLater(
        db.customStatement(
          "UPDATE accounts SET currency_code = 'USD' WHERE id = ?",
          [uid(1)],
        ),
        rejects('immutable'),
      );
      await expectLater(
        db.customStatement(
          "UPDATE accounts SET kind = 'loan', account_class = 'liability' WHERE id = ?",
          [uid(1)],
        ),
        rejects('immutable'),
      );
      // Other fields remain editable.
      await db.customStatement(
        "UPDATE accounts SET name = 'Wallet' WHERE id = ?",
        [uid(1)],
      );
      // Same-class kind change is allowed.
      await db.customStatement(
        "UPDATE accounts SET kind = 'bank' WHERE id = ?",
        [uid(1)],
      );
    });

    test('an account with entries cannot be hard-deleted (FK)', () async {
      await db.account(1);
      await db.category(2);
      await db.txn(3);
      await db.entry(4, txn: 3, account: 1);
      await expectLater(
        db.customStatement('DELETE FROM accounts WHERE id = ?', [uid(1)]),
        rejects(),
      );
    });
  });

  group('categories', () {
    test(
      'equity iff system category; system keys unique per profile',
      () async {
        await expectLater(db.category(1, kind: 'equity'), rejects());
        await expectLater(db.category(2, systemKey: 'adjustment'), rejects());
        await db.category(3, kind: 'equity', systemKey: 'adjustment');
        await expectLater(
          db.category(4, kind: 'equity', systemKey: 'adjustment'),
          rejects(),
        );
      },
    );

    test('one level of nesting, same kind, non-system parent', () async {
      await db.category(1);
      await db.category(2, parent: 1);
      await expectLater(db.category(3, parent: 2), rejects('invalid parent'));
      await db.category(4, kind: 'income');
      await expectLater(db.category(5, parent: 4), rejects('invalid parent'));
      await db.category(6, kind: 'equity', systemKey: 'opening_balance');
      await expectLater(
        db.category(7, kind: 'equity', systemKey: 'fx_clearing', parent: 6),
        rejects(),
      );
      await expectLater(
        db.customStatement('UPDATE categories SET parent_id = ? WHERE id = ?', [
          uid(1),
          uid(1),
        ]),
        rejects(),
      );
    });

    test('a parent with children cannot itself become a child', () async {
      await db.category(1);
      await db.category(2, parent: 1);
      await db.category(3);
      await expectLater(
        db.customStatement('UPDATE categories SET parent_id = ? WHERE id = ?', [
          uid(3),
          uid(1),
        ]),
        rejects('invalid parent'),
      );
    });

    test('kind immutable once used by entries or children', () async {
      await db.category(1);
      await db.customStatement(
        "UPDATE categories SET kind = 'income' WHERE id = ?",
        [uid(1)],
      );
      await db.category(2);
      await db.category(3, parent: 2);
      await expectLater(
        db.customStatement(
          "UPDATE categories SET kind = 'income' WHERE id = ?",
          [uid(2)],
        ),
        rejects('immutable'),
      );
      await db.account(4);
      await db.category(5);
      await db.txn(6);
      await db.entry(7, txn: 6, category: 5);
      await expectLater(
        db.customStatement(
          "UPDATE categories SET kind = 'income' WHERE id = ?",
          [uid(5)],
        ),
        rejects('immutable'),
      );
    });

    test(
      'system categories cannot be deleted, soft-deleted or re-keyed',
      () async {
        await db.category(1, kind: 'equity', systemKey: 'opening_balance');
        await expectLater(
          db.customStatement('DELETE FROM categories WHERE id = ?', [uid(1)]),
          rejects('system categories'),
        );
        await expectLater(
          db.customStatement(
            'UPDATE categories SET deleted_at = ? WHERE id = ?',
            [t0, uid(1)],
          ),
          rejects('system categories'),
        );
        await expectLater(
          db.customStatement(
            "UPDATE categories SET system_key = 'adjustment' WHERE id = ?",
            [uid(1)],
          ),
          rejects('system categories'),
        );
        // Renaming is fine.
        await db.customStatement(
          "UPDATE categories SET name = 'Opening' WHERE id = ?",
          [uid(1)],
        );
      },
    );
  });

  group('transactions', () {
    test('occurred_on must be a real YYYY-MM-DD date', () async {
      var n = 1;
      for (final ok in ['2026-11-21', '2024-02-29', '2000-01-01']) {
        await db.txn(n++, extra: {'occurred_on': ok});
      }
      for (final bad in [
        '2026-02-30',
        '2025-02-29',
        '2026-13-01',
        '2026-1-01',
        '2026-11-21T00:00',
        '21/11/2026',
        '',
      ]) {
        await expectLater(
          db.txn(n++, extra: {'occurred_on': bad}),
          rejects(),
          reason: bad,
        );
      }
    });

    test('occurred_time must be HH:MM', () async {
      await db.txn(1, extra: {'occurred_time': '23:59'});
      await db.txn(2, extra: {'occurred_time': '00:00'});
      for (final bad in ['24:00', '9:05', '12:60', '12:00:00']) {
        await expectLater(
          db.txn(10 + bad.length, extra: {'occurred_time': bad}),
          rejects(),
          reason: bad,
        );
      }
    });

    test('refund link only on refunds, never to itself, must exist', () async {
      await db.txn(1);
      await db.txn(2, type: 'refund', extra: {'refund_of_id': uid(1)});
      await expectLater(db.txn(3, extra: {'refund_of_id': uid(1)}), rejects());
      await expectLater(
        db.txn(4, type: 'refund', extra: {'refund_of_id': uid(4)}),
        rejects(),
      );
      await expectLater(
        db.txn(5, type: 'refund', extra: {'refund_of_id': uid(999)}),
        rejects(),
      );
    });

    test('deleting a transaction cascades to its entries', () async {
      await db.account(1);
      await db.category(2);
      await db.txn(3);
      await db.entry(4, txn: 3, account: 1, amount: -100);
      await db.entry(5, txn: 3, line: 1, category: 2, amount: 100);
      expect(await db.count('ledger_entries'), 2);
      await db.customStatement('DELETE FROM transactions WHERE id = ?', [
        uid(3),
      ]);
      expect(await db.count('ledger_entries'), 0);
    });
  });

  group('ledger entries', () {
    setUp(() async {
      await db.account(1);
      await db.account(2, currency: 'USD');
      await db.category(3);
      await db.txn(4);
    });

    test('exactly one of account or category', () async {
      await expectLater(db.entry(10, txn: 4), rejects());
      await expectLater(
        db.entry(11, txn: 4, account: 1, category: 3),
        rejects(),
      );
    });

    test('zero amounts rejected', () async {
      await expectLater(db.entry(10, txn: 4, account: 1, amount: 0), rejects());
    });

    test('account postings must match the account currency', () async {
      await db.entry(10, txn: 4, account: 2, currency: 'USD');
      await expectLater(
        db.entry(11, txn: 4, line: 1, account: 2, currency: 'PHP'),
        rejects('currency'),
      );
      await expectLater(
        db.customStatement(
          "UPDATE ledger_entries SET currency_code = 'PHP' WHERE id = ?",
          [uid(10)],
        ),
        rejects('currency'),
      );
      await expectLater(
        db.customStatement(
          'UPDATE ledger_entries SET account_id = ? WHERE id = ?',
          [uid(1), uid(10)],
        ),
        rejects('currency'),
      );
    });

    test('category postings cannot be cleared', () async {
      await expectLater(
        db.entry(10, txn: 4, category: 3, clearStatus: 'cleared'),
        rejects(),
      );
    });

    test('line numbers unique per transaction', () async {
      await db.entry(10, txn: 4, account: 1);
      await expectLater(db.entry(11, txn: 4, account: 1), rejects());
    });

    test('date / live copies must match the transaction', () async {
      Future<void> raw(String on, int live) => db.put('ledger_entries', {
        'id': uid(20),
        'transaction_id': uid(4),
        'line_no': 0,
        'account_id': uid(1),
        'amount_minor': 1,
        'currency_code': 'PHP',
        'occurred_on': on,
        'is_live': live,
      });
      await expectLater(raw('2026-11-20', 1), rejects('must match'));
      await expectLater(raw('2026-11-21', 0), rejects('must match'));
      await raw('2026-11-21', 1);
      await expectLater(
        db.customStatement(
          "UPDATE ledger_entries SET occurred_on = '2026-01-01' WHERE id = ?",
          [uid(20)],
        ),
        rejects('must match'),
      );
      await expectLater(
        db.customStatement(
          'UPDATE ledger_entries SET is_live = 0 WHERE id = ?',
          [uid(20)],
        ),
        rejects('must match'),
      );
    });

    test('transaction date and deletion propagate to its entries', () async {
      await db.entry(10, txn: 4, account: 1, amount: -100);
      await db.entry(11, txn: 4, line: 1, category: 3, amount: 100);
      Future<Set<String>> copies() async => {
        for (final r
            in await db
                .customSelect(
                  "SELECT occurred_on || ':' || is_live AS v FROM ledger_entries",
                )
                .get())
          r.read<String>('v'),
      };
      expect(await copies(), {'2026-11-21:1'});
      await db.customStatement(
        "UPDATE transactions SET occurred_on = '2026-12-01' WHERE id = ?",
        [uid(4)],
      );
      expect(await copies(), {'2026-12-01:1'});
      await db.customStatement(
        'UPDATE transactions SET deleted_at = ? WHERE id = ?',
        [t0, uid(4)],
      );
      expect(await copies(), {'2026-12-01:0'});
      await db.customStatement(
        'UPDATE transactions SET deleted_at = NULL WHERE id = ?',
        [uid(4)],
      );
      expect(await copies(), {'2026-12-01:1'});
    });

    test(
      'balance and category queries use the partial covering indexes',
      () async {
        Future<String> plan(String sql) async =>
            (await db.customSelect('EXPLAIN QUERY PLAN $sql').get())
                .map((r) => r.read<String>('detail'))
                .join(' | ');
        expect(
          await plan(
            'SELECT e.account_id, a.currency_code, SUM(e.amount_minor) '
            'FROM accounts a JOIN ledger_entries e ON e.account_id = a.id '
            "WHERE a.profile_id = 'p' AND e.is_live = 1 "
            "AND e.account_id IS NOT NULL AND e.occurred_on <= '2026-11-21' "
            'GROUP BY e.account_id',
          ),
          contains('COVERING INDEX ledger_entries_live_account_balance'),
        );
        expect(
          await plan(
            'SELECT e.category_id, e.currency_code, SUM(e.amount_minor) '
            'FROM ledger_entries e WHERE e.is_live = 1 '
            'AND e.category_id IS NOT NULL '
            "AND e.occurred_on BETWEEN '2026-11-01' AND '2026-11-30' "
            "AND +e.category_id IN (SELECT id FROM categories WHERE profile_id = 'p') "
            'GROUP BY e.category_id, e.currency_code',
          ),
          contains('ledger_entries_live_category_period'),
        );
      },
    );

    test('64-bit amounts round-trip', () async {
      const max = 9223372036854775807;
      const min = -9223372036854775807 - 1;
      await db.entry(10, txn: 4, account: 1, amount: max);
      await db.entry(11, txn: 4, line: 1, category: 3, amount: min);
      final rows = await (db.select(
        db.ledgerEntryTable,
      )..orderBy([(e) => OrderingTerm(expression: e.lineNo)])).get();
      expect(rows.map((r) => r.amountMinor), [max, min]);
    });
  });

  group('budgets (v2)', () {
    const budget = 30;
    Future<void> addBudget({
      String period = 'monthly',
      String startsOn = '2026-11-01',
      String currency = 'PHP',
      String name = 'Monthly',
    }) => db.put('budgets', {
      'id': uid(budget),
      'profile_id': profileId,
      'name': name,
      'period_type': period,
      'starts_on': startsOn,
      'currency_code': currency,
      'created_at': t0,
      'updated_at': t0,
    });
    Future<void> line(int n, int category, {int limit = 1000}) =>
        db.put('budget_lines', {
          'id': uid(n),
          'budget_id': uid(budget),
          'category_id': uid(category),
          'limit_minor': limit,
          'created_at': t0,
          'updated_at': t0,
        });

    setUp(() async {
      await db.category(1); // Food
      await db.category(2, parent: 1); // Dining
      await db.category(3, parent: 1); // Groceries
      await db.category(4); // Transport
      await db.category(5, kind: 'income');
      await db.category(6, kind: 'equity', systemKey: 'opening_balance');
    });

    test('period, start date and name are checked', () async {
      await expectLater(addBudget(period: 'yearly'), rejects());
      await expectLater(addBudget(startsOn: '2026-02-30'), rejects());
      await expectLater(addBudget(startsOn: 'soon'), rejects());
      await expectLater(addBudget(name: '  '), rejects());
      await expectLater(addBudget(currency: 'XXX'), rejects());
      await addBudget();
      final row = await db.select(db.budgetTable).getSingle();
      expect(row.periodType, BudgetPeriodType.monthly);
      expect((row.rollover, row.isArchived), (false, false));
    });

    test('lines: positive limits, expense categories of the same profile, '
        'live only', () async {
      await addBudget();
      await expectLater(line(40, 4, limit: 0), rejects());
      await expectLater(line(40, 4, limit: -5), rejects());
      await expectLater(line(40, 5), rejects('expense category'));
      await expectLater(line(40, 6), rejects('expense category'));
      await expectLater(line(40, 99), rejects());
      await db.customStatement(
        'UPDATE categories SET deleted_at = ? WHERE id = ?',
        [t0, uid(4)],
      );
      await expectLater(line(40, 4), rejects('expense category'));

      const other = '00000000-0000-7000-8000-000000000999';
      await db.put('profiles', {
        'id': other,
        'created_at': t0,
        'updated_at': t0,
        'base_currency': 'PHP',
      });
      await db.put('categories', {
        'id': uid(7),
        'profile_id': other,
        'name': 'Theirs',
        'kind': 'expense',
        'created_at': t0,
        'updated_at': t0,
      });
      await expectLater(line(40, 7), rejects('expense category'));
      await line(40, 1);
      await expectLater(
        db.customStatement(
          'UPDATE budget_lines SET category_id = ? WHERE id = ?',
          [uid(5), uid(40)],
        ),
        rejects('expense category'),
      );
    });

    test('lines never overlap: same category, parent or child', () async {
      await addBudget();
      await line(40, 2); // Dining
      await line(41, 3); // Groceries: a sibling is fine
      await expectLater(line(42, 2), rejects()); // UNIQUE
      await expectLater(line(42, 1), rejects('overlap')); // their parent
      await db.customStatement(
        'UPDATE budget_lines SET deleted_at = ? WHERE id IN (?, ?)',
        [t0, uid(40), uid(41)],
      );
      await line(42, 1); // children removed: the parent may have a line
      await expectLater(
        db.customStatement(
          'UPDATE budget_lines SET deleted_at = NULL WHERE id = ?',
          [uid(40)],
        ),
        rejects('overlap'),
        reason: 'reviving a child line under a budgeted parent',
      );
      await expectLater(
        db.customStatement(
          'UPDATE budget_lines SET category_id = ? WHERE id = ?',
          [uid(4), uid(40)],
        ),
        completes,
        reason: 'a deleted line may be repointed',
      );
    });

    test('currency fixed once the budget has lines', () async {
      await addBudget();
      await db.customStatement(
        "UPDATE budgets SET currency_code = 'USD' WHERE id = ?",
        [uid(budget)],
      );
      await db.customStatement(
        "UPDATE budgets SET currency_code = 'PHP' WHERE id = ?",
        [uid(budget)],
      );
      await line(40, 4);
      await expectLater(
        db.customStatement(
          "UPDATE budgets SET currency_code = 'USD' WHERE id = ?",
          [uid(budget)],
        ),
        rejects('immutable'),
      );
    });
  });

  group('savings goals (v3)', () {
    Future<void> goal(
      int n, {
      String mode = 'allocations',
      int? account,
      String currency = 'PHP',
      int target = 100000,
      String? targetOn,
      String status = 'active',
    }) => db.put('savings_goals', {
      'id': uid(n),
      'profile_id': profileId,
      'name': 'Goal $n',
      'target_minor': target,
      'currency_code': currency,
      'target_on': targetOn,
      'mode': mode,
      'linked_account_id': account == null ? null : uid(account),
      'status': status,
      'created_at': t0,
      'updated_at': t0,
    });
    Future<void> allocate(int n, int goal, int amount) =>
        db.put('goal_allocations', {
          'id': uid(n),
          'goal_id': uid(goal),
          'amount_minor': amount,
          'occurred_on': '2026-11-22',
          'created_at': t0,
          'updated_at': t0,
        });

    setUp(() async {
      await db.account(1); // cash, PHP
      await db.account(2, kind: 'credit_card', cls: 'liability');
      await db.account(3, kind: 'bank', currency: 'USD');
    });

    test('target, mode, status, dates and the mode/account pairing', () async {
      await expectLater(goal(10, target: 0), rejects());
      await expectLater(goal(10, mode: 'jar'), rejects());
      await expectLater(goal(10, status: 'paused'), rejects());
      await expectLater(goal(10, targetOn: '2026-02-30'), rejects());
      await expectLater(
        goal(10, account: 1),
        rejects(),
        reason: 'allocations + account',
      );
      await expectLater(
        goal(10, mode: 'linked_account'),
        rejects(),
        reason: 'no account',
      );
      await goal(10, targetOn: '2027-06-30');
      final row = await db.select(db.goalTable).getSingle();
      expect((row.mode, row.status), (GoalMode.allocations, GoalStatus.active));
    });

    test('a linked account: live asset, same profile and currency', () async {
      await expectLater(
        goal(10, mode: 'linked_account', account: 2),
        rejects('asset account'),
      );
      await expectLater(
        goal(10, mode: 'linked_account', account: 3),
        rejects('asset account'),
      );
      await goal(10, mode: 'linked_account', account: 3, currency: 'USD');
      await goal(11, mode: 'linked_account', account: 1);
      await expectLater(
        db.customStatement(
          'UPDATE savings_goals SET linked_account_id = ? WHERE id = ?',
          [uid(2), uid(11)],
        ),
        rejects('asset account'),
      );
    });

    test(
      'allocations: only for allocations goals; total never below zero',
      () async {
        await goal(10);
        await goal(11, mode: 'linked_account', account: 1);
        await expectLater(allocate(20, 11, 100), rejects('at or above zero'));
        await expectLater(allocate(20, 10, -1), rejects('at or above zero'));
        await expectLater(allocate(20, 10, 0), rejects());
        await allocate(20, 10, 5000);
        await allocate(21, 10, -5000); // back to exactly zero
        await expectLater(allocate(22, 10, -1), rejects('at or above zero'));
        await expectLater(
          db.customStatement(
            'UPDATE goal_allocations SET deleted_at = ? WHERE id = ?',
            [t0, uid(20)],
          ),
          rejects('at or above zero'),
          reason: 'removing the deposit would leave −50.00',
        );
        await db.customStatement(
          'UPDATE goal_allocations SET deleted_at = ? WHERE id = ?',
          [t0, uid(21)],
        );
        await expectLater(
          db.customStatement(
            'UPDATE goal_allocations SET amount_minor = ? WHERE id = ?',
            [-1, uid(20)],
          ),
          rejects('at or above zero'),
        );
      },
    );

    test('mode and currency fixed once money is set aside', () async {
      await goal(10);
      await db.customStatement(
        "UPDATE savings_goals SET currency_code = 'USD' WHERE id = ?",
        [uid(10)],
      );
      await allocate(20, 10, 100);
      await expectLater(
        db.customStatement(
          "UPDATE savings_goals SET currency_code = 'PHP' WHERE id = ?",
          [uid(10)],
        ),
        rejects('immutable'),
      );
    });
  });

  group('debts (v5)', () {
    Future<void> debt(
      int n, {
      int account = 1,
      String direction = 'owed_to_me',
      String counterparty = 'Juan',
      int? rate,
      String? dueOn,
      String? notes,
    }) => db.put('debts', {
      'id': uid(n),
      'profile_id': profileId,
      'account_id': uid(account),
      'direction': direction,
      'counterparty': counterparty,
      'interest_rate_bps': rate,
      'due_on': dueOn,
      'notes': notes,
      'created_at': t0,
      'updated_at': t0,
    });

    setUp(() async {
      await db.account(1, kind: 'receivable');
      await db.account(2, kind: 'loan', cls: 'liability');
      await db.account(3); // cash
      await db.account(4, kind: 'credit_card', cls: 'liability');
    });

    test('direction, name, rate, due date and notes are checked', () async {
      await expectLater(debt(10, direction: 'both'), rejects());
      await expectLater(debt(10, counterparty: '  '), rejects());
      await expectLater(debt(10, counterparty: 'x' * 101), rejects());
      await expectLater(debt(10, rate: -1), rejects());
      await expectLater(debt(10, rate: 100001), rejects());
      await expectLater(debt(10, dueOn: '2026-02-30'), rejects());
      await expectLater(debt(10, notes: 'n' * 1001), rejects());
      await debt(10, rate: 100000, dueOn: '2027-01-31', notes: 'ok');
      final row = await db.select(db.debtTable).getSingle();
      expect(row.direction, DebtDirection.owedToMe);
      expect((row.interestRateBps, row.dueOn), (100000, '2027-01-31'));
    });

    test('owed to me sits on a receivable, I owe on a loan', () async {
      await expectLater(
        debt(10, account: 2),
        rejects('receivable'),
        reason: 'owed to me on a loan',
      );
      await expectLater(debt(10, account: 3), rejects('receivable'));
      await expectLater(
        debt(10, account: 4, direction: 'i_owe'),
        rejects('receivable'),
        reason: 'a credit card is not a debt',
      );
      await expectLater(
        debt(10, direction: 'i_owe'),
        rejects('receivable'),
        reason: 'I owe on a receivable',
      );
      await debt(10);
      await debt(11, account: 2, direction: 'i_owe');
      await expectLater(
        db.customStatement(
          "UPDATE debts SET direction = 'i_owe' WHERE id = ?",
          [uid(10)],
        ),
        rejects('receivable'),
      );
      await expectLater(
        db.customStatement('UPDATE debts SET account_id = ? WHERE id = ?', [
          uid(3),
          uid(11),
        ]),
        rejects('receivable'),
      );
    });

    test('one debt per account, ever; a live account of the profile', () async {
      await debt(10);
      await db.customStatement('UPDATE debts SET deleted_at = ? WHERE id = ?', [
        t0,
        uid(10),
      ]);
      await expectLater(debt(11), rejects('UNIQUE'));
      await db.account(5, kind: 'receivable', extra: {'deleted_at': t0});
      await expectLater(debt(12, account: 5), rejects('receivable'));
      await expectLater(debt(13, account: 99), rejects());
    });
  });

  group('reconciliations (v7)', () {
    setUp(() async {
      await db.account(1); // cash
      await db.account(2, kind: 'credit_card', cls: 'liability');
      await db.category(3);
      await db.txn(4);
      await db.entry(5, txn: 4, account: 1, amount: -100);
      await db.entry(6, txn: 4, line: 1, category: 3);
    });

    Future<void> reconcile(int entry, int? reconciliation) =>
        db.customStatement(
          'UPDATE ledger_entries SET clear_status = ?, reconciliation_id = ? '
          'WHERE id = ?',
          [
            reconciliation == null ? 'cleared' : 'reconciled',
            reconciliation == null ? null : uid(reconciliation),
            uid(entry),
          ],
        );

    test('statement date, status and completed_at', () async {
      await expectLater(
        db.reconciliation(10, account: 1, statementOn: '2026-02-30'),
        rejects(),
      );
      await expectLater(
        db.reconciliation(10, account: 1, status: 'done'),
        rejects(),
      );
      await expectLater(
        db.put('reconciliations', {
          'id': uid(10),
          'profile_id': profileId,
          'account_id': uid(1),
          'statement_on': '2026-11-30',
          'statement_balance_minor': -500,
          'status': 'in_progress',
          'completed_at': t0,
          'created_at': t0,
          'updated_at': t0,
        }),
        rejects(),
        reason: 'completed_at only when completed',
      );
      for (final (n, s) in [
        for (final s in ReconciliationStatus.values) (s.index + 10, s),
      ]) {
        await db.reconciliation(n, account: 1, status: s.code);
      }
      final rows = await db.select(db.reconciliationTable).get();
      expect(rows.map((r) => r.status), ReconciliationStatus.values);
    });

    test('one in progress per account; any number completed', () async {
      await db.reconciliation(10, account: 1);
      await expectLater(db.reconciliation(11, account: 1), rejects('UNIQUE'));
      await db.reconciliation(12, account: 2);
      await db.reconciliation(13, account: 1, status: 'completed');
      await db.reconciliation(14, account: 1, status: 'completed');
      await db.customStatement(
        'UPDATE reconciliations SET deleted_at = ? WHERE id = ?',
        [t0, uid(10)],
      );
      await db.reconciliation(15, account: 1);
    });

    test('on a live account of the profile, and stays on it', () async {
      await expectLater(db.reconciliation(10, account: 99), rejects());
      await db.customStatement(
        'UPDATE accounts SET deleted_at = ? WHERE id = ?',
        [t0, uid(2)],
      );
      await expectLater(
        db.reconciliation(10, account: 2),
        rejects('live account'),
      );
      await db.reconciliation(11, account: 1);
      await expectLater(
        db.customStatement(
          'UPDATE reconciliations SET account_id = ? WHERE id = ?',
          [uid(2), uid(11)],
        ),
        rejects('cannot change'),
      );
    });

    test('reconciled exactly when it has a reconciliation', () async {
      await db.reconciliation(10, account: 1, status: 'completed');
      await expectLater(
        db.customStatement(
          "UPDATE ledger_entries SET clear_status = 'reconciled' WHERE id = ?",
          [uid(5)],
        ),
        rejects(),
      );
      await expectLater(
        db.customStatement(
          'UPDATE ledger_entries SET reconciliation_id = ? WHERE id = ?',
          [uid(10), uid(5)],
        ),
        rejects(),
        reason: 'still cleared/uncleared',
      );
      await reconcile(5, 10);
      await reconcile(5, null);
    });

    test('a reconciled entry needs a completed, live reconciliation of its '
        'account dated on or after it', () async {
      await db.reconciliation(10, account: 1);
      await db.reconciliation(11, account: 2, status: 'completed');
      await db.reconciliation(
        12,
        account: 1,
        status: 'completed',
        statementOn: '2026-11-20',
      );
      await db.reconciliation(13, account: 1, status: 'completed');
      for (final r in [10, 11, 12]) {
        await expectLater(
          reconcile(5, r),
          rejects('completed reconciliation'),
          reason: '$r',
        );
      }
      await reconcile(5, 13);
      await expectLater(
        db.entry(
          7,
          txn: 4,
          line: 2,
          account: 1,
          clearStatus: 'reconciled',
          reconciliation: 12,
        ),
        rejects('completed reconciliation'),
      );
    });

    test('its entries go back to cleared before it reopens, is removed or '
        'moves', () async {
      await db.reconciliation(10, account: 1, status: 'completed');
      await reconcile(5, 10);
      for (final change in [
        "status = 'in_progress', completed_at = NULL",
        'deleted_at = $t0',
        "statement_on = '2026-12-31'",
      ]) {
        await expectLater(
          db.customStatement(
            'UPDATE reconciliations SET $change WHERE id = ?',
            [uid(10)],
          ),
          rejects('reconciled entries'),
          reason: change,
        );
      }
      await db.customStatement(
        'UPDATE reconciliations SET statement_balance_minor = 1 WHERE id = ?',
        [uid(10)],
      );
      await reconcile(5, null);
      await db.customStatement(
        "UPDATE reconciliations SET status = 'in_progress', "
        'completed_at = NULL WHERE id = ?',
        [uid(10)],
      );
    });
  });

  group('exchange rates (v8)', () {
    Future<void> rate(
      int n, {
      String base = 'USD',
      String quote = 'PHP',
      String rate = '58.1',
      String asOf = '2026-11-20',
      Map<String, Object?> extra = const {},
    }) => db.put('exchange_rates', {
      'id': uid(n),
      'profile_id': profileId,
      'base_code': base,
      'quote_code': quote,
      'rate': rate,
      'as_of': asOf,
      'created_at': t0,
      'updated_at': t0,
      ...extra,
    });

    test('rates are positive decimal text in one spelling', () async {
      var n = 10;
      for (final ok in ['58', '58.1', '0.0125', '100', '1' * 18]) {
        // A day each: one live rate per pair and day.
        await rate(n, rate: ok, asOf: '2026-11-$n');
        n++;
      }
      for (final bad in [
        '',
        '0',
        '0.0',
        '-1',
        '+1',
        '58.',
        '.5',
        '58.10',
        '058',
        '00.5',
        '1.2.3',
        '1,000',
        '1e3',
        ' 58',
        '1' * 41,
      ]) {
        await expectLater(rate(n++, rate: bad), rejects(), reason: bad);
      }
    });

    test(
      'two different known currencies, a real date, a known source',
      () async {
        await expectLater(rate(10, quote: 'USD'), rejects());
        await expectLater(rate(11, base: 'XXX'), rejects());
        await expectLater(rate(12, asOf: '2026-02-30'), rejects());
        await expectLater(rate(13, asOf: '26-11-20'), rejects());
        await expectLater(rate(14, extra: {'source': 'provider'}), rejects());
        await rate(15);
        final row = await db.select(db.exchangeRateTable).getSingle();
        expect(row.source, 'manual');
      },
    );

    test('one live rate per pair and day, either way round allowed', () async {
      await rate(10);
      await expectLater(rate(11, rate: '59'), rejects('UNIQUE'));
      await rate(12, asOf: '2026-11-21');
      await rate(13, base: 'PHP', quote: 'USD', rate: '0.017');
      await db.customStatement(
        'UPDATE exchange_rates SET deleted_at = ? WHERE id = ?',
        [t0, uid(10)],
      );
      await rate(14, rate: '59');
    });
  });

  group('attachments (v9)', () {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2, 3]);
    final hash = 'a' * 64;

    Future<void> attachment(
      int n, {
      int txn = 20,
      String name = 'receipt.jpg',
      String mime = 'image/jpeg',
      int size = 6,
      String? sha,
      Map<String, Object?> extra = const {},
    }) => db.put('attachments', {
      'id': uid(n),
      'profile_id': profileId,
      'transaction_id': uid(txn),
      'file_name': name,
      'mime_type': mime,
      'size_bytes': size,
      'sha256': sha ?? hash,
      'created_at': t0,
      'updated_at': t0,
      ...extra,
    });

    Future<void> content(int n, Uint8List bytes) => db.put(
      'attachment_contents',
      {'attachment_id': uid(n), 'bytes': bytes},
    );

    setUp(() => db.txn(20));

    test('a name (never a path), a known type, a size, a SHA-256', () async {
      var n = 30;
      await attachment(n++);
      await attachment(
        n++,
        name: 'Résumé – March.pdf',
        mime: 'application/pdf',
      );
      for (final bad in [
        '',
        '   ',
        'a/b.jpg',
        r'a\b.jpg',
        'a\nb.jpg',
        'x' * 256,
      ]) {
        await expectLater(attachment(n++, name: bad), rejects(), reason: bad);
      }
      await expectLater(attachment(n++, mime: 'text/html'), rejects());
      await expectLater(attachment(n++, mime: 'image/svg+xml'), rejects());
      await expectLater(attachment(n++, size: 0), rejects());
      await expectLater(attachment(n++, size: 10485761), rejects());
      await attachment(n++, size: 10485760);
      await expectLater(attachment(n++, sha: 'A' * 64), rejects());
      await expectLater(attachment(n++, sha: 'a' * 63), rejects());
      await expectLater(
        attachment(n++, extra: {'upload_state': 'uploaded'}),
        rejects(),
      );
      final row = await (db.select(
        db.attachmentTable,
      )..where((a) => a.id.equals(uid(30)))).getSingle();
      expect(row.uploadState, 'local');
      expect(row.remoteKey, isNull);
    });

    test('only on a live transaction of the same profile', () async {
      await expectLater(
        attachment(30, txn: 99),
        rejects('live transaction of the profile'),
      );
      await db.txn(21, extra: {'deleted_at': t0});
      await expectLater(
        attachment(31, txn: 21),
        rejects('live transaction of the profile'),
      );
      await db.put('profiles', {
        'id': uid(2),
        'created_at': t0,
        'updated_at': t0,
        'base_currency': 'PHP',
      });
      await expectLater(
        attachment(32, extra: {'profile_id': uid(2)}),
        rejects('live transaction of the profile'),
      );
    });

    test('what the bytes are never changes; the name can', () async {
      await attachment(30);
      Future<void> set(String sql) => db.customStatement(
        'UPDATE attachments SET $sql WHERE id = ?',
        [uid(30)],
      );
      await db.txn(21);
      for (final change in [
        "transaction_id = '${uid(21)}'",
        "mime_type = 'image/png'",
        'size_bytes = 7',
        "sha256 = '${'b' * 64}'",
      ]) {
        await expectLater(
          set(change),
          rejects('cannot change'),
          reason: change,
        );
      }
      await set("file_name = 'lunch.jpg'");
      await set('deleted_at = $t0');
    });

    test(
      'bytes: exactly the size of a live attachment, written once',
      () async {
        await attachment(30);
        await expectLater(
          content(30, Uint8List.fromList([1, 2])),
          rejects('match a live attachment'),
        );
        await expectLater(
          content(31, jpeg),
          rejects('match a live attachment'),
        );
        await expectLater(
          db.customStatement(
            "INSERT INTO attachment_contents VALUES (?, 'abcdef')",
            [uid(30)],
          ),
          rejects('match a live attachment'),
          reason: 'text is not bytes',
        );
        await content(30, jpeg);
        await expectLater(content(30, jpeg), rejects());
        await expectLater(
          db.customStatement(
            'UPDATE attachment_contents SET bytes = ? WHERE attachment_id = ?',
            [jpeg, uid(30)],
          ),
          rejects('cannot change'),
        );
        await attachment(31);
        await db.customStatement(
          'UPDATE attachments SET deleted_at = ? WHERE id = ?',
          [t0, uid(31)],
        );
        await expectLater(
          content(31, jpeg),
          rejects('match a live attachment'),
        );
      },
    );
  });
}
