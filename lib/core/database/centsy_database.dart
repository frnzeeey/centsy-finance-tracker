import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import 'coded_enum_converter.dart';
import 'database_key_store.dart';
import 'encrypted_database.dart';
import 'tables/tables.dart';

part 'centsy_database.g.dart';

/// The Centsy local database. See docs/DATABASE_SCHEMA.md.
///
/// Schema changes: bump [schemaVersion], run
/// `dart run drift_dev make-migrations`, implement the generated step, and
/// commit the new `drift_schemas/` snapshot. Never edit a released snapshot.
@DriftDatabase(
  tables: [
    CurrencyTable,
    ProfileTable,
    AccountTable,
    CategoryTable,
    TransactionTable,
    LedgerEntryTable,
    AppSettingTable,
  ],
  include: {'schema_triggers.drift'},
)
class CentsyDatabase extends _$CentsyDatabase {
  CentsyDatabase(super.e);

  /// Opens the production database (encrypted, background isolate, with the
  /// pre-migration guard).
  static Future<CentsyDatabase> open(
    File file,
    DatabaseKeyStore keyStore,
  ) async {
    final executor = await openEncryptedDatabase(
      file,
      keyStore,
      appSchemaVersion: latestSchemaVersion,
    );
    final db = CentsyDatabase(executor);
    // Open eagerly so migration failures surface at startup, not on a later
    // query. Key/version failures were already thrown by the preflight.
    try {
      await db.customSelect('SELECT 1').get();
    } catch (_) {
      await db.close().catchError((Object _) {});
      rethrow;
    }
    return db;
  }

  static const latestSchemaVersion = 1;

  @override
  int get schemaVersion => latestSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      // No released versions before v1 yet. Future versions use the
      // generated `stepByStep` from centsy_database.steps.dart.
      throw UnsupportedError('No migration path from v$from to v$to');
    },
    beforeOpen: (details) async {
      final fk = await customSelect('PRAGMA foreign_keys').getSingle();
      if (fk.data.values.first != 1) {
        throw StateError('foreign_keys must be ON for every connection');
      }
      await _syncCurrencies();
      if (details.hadUpgrade) await _verifyAfterMigration();
    },
  );

  /// Keeps the `currencies` reference table equal to the engine registry.
  /// Currencies are never deleted (rows may reference them).
  Future<void> _syncCurrencies() => batch((b) {
    b.insertAllOnConflictUpdate(currencyTable, [
      for (final c in Currencies.all)
        CurrencyTableCompanion.insert(
          code: c.code,
          exponent: c.exponent,
          symbol: c.symbol,
          name: c.name,
        ),
    ]);
  });

  Future<void> _verifyAfterMigration() async {
    final integrity = await customSelect('PRAGMA integrity_check').get();
    final fkViolations = await customSelect('PRAGMA foreign_key_check').get();
    if (integrity.length != 1 ||
        integrity.single.data.values.first != 'ok' ||
        fkViolations.isNotEmpty) {
      throw StateError('Post-migration integrity check failed');
    }
  }
}
