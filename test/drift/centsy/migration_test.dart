import 'dart:io';

import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/core/database/schema_fingerprint.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../support/fake_key_store.dart';
import 'generated/schema.dart';

/// Schema migrations (DATABASE_SCHEMA §3): every step keeps existing data
/// exactly and ends at the same schema as a fresh install.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;
  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  const versions = GeneratedHelper.versions;
  for (final (i, from) in versions.indexed) {
    for (final to in versions.skip(i + 1)) {
      test('empty v$from migrates to v$to (Drift schema check)', () async {
        final schema = await verifier.schemaAt(from);
        schema.rawDatabase.execute('PRAGMA foreign_keys = ON');
        final db = CentsyDatabase(schema.newConnection());
        addTearDown(db.close);
        await verifier.migrateAndValidate(db, to);
      });
    }
  }

  test('migrated schema SQL (CHECKs, triggers, indexes) equals a fresh '
      'install', () async {
    final schema = await verifier.schemaAt(1);
    schema.rawDatabase.execute('PRAGMA foreign_keys = ON');
    final migrated = CentsyDatabase(schema.newConnection());
    addTearDown(migrated.close);
    final fresh = CentsyDatabase(
      DatabaseConnection(NativeDatabase.memory(setup: configureConnection)),
    );
    addTearDown(fresh.close);
    expect(await schemaSql(migrated), await schemaSql(fresh));
  });

  test('v1 → v2 keeps every v1 row exactly; budgets work afterwards', () async {
    final schema = await verifier.schemaAt(1);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    final before = dumpTables(raw, v1Tables);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 2);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    expect(raw.userVersion, 2);
    // The new tables are empty and their rules are active.
    await addBudget(db);
    await db.customStatement(
      'INSERT INTO budget_lines (id, budget_id, category_id, limit_minor, '
      'created_at, updated_at) VALUES (?, ?, ?, 500000, 1, 1)',
      [uid(40), uid(30), uid(11)],
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO budget_lines (id, budget_id, category_id, limit_minor, '
        'created_at, updated_at) VALUES (?, ?, ?, 100, 1, 1)',
        [uid(41), uid(30), uid(12)], // child of the budgeted category
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('v2 → v3 keeps every v1 and budget row exactly; goals work '
      'afterwards', () async {
    final schema = await verifier.schemaAt(2);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    seedBudgetV2(raw);
    const tables = [...v1Tables, 'budgets', 'budget_lines'];
    final before = dumpTables(raw, tables);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 3);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    for (final t in ['budgets', 'budget_lines']) {
      expect(dumpTables(raw, [t])[t], before[t], reason: t);
      expect(before[t], isNotEmpty, reason: ' was seeded');
    }
    expect(raw.userVersion, 3);
    // The new tables' rules are active: a goal on the seeded cash account.
    await db.customStatement(
      'INSERT INTO savings_goals (id, profile_id, name, target_minor, '
      'currency_code, mode, linked_account_id, status, created_at, '
      "updated_at) VALUES (?, ?, 'Trip', 100, 'PHP', 'linked_account', ?, "
      "'active', 1, 1)",
      [uid(50), uid(1), uid(2)],
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO savings_goals (id, profile_id, name, target_minor, '
        'currency_code, mode, linked_account_id, status, created_at, '
        "updated_at) VALUES (?, ?, 'Card', 100, 'PHP', 'linked_account', ?, "
        "'active', 1, 1)",
        [uid(51), uid(1), uid(3)], // a credit card: not an asset
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('v3 → v4 keeps every earlier row exactly; recurring rules work '
      'afterwards', () async {
    final schema = await verifier.schemaAt(3);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    seedBudgetV2(raw);
    raw
      ..execute(
        'INSERT INTO savings_goals (id, profile_id, name, target_minor, '
        'currency_code, mode, status, created_at, updated_at) VALUES (?, ?, '
        "'Trip', 100000, 'PHP', 'allocations', 'active', 1, 1)",
        [uid(50), uid(1)],
      )
      ..execute(
        'INSERT INTO goal_allocations (id, goal_id, amount_minor, '
        'occurred_on, created_at, updated_at) VALUES (?, ?, 500, '
        "'2026-11-21', 1, 1)",
        [uid(51), uid(50)],
      );
    const later = [
      'budgets',
      'budget_lines',
      'savings_goals',
      'goal_allocations',
    ];
    final before = dumpTables(raw, [...v1Tables, ...later]);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 4);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    for (final t in later) {
      expect(dumpTables(raw, [t])[t], before[t], reason: t);
      expect(before[t], isNotEmpty, reason: '$t was seeded');
    }
    expect(raw.userVersion, 4);
    // The new rules are active: a template on the seeded cash account and
    // expense category, then its occurrence recorded once.
    await db.customStatement(
      'INSERT INTO recurring_templates (id, profile_id, name, type, '
      'account_id, category_id, amount_minor, currency_code, rule, '
      "starts_on, next_due_on, created_at, updated_at) VALUES (?, ?, 'Rent', "
      "'expense', ?, ?, 1500000, 'PHP', 'FREQ=MONTHLY;INTERVAL=1', "
      "'2026-11-01', '2026-12-01', 1, 1)",
      [uid(60), uid(1), uid(2), uid(11)],
    );
    Future<void> occurrence(String id, String? key) => db.customStatement(
      'INSERT INTO transactions (id, profile_id, type, occurred_on, '
      'recurring_template_id, recurring_occurrence_key, created_at, '
      "updated_at) VALUES (?, ?, 'expense', '2026-12-01', ?, ?, 1, 1)",
      [id, uid(1), uid(60), key],
    );
    await occurrence(uid(61), '${uid(60)}:2026-12-01');
    for (final (id, key) in [
      (uid(62), '${uid(60)}:2026-12-01'), // the same occurrence again
      (uid(63), null), // a template without its key
      (uid(64), '${uid(60)}:2026-02-30'), // not a real date
      (uid(65), '${uid(59)}:2026-12-01'), // another template's key
    ]) {
      await expectLater(
        occurrence(id, key),
        throwsA(isA<SqliteException>()),
        reason: '$key',
      );
    }
  });

  test('v4 → v5 keeps every earlier row exactly; loans stay plain accounts '
      'and debts work afterwards', () async {
    final schema = await verifier.schemaAt(4);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    seedBudgetV2(raw);
    raw
      ..execute(
        'INSERT INTO accounts (id, profile_id, name, kind, account_class, '
        "currency_code, created_at, updated_at) VALUES (?, ?, 'Car loan', "
        "'loan', 'liability', 'PHP', 1, 1)",
        [uid(4), uid(1)],
      )
      ..execute(
        'INSERT INTO savings_goals (id, profile_id, name, target_minor, '
        'currency_code, mode, status, created_at, updated_at) VALUES (?, ?, '
        "'Trip', 100000, 'PHP', 'allocations', 'active', 1, 1)",
        [uid(50), uid(1)],
      )
      ..execute(
        'INSERT INTO recurring_templates (id, profile_id, name, type, '
        'account_id, category_id, amount_minor, currency_code, rule, '
        'starts_on, next_due_on, created_at, updated_at) VALUES (?, ?, '
        "'Rent', 'expense', ?, ?, 1500000, 'PHP', "
        "'FREQ=MONTHLY;INTERVAL=1', '2026-11-01', '2026-12-01', 1, 1)",
        [uid(60), uid(1), uid(2), uid(11)],
      );
    const later = [
      'budgets',
      'budget_lines',
      'savings_goals',
      'recurring_templates',
    ];
    final before = dumpTables(raw, [...v1Tables, ...later]);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 5);

    // v4 already had every column of these tables: compare them whole
    // (currencies are re-synced on open, so only kept).
    final after = dumpTables(raw, v1Tables);
    for (final t in v1Tables.where((t) => t != 'currencies')) {
      expect(after[t], before[t], reason: t);
      expect(before[t], isNotEmpty, reason: '$t was seeded');
    }
    expect(after['currencies'], containsAll(before['currencies']!));
    for (final t in later) {
      expect(dumpTables(raw, [t])[t], before[t], reason: t);
      expect(before[t], isNotEmpty, reason: '$t was seeded');
    }
    expect(raw.userVersion, 5);
    expect(await db.select(db.debtTable).get(), isEmpty);
    // The new rules are active: the old loan can become a debt (I owe),
    // the cash account cannot.
    Future<void> debt(int n, int account, String direction) =>
        db.customStatement(
          'INSERT INTO debts (id, profile_id, account_id, direction, '
          "counterparty, created_at, updated_at) VALUES (?, ?, ?, ?, 'Bank', "
          '1, 1)',
          [uid(n), uid(1), uid(account), direction],
        );
    await debt(70, 4, 'i_owe');
    await expectLater(
      debt(71, 2, 'owed_to_me'),
      throwsA(isA<SqliteException>()),
    );
  });

  test('v5 → v6 keeps every earlier row exactly; cards get no reminder '
      'and reminders work afterwards (cards only)', () async {
    final schema = await verifier.schemaAt(5);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    seedBudgetV2(raw);
    raw
      ..execute(
        'UPDATE accounts SET credit_limit_minor = 5000000, statement_day = 5, '
        'due_day = 25 WHERE id = ?',
        [uid(3)],
      )
      ..execute(
        'INSERT INTO accounts (id, profile_id, name, kind, account_class, '
        "currency_code, created_at, updated_at) VALUES (?, ?, 'Car loan', "
        "'loan', 'liability', 'PHP', 1, 1)",
        [uid(4), uid(1)],
      )
      ..execute(
        'INSERT INTO debts (id, profile_id, account_id, direction, '
        "counterparty, created_at, updated_at) VALUES (?, ?, ?, 'i_owe', "
        "'Bank', 1, 1)",
        [uid(70), uid(1), uid(4)],
      );
    const later = ['budgets', 'budget_lines', 'debts'];
    final before = dumpTables(raw, [...v1Tables, ...later]);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 6);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    for (final t in later) {
      expect(dumpTables(raw, [t])[t], before[t], reason: t);
      expect(before[t], isNotEmpty, reason: '$t was seeded');
    }
    expect(raw.userVersion, 6);
    final card = raw.select(
      'SELECT statement_day, due_day, due_reminder_days FROM accounts '
      'WHERE id = ?',
      [uid(3)],
    ).single;
    expect(card['statement_day'], 5);
    expect(card['due_day'], 25);
    expect(card['due_reminder_days'], null);

    Future<void> remind(int account, int days) => db.customStatement(
      'UPDATE accounts SET due_reminder_days = ? WHERE id = ?',
      [days, uid(account)],
    );
    await remind(3, 3);
    await expectLater(remind(2, 3), throwsA(isA<SqliteException>()));
    await expectLater(remind(3, 31), throwsA(isA<SqliteException>()));
    await expectLater(remind(3, -1), throwsA(isA<SqliteException>()));
  });

  test('v6 → v7 keeps every earlier row exactly (cleared flags too); '
      'reconciliations work afterwards', () async {
    final schema = await verifier.schemaAt(6);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    seedBudgetV2(raw);
    raw.execute(
      "UPDATE ledger_entries SET clear_status = 'cleared' WHERE id = ?",
      [uid(1200)], // txn 20: the cash account's opening balance
    );
    const later = ['budgets', 'budget_lines'];
    final before = dumpTables(raw, [...v1Tables, ...later]);
    expect(
      before['ledger_entries']!.where((e) => e['clear_status'] == 'cleared'),
      hasLength(1),
    );

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 7);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    for (final t in later) {
      expect(dumpTables(raw, [t])[t], before[t], reason: t);
    }
    expect(raw.userVersion, 7);
    expect(
      raw
          .select(
            'SELECT count(*) AS c FROM ledger_entries '
            'WHERE reconciliation_id IS NOT NULL',
          )
          .single['c'],
      0,
    );

    // A completed reconciliation of the cash account takes its entry.
    Future<void> reconciliation(int n, String status, {int? done}) =>
        db.customStatement(
          'INSERT INTO reconciliations (id, profile_id, account_id, '
          'statement_on, statement_balance_minor, status, completed_at, '
          "created_at, updated_at) VALUES (?, ?, ?, '2026-11-30', 1500000, "
          '?, ?, 1, 1)',
          [uid(n), uid(1), uid(2), status, done],
        );
    await reconciliation(80, 'completed', done: 1);
    await db.customStatement(
      "UPDATE ledger_entries SET clear_status = 'reconciled', "
      'reconciliation_id = ? WHERE id = ?',
      [uid(80), uid(1200)],
    );
    await reconciliation(81, 'in_progress');
    await expectLater(
      reconciliation(82, 'in_progress'),
      throwsA(isA<SqliteException>()),
      reason: 'one in progress per account',
    );
    await expectLater(
      db.customStatement(
        "UPDATE ledger_entries SET clear_status = 'reconciled' WHERE id = ?",
        [uid(1220)],
      ),
      throwsA(isA<SqliteException>()),
      reason: 'reconciled needs its reconciliation',
    );
  });

  test(
    'v7 → v8 keeps every earlier row exactly; rates work afterwards',
    () async {
      final schema = await verifier.schemaAt(7);
      final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
      seedV1(raw);
      seedBudgetV2(raw);
      const later = ['budgets', 'budget_lines'];
      final before = dumpTables(raw, [...v1Tables, ...later]);

      final db = CentsyDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 8);

      expectSameV1Data(dumpTables(raw, v1Tables), before);
      for (final t in later) {
        expect(dumpTables(raw, [t])[t], before[t], reason: t);
      }
      expect(raw.userVersion, 8);
      expect(await db.select(db.exchangeRateTable).get(), isEmpty);

      Future<void> rate(int n, String rate) => db.customStatement(
        'INSERT INTO exchange_rates (id, profile_id, base_code, quote_code, '
        "rate, as_of, created_at, updated_at) VALUES (?, ?, 'USD', 'PHP', ?, "
        "'2026-11-20', 1, 1)",
        [uid(n), uid(1), rate],
      );
      await rate(90, '58.1');
      await expectLater(
        rate(91, '59'),
        throwsA(isA<SqliteException>()),
        reason: 'one live rate per pair and day',
      );
      await expectLater(
        db.customStatement(
          "UPDATE exchange_rates SET rate = '58.10' WHERE id = ?",
          [uid(90)],
        ),
        throwsA(isA<SqliteException>()),
        reason: 'one spelling',
      );
    },
  );

  test(
    'v8 → v9 keeps every earlier row exactly; attachments work afterwards',
    () async {
      final schema = await verifier.schemaAt(8);
      final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
      seedV1(raw);
      seedBudgetV2(raw);
      raw.execute(
        'INSERT INTO currencies (code, exponent, symbol, name) '
        "VALUES ('USD', 2, '\$', 'US Dollar')",
      );
      raw.execute(
        'INSERT INTO exchange_rates (id, profile_id, base_code, quote_code, '
        "rate, as_of, created_at, updated_at) VALUES (?, ?, 'USD', 'PHP', "
        "'58.1', '2026-11-20', 1, 1)",
        [uid(90), uid(1)],
      );
      const later = ['budgets', 'budget_lines', 'exchange_rates'];
      final before = dumpTables(raw, [...v1Tables, ...later]);

      final db = CentsyDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 9);

      expectSameV1Data(dumpTables(raw, v1Tables), before);
      for (final t in later) {
        expect(dumpTables(raw, [t])[t], before[t], reason: t);
      }
      expect(raw.userVersion, 9);
      expect(await db.select(db.attachmentTable).get(), isEmpty);

      Future<void> attach(int n, int txn) => db.customStatement(
        'INSERT INTO attachments (id, profile_id, transaction_id, file_name, '
        'mime_type, size_bytes, sha256, created_at, updated_at) VALUES (?, ?, '
        "?, 'r.jpg', 'image/jpeg', 3, ?, 1, 1)",
        [uid(n), uid(1), uid(txn), 'a' * 64],
      );
      await attach(91, 21);
      await db.customStatement(
        'INSERT INTO attachment_contents VALUES (?, ?)',
        [
          uid(91),
          Uint8List.fromList([0xFF, 0xD8, 0xFF]),
        ],
      );
      await expectLater(
        attach(92, 23),
        throwsA(isA<SqliteException>()),
        reason: 'transaction 23 is deleted',
      );
    },
  );

  test('v9 → v10 keeps every earlier row exactly; nothing is captured until '
      'sync is on', () async {
    final schema = await verifier.schemaAt(9);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    seedBudgetV2(raw);
    const later = ['budgets', 'budget_lines'];
    final before = dumpTables(raw, [...v1Tables, ...later]);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 10);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    for (final t in later) {
      expect(dumpTables(raw, [t])[t], before[t], reason: t);
    }
    expect(raw.userVersion, 10);
    expect(await db.select(db.syncOutboxTable).get(), isEmpty);
    expect(await db.select(db.syncStateTable).get(), isEmpty);
    expect(await db.select(db.syncConflictTable).get(), isEmpty);

    // Sync off: an edit is not captured. On: it is.
    Future<void> rename(String name) => db.customStatement(
      'UPDATE accounts SET name = ? WHERE id = ?',
      [name, uid(2)],
    );
    await rename('Wallet');
    expect(await db.select(db.syncOutboxTable).get(), isEmpty);
    await db.customStatement(
      'UPDATE profiles SET cloud_enabled = 1 WHERE id = ?',
      [uid(1)],
    );
    await rename('Pocket');
    final outbox = await db.select(db.syncOutboxTable).get();
    expect(
      {for (final r in outbox) '${r.entity}:${r.entityId}'},
      {'profile:${uid(1)}', 'account:${uid(2)}'},
    );
  });

  test('v10 → v11 keeps every earlier row and held sync item exactly; the '
      'new clock columns are empty', () async {
    final schema = await verifier.schemaAt(10);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    raw.execute(
      'INSERT INTO sync_conflicts (id, entity, entity_id, kind, '
      "local_payload, detected_at) VALUES (?, 'account', ?, 'conflict', "
      "'{}', 5)",
      [uid(90), uid(2)],
    );
    const later = ['sync_conflicts'];
    final before = dumpTables(raw, [...v1Tables, ...later]);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 11);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    final after = dumpTables(raw, later)['sync_conflicts']!;
    expect(after, hasLength(1));
    final row = Map<String, Object?>.of(after.single)
      ..remove('local_hlc')
      ..remove('remote_hlc');
    expect(row, before['sync_conflicts']!.single);
    final held = await db.select(db.syncConflictTable).getSingle();
    expect((held.localHlc, held.remoteHlc), (null, null));
    expect(raw.userVersion, 11);
  });

  test('v11 → v12 keeps every earlier row and held sync item exactly; the '
      'last agreed versions start empty and take only self-settling '
      'records', () async {
    final schema = await verifier.schemaAt(11);
    final raw = schema.rawDatabase..execute('PRAGMA foreign_keys = ON');
    seedV1(raw);
    raw.execute(
      'INSERT INTO sync_conflicts (id, entity, entity_id, kind, '
      "local_payload, detected_at, local_hlc) VALUES (?, 'account', ?, "
      "'conflict', '{}', 5, 'h')",
      [uid(90), uid(2)],
    );
    const later = ['sync_conflicts'];
    final before = dumpTables(raw, [...v1Tables, ...later]);

    final db = CentsyDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 12);

    expectSameV1Data(dumpTables(raw, v1Tables), before);
    expect(dumpTables(raw, later), {for (final t in later) t: before[t]});
    expect(await db.select(db.syncBaseTable).get(), isEmpty);
    expect(raw.userVersion, 12);

    await db.customStatement(
      'INSERT INTO sync_base (entity, entity_id, server_version, payload) '
      "VALUES ('category', ?, 3, '{}')",
      [uid(3)],
    );
    await expectLater(
      db.customStatement(
        'INSERT INTO sync_base (entity, entity_id, server_version, payload) '
        "VALUES ('transaction', ?, 3, '{}')",
        [uid(4)],
      ),
      throwsA(isA<SqliteException>()),
      reason: 'money records are never merged',
    );
  });

  test('an encrypted v1 file opened by the app: backed up, then migrated '
      'with its data intact', () async {
    final dir = Directory.systemTemp.createTempSync('centsy_migrate_');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Best-effort on Windows.
      }
    });
    final file = File(p.join(dir.path, 'centsy.db'));
    final key = generateDatabaseKey();

    // Build the v1 schema from the committed snapshot inside an encrypted
    // file, then fill it.
    final v1Sql = (await verifier.schemaAt(1)).rawDatabase
        .select(
          'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT '
          "LIKE 'sqlite_%' ORDER BY CASE type WHEN 'table' THEN 0 ELSE 1 END",
        )
        .map((r) => r['sql'] as String);
    final raw = sqlite3.open(file.path);
    configureEncryptedConnection(raw, key);
    v1Sql.forEach(raw.execute);
    seedV1(raw);
    raw.userVersion = 1;
    final before = dumpTables(raw, v1Tables);
    raw
      ..execute('PRAGMA wal_checkpoint(TRUNCATE)')
      ..close();

    final db = await CentsyDatabase.open(file, FakeKeyStore(key: key));
    addTearDown(db.close);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.first, CentsyDatabase.latestSchemaVersion);
    expect(await db.select(db.budgetTable).get(), isEmpty);

    final backups = Directory(p.join(dir.path, 'backups')).listSync();
    expect(backups, hasLength(1));
    expect(
      p.basename(backups.single.path),
      startsWith('centsy.pre-v${CentsyDatabase.latestSchemaVersion}-from-v1.'),
    );

    await db.close();
    final after = sqlite3.open(file.path);
    addTearDown(after.close);
    configureEncryptedConnection(after, key);
    expectSameV1Data(dumpTables(after, v1Tables), before);
  });
}

