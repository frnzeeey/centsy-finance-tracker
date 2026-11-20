// M2.1 spike-only database. Not part of the production schema (M2.2).
import 'package:drift/drift.dart';

part 'spike_database.g.dart';

class SpikeAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SpikeEntries extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(SpikeAccounts, #id)();
  IntColumn get amountMinor => integer()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [SpikeAccounts, SpikeEntries])
class SpikeDatabase extends _$SpikeDatabase {
  SpikeDatabase(super.e);

  @override
  int get schemaVersion => 1;

  Future<int> balance(String accountId) async {
    final sum = spikeEntries.amountMinor.sum();
    final row =
        await (selectOnly(spikeEntries)
              ..addColumns([sum])
              ..where(spikeEntries.accountId.equals(accountId)))
            .getSingle();
    return row.read(sum) ?? 0;
  }
}
