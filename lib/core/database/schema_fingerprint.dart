import 'package:drift/drift.dart';

/// The database's schema as `type:name` → normalized SQL, for every table,
/// index, trigger and view that is not SQLite's own.
///
/// Drift writes the same schema with different quoting and whitespace
/// depending on whether it created or migrated it, so both are removed and
/// the text lower-cased. A migrated database equals a fresh install by this
/// measure (migration_test.dart), which is what restore relies on to refuse
/// a file with anything extra or missing (SECURITY_REQUIREMENTS §2).
Future<Map<String, String>> schemaFingerprint(GeneratedDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT type, name, sql FROM sqlite_master '
        "WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'",
      )
      .get();
  return {
    for (final r in rows)
      '${r.read<String>('type')}:${r.read<String>('name')}': r
          .read<String>('sql')
          .replaceAll(RegExp(r'[\s"]'), '')
          .toLowerCase(),
  };
}