const v1Tables = [
  'currencies',
  'profiles',
  'accounts',
  'categories',
  'transactions',
  'ledger_entries',
  'app_settings',
];

String uid(int n) => '00000000-0000-7000-8000-${n.toString().padLeft(12, '0')}';

/// A small but complete v1 ledger: accounts of both classes, a nested and
/// a system category, a balanced split expense, a deleted transaction, a
/// refund and settings.
void seedV1(Database db) {
  void put(String table, Map<String, Object?> row) => db.execute(
    'INSERT INTO $table (${row.keys.join(', ')}) '
    'VALUES (${List.filled(row.length, '?').join(', ')})',
    row.values.toList(),
  );
  const t = 1763700000000;
  put('currencies', {
    'code': 'PHP',
    'exponent': 2,
    'symbol': '₱',
    'name': 'Philippine Peso',
  });
  put('profiles', {
    'id': uid(1),
    'created_at': t,
    'updated_at': t,
    'base_currency': 'PHP',
  });
  for (final (n, kind, cls) in [
    (2, 'cash', 'asset'),
    (3, 'credit_card', 'liability'),
  ]) {
    put('accounts', {
      'id': uid(n),
      'profile_id': uid(1),
      'name': 'Account $n',
      'kind': kind,
      'account_class': cls,
      'currency_code': 'PHP',
      'is_spendable': n == 2 ? 1 : 0,
      'created_at': t,
      'updated_at': t + n,
    });
  }
  for (final (n, kind, parent, system) in [
    (10, 'equity', null, 'opening_balance'),
    (11, 'expense', null, null),
    (12, 'expense', 11, null),
    (13, 'income', null, null),
  ]) {
    put('categories', {
      'id': uid(n),
      'profile_id': uid(1),
      'name': 'Category $n',
      'kind': kind,
      'parent_id': parent == null ? null : uid(parent),
      'system_key': system,
      'created_at': t,
      'updated_at': t,
    });
  }
  void txn(
    int n,
    String type,
    List<(int?, int?, int)> lines, {
    int? del,
    int? refundOf,
  }) {
    put('transactions', {
      'id': uid(n),
      'profile_id': uid(1),
      'type': type,
      'occurred_on': '2026-11-${(n % 27 + 1).toString().padLeft(2, '0')}',
      'payee': 'Payee $n',
      'refund_of_id': refundOf == null ? null : uid(refundOf),
      'created_at': t,
      'updated_at': t + 5,
      'deleted_at': del,
      'version': 2,
    });
    for (final (i, (account, category, amount)) in lines.indexed) {
      put('ledger_entries', {
        'id': uid(n * 10 + i + 1000),
        'transaction_id': uid(n),
        'line_no': i,
        'account_id': account == null ? null : uid(account),
        'category_id': category == null ? null : uid(category),
        'amount_minor': amount,
        'currency_code': 'PHP',
        'occurred_on': '2026-11-${(n % 27 + 1).toString().padLeft(2, '0')}',
        'is_live': del == null ? 1 : 0,
      });
    }
  }

  txn(20, 'opening_balance', [(2, null, 1500000), (null, 10, -1500000)]);
  txn(21, 'expense', [(3, null, -90000), (null, 11, 40000), (null, 12, 50000)]);
  txn(22, 'income', [
    (2, null, 9223372036854775),
    (null, 13, -9223372036854775),
  ]);
  txn(23, 'expense', [(2, null, -100), (null, 12, 100)], del: t + 9);
  txn(24, 'refund', [(3, null, 5000), (null, 12, -5000)], refundOf: 21);
  put('app_settings', {
    'key': 'onboarding_complete',
    'scope': 'device',
    'value': 'true',
    'updated_at': t,
  });
}

Future<void> addBudget(CentsyDatabase db) => db.customStatement(
  'INSERT INTO budgets (id, profile_id, name, period_type, starts_on, '
  "currency_code, created_at, updated_at) VALUES (?, ?, 'Monthly', "
  "'monthly', '2026-11-01', 'PHP', 1, 1)",
  [uid(30), uid(1)],
);

/// Every row of [tables], all columns, in primary-key order.
Map<String, List<Map<String, Object?>>> dumpTables(
  Database db,
  List<String> tables,
) => {
  for (final t in tables)
    t: [
      for (final r in db.select('SELECT * FROM $t ORDER BY 1'))
        {for (final c in r.keys) c: r[c]},
    ],
};

Future<Map<String, String>> schemaSql(CentsyDatabase d) => schemaFingerprint(d);

/// Every v1 row unchanged (columns added since are null). Currencies are re-synced from the engine on
/// every open (rows only added or refreshed with identical values), so the
/// seeded currency row must still be there rather than the table be equal.
/// Columns later versions added to v1 tables (nullable; null on old rows).
const addedColumns = {
  'transactions': ['recurring_template_id', 'recurring_occurrence_key'],
  'accounts': ['due_reminder_days'],
  'ledger_entries': ['reconciliation_id'],
};

void expectSameV1Data(
  Map<String, List<Map<String, Object?>>> after,
  Map<String, List<Map<String, Object?>>> before,
) {
  // Added columns are dropped when null (on both sides: a later starting
  // version already has some), so a value fails.
  Map<String, List<Map<String, Object?>>> withoutAdded(
    Map<String, List<Map<String, Object?>>> tables,
  ) => {
    for (final MapEntry(key: t, value: rows) in tables.entries)
      t: [
        for (final r in rows)
          {
            for (final MapEntry(:key, :value) in r.entries)
              if (!(addedColumns[t] ?? const []).contains(key) || value != null)
                key: value,
          },
      ],
  };
  after = withoutAdded(after);
  before = withoutAdded(before);
  for (final t in v1Tables.where((t) => t != 'currencies')) {
    expect(after[t], before[t], reason: t);
    expect(after[t], isNotEmpty, reason: '$t was seeded');
  }
  expect(after['currencies'], containsAll(before['currencies']!));
}

/// A v2 budget with one line on the seeded expense category.
void seedBudgetV2(Database db) {
  db
    ..execute(
      'INSERT INTO budgets (id, profile_id, name, period_type, starts_on, '
      "currency_code, created_at, updated_at) VALUES (?, ?, 'Monthly', "
      "'monthly', '2026-11-01', 'PHP', 1, 2)",
      [uid(30), uid(1)],
    )
    ..execute(
      'INSERT INTO budget_lines (id, budget_id, category_id, limit_minor, '
      'created_at, updated_at, version) VALUES (?, ?, ?, 500000, 1, 3, 2)',
      [uid(31), uid(30), uid(11)],
    );
}
