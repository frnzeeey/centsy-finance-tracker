// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'spike_database.dart';

// ignore_for_file: type=lint
class $SpikeAccountsTable extends SpikeAccounts
    with TableInfo<$SpikeAccountsTable, SpikeAccount> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SpikeAccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'spike_accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SpikeAccount> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SpikeAccount map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SpikeAccount(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
    );
  }

  @override
  $SpikeAccountsTable createAlias(String alias) {
    return $SpikeAccountsTable(attachedDatabase, alias);
  }
}

class SpikeAccount extends DataClass implements Insertable<SpikeAccount> {
  final String id;
  final String name;
  const SpikeAccount({required this.id, required this.name});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    return map;
  }

  SpikeAccountsCompanion toCompanion(bool nullToAbsent) {
    return SpikeAccountsCompanion(id: Value(id), name: Value(name));
  }

  factory SpikeAccount.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SpikeAccount(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
    };
  }

  SpikeAccount copyWith({String? id, String? name}) =>
      SpikeAccount(id: id ?? this.id, name: name ?? this.name);
  SpikeAccount copyWithCompanion(SpikeAccountsCompanion data) {
    return SpikeAccount(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SpikeAccount(')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SpikeAccount && other.id == this.id && other.name == this.name);
}

class SpikeAccountsCompanion extends UpdateCompanion<SpikeAccount> {
  final Value<String> id;
  final Value<String> name;
  final Value<int> rowid;
  const SpikeAccountsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SpikeAccountsCompanion.insert({
    required String id,
    required String name,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<SpikeAccount> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SpikeAccountsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int>? rowid,
  }) {
    return SpikeAccountsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SpikeAccountsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SpikeEntriesTable extends SpikeEntries
    with TableInfo<$SpikeEntriesTable, SpikeEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SpikeEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES spike_accounts (id)',
    ),
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, accountId, amountMinor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'spike_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SpikeEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('amount_minor')) {
      context.handle(
        _amountMinorMeta,
        amountMinor.isAcceptableOrUnknown(
          data['amount_minor']!,
          _amountMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountMinorMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SpikeEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SpikeEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
    );
  }

  @override
  $SpikeEntriesTable createAlias(String alias) {
    return $SpikeEntriesTable(attachedDatabase, alias);
  }
}

class SpikeEntry extends DataClass implements Insertable<SpikeEntry> {
  final String id;
  final String accountId;
  final int amountMinor;
  const SpikeEntry({
    required this.id,
    required this.accountId,
    required this.amountMinor,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['account_id'] = Variable<String>(accountId);
    map['amount_minor'] = Variable<int>(amountMinor);
    return map;
  }

  SpikeEntriesCompanion toCompanion(bool nullToAbsent) {
    return SpikeEntriesCompanion(
      id: Value(id),
      accountId: Value(accountId),
      amountMinor: Value(amountMinor),
    );
  }

  factory SpikeEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SpikeEntry(
      id: serializer.fromJson<String>(json['id']),
      accountId: serializer.fromJson<String>(json['accountId']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'accountId': serializer.toJson<String>(accountId),
      'amountMinor': serializer.toJson<int>(amountMinor),
    };
  }

  SpikeEntry copyWith({String? id, String? accountId, int? amountMinor}) =>
      SpikeEntry(
        id: id ?? this.id,
        accountId: accountId ?? this.accountId,
        amountMinor: amountMinor ?? this.amountMinor,
      );
  SpikeEntry copyWithCompanion(SpikeEntriesCompanion data) {
    return SpikeEntry(
      id: data.id.present ? data.id.value : this.id,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SpikeEntry(')
          ..write('id: $id, ')
          ..write('accountId: $accountId, ')
          ..write('amountMinor: $amountMinor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, accountId, amountMinor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SpikeEntry &&
          other.id == this.id &&
          other.accountId == this.accountId &&
          other.amountMinor == this.amountMinor);
}

class SpikeEntriesCompanion extends UpdateCompanion<SpikeEntry> {
  final Value<String> id;
  final Value<String> accountId;
  final Value<int> amountMinor;
  final Value<int> rowid;
  const SpikeEntriesCompanion({
    this.id = const Value.absent(),
    this.accountId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SpikeEntriesCompanion.insert({
    required String id,
    required String accountId,
    required int amountMinor,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       accountId = Value(accountId),
       amountMinor = Value(amountMinor);
  static Insertable<SpikeEntry> custom({
    Expression<String>? id,
    Expression<String>? accountId,
    Expression<int>? amountMinor,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (accountId != null) 'account_id': accountId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SpikeEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? accountId,
    Value<int>? amountMinor,
    Value<int>? rowid,
  }) {
    return SpikeEntriesCompanion(
      id: id ?? this.id,
      accountId: accountId ?? this.accountId,
      amountMinor: amountMinor ?? this.amountMinor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SpikeEntriesCompanion(')
          ..write('id: $id, ')
          ..write('accountId: $accountId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$SpikeDatabase extends GeneratedDatabase {
  _$SpikeDatabase(QueryExecutor e) : super(e);
  $SpikeDatabaseManager get managers => $SpikeDatabaseManager(this);
  late final $SpikeAccountsTable spikeAccounts = $SpikeAccountsTable(this);
  late final $SpikeEntriesTable spikeEntries = $SpikeEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    spikeAccounts,
    spikeEntries,
  ];
}

typedef $$SpikeAccountsTableCreateCompanionBuilder =
    SpikeAccountsCompanion Function({
      required String id,
      required String name,
      Value<int> rowid,
    });
typedef $$SpikeAccountsTableUpdateCompanionBuilder =
    SpikeAccountsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<int> rowid,
    });

final class $$SpikeAccountsTableReferences
    extends BaseReferences<_$SpikeDatabase, $SpikeAccountsTable, SpikeAccount> {
  $$SpikeAccountsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$SpikeEntriesTable, List<SpikeEntry>>
  _spikeEntriesRefsTable(_$SpikeDatabase db) => MultiTypedResultKey.fromTable(
    db.spikeEntries,
    aliasName: 'spike_accounts__id__spike_entries__account_id',
  );

  $$SpikeEntriesTableProcessedTableManager get spikeEntriesRefs {
    final manager = $$SpikeEntriesTableTableManager(
      $_db,
      $_db.spikeEntries,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_spikeEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SpikeAccountsTableFilterComposer
    extends Composer<_$SpikeDatabase, $SpikeAccountsTable> {
  $$SpikeAccountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> spikeEntriesRefs(
    Expression<bool> Function($$SpikeEntriesTableFilterComposer f) f,
  ) {
    final $$SpikeEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.spikeEntries,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SpikeEntriesTableFilterComposer(
            $db: $db,
            $table: $db.spikeEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SpikeAccountsTableOrderingComposer
    extends Composer<_$SpikeDatabase, $SpikeAccountsTable> {
  $$SpikeAccountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SpikeAccountsTableAnnotationComposer
    extends Composer<_$SpikeDatabase, $SpikeAccountsTable> {
  $$SpikeAccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  Expression<T> spikeEntriesRefs<T extends Object>(
    Expression<T> Function($$SpikeEntriesTableAnnotationComposer a) f,
  ) {
    final $$SpikeEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.spikeEntries,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SpikeEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.spikeEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SpikeAccountsTableTableManager
    extends
        RootTableManager<
          _$SpikeDatabase,
          $SpikeAccountsTable,
          SpikeAccount,
          $$SpikeAccountsTableFilterComposer,
          $$SpikeAccountsTableOrderingComposer,
          $$SpikeAccountsTableAnnotationComposer,
          $$SpikeAccountsTableCreateCompanionBuilder,
          $$SpikeAccountsTableUpdateCompanionBuilder,
          (SpikeAccount, $$SpikeAccountsTableReferences),
          SpikeAccount,
          PrefetchHooks Function({bool spikeEntriesRefs})
        > {
  $$SpikeAccountsTableTableManager(
    _$SpikeDatabase db,
    $SpikeAccountsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SpikeAccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SpikeAccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SpikeAccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SpikeAccountsCompanion(id: id, name: name, rowid: rowid),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<int> rowid = const Value.absent(),
              }) => SpikeAccountsCompanion.insert(
                id: id,
                name: name,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SpikeAccountsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({spikeEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (spikeEntriesRefs) db.spikeEntries],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (spikeEntriesRefs)
                    await $_getPrefetchedData<
                      SpikeAccount,
                      $SpikeAccountsTable,
                      SpikeEntry
                    >(
                      currentTable: table,
                      referencedTable: $$SpikeAccountsTableReferences
                          ._spikeEntriesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SpikeAccountsTableReferences(
                            db,
                            table,
                            p0,
                          ).spikeEntriesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.accountId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SpikeAccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$SpikeDatabase,
      $SpikeAccountsTable,
      SpikeAccount,
      $$SpikeAccountsTableFilterComposer,
      $$SpikeAccountsTableOrderingComposer,
      $$SpikeAccountsTableAnnotationComposer,
      $$SpikeAccountsTableCreateCompanionBuilder,
      $$SpikeAccountsTableUpdateCompanionBuilder,
      (SpikeAccount, $$SpikeAccountsTableReferences),
      SpikeAccount,
      PrefetchHooks Function({bool spikeEntriesRefs})
    >;
typedef $$SpikeEntriesTableCreateCompanionBuilder =
    SpikeEntriesCompanion Function({
      required String id,
      required String accountId,
      required int amountMinor,
      Value<int> rowid,
    });
typedef $$SpikeEntriesTableUpdateCompanionBuilder =
    SpikeEntriesCompanion Function({
      Value<String> id,
      Value<String> accountId,
      Value<int> amountMinor,
      Value<int> rowid,
    });

final class $$SpikeEntriesTableReferences
    extends BaseReferences<_$SpikeDatabase, $SpikeEntriesTable, SpikeEntry> {
  $$SpikeEntriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SpikeAccountsTable _accountIdTable(_$SpikeDatabase db) => db
      .spikeAccounts
      .createAlias('spike_entries__account_id__spike_accounts__id');

  $$SpikeAccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$SpikeAccountsTableTableManager(
      $_db,
      $_db.spikeAccounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SpikeEntriesTableFilterComposer
    extends Composer<_$SpikeDatabase, $SpikeEntriesTable> {
  $$SpikeEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  $$SpikeAccountsTableFilterComposer get accountId {
    final $$SpikeAccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.spikeAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SpikeAccountsTableFilterComposer(
            $db: $db,
            $table: $db.spikeAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SpikeEntriesTableOrderingComposer
    extends Composer<_$SpikeDatabase, $SpikeEntriesTable> {
  $$SpikeEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  $$SpikeAccountsTableOrderingComposer get accountId {
    final $$SpikeAccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.spikeAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SpikeAccountsTableOrderingComposer(
            $db: $db,
            $table: $db.spikeAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SpikeEntriesTableAnnotationComposer
    extends Composer<_$SpikeDatabase, $SpikeEntriesTable> {
  $$SpikeEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  $$SpikeAccountsTableAnnotationComposer get accountId {
    final $$SpikeAccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.spikeAccounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SpikeAccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.spikeAccounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SpikeEntriesTableTableManager
    extends
        RootTableManager<
          _$SpikeDatabase,
          $SpikeEntriesTable,
          SpikeEntry,
          $$SpikeEntriesTableFilterComposer,
          $$SpikeEntriesTableOrderingComposer,
          $$SpikeEntriesTableAnnotationComposer,
          $$SpikeEntriesTableCreateCompanionBuilder,
          $$SpikeEntriesTableUpdateCompanionBuilder,
          (SpikeEntry, $$SpikeEntriesTableReferences),
          SpikeEntry,
          PrefetchHooks Function({bool accountId})
        > {
  $$SpikeEntriesTableTableManager(_$SpikeDatabase db, $SpikeEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SpikeEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SpikeEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SpikeEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SpikeEntriesCompanion(
                id: id,
                accountId: accountId,
                amountMinor: amountMinor,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String accountId,
                required int amountMinor,
                Value<int> rowid = const Value.absent(),
              }) => SpikeEntriesCompanion.insert(
                id: id,
                accountId: accountId,
                amountMinor: amountMinor,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SpikeEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({accountId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (accountId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.accountId,
                                referencedTable: $$SpikeEntriesTableReferences
                                    ._accountIdTable(db),
                                referencedColumn: $$SpikeEntriesTableReferences
                                    ._accountIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SpikeEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$SpikeDatabase,
      $SpikeEntriesTable,
      SpikeEntry,
      $$SpikeEntriesTableFilterComposer,
      $$SpikeEntriesTableOrderingComposer,
      $$SpikeEntriesTableAnnotationComposer,
      $$SpikeEntriesTableCreateCompanionBuilder,
      $$SpikeEntriesTableUpdateCompanionBuilder,
      (SpikeEntry, $$SpikeEntriesTableReferences),
      SpikeEntry,
      PrefetchHooks Function({bool accountId})
    >;

class $SpikeDatabaseManager {
  final _$SpikeDatabase _db;
  $SpikeDatabaseManager(this._db);
  $$SpikeAccountsTableTableManager get spikeAccounts =>
      $$SpikeAccountsTableTableManager(_db, _db.spikeAccounts);
  $$SpikeEntriesTableTableManager get spikeEntries =>
      $$SpikeEntriesTableTableManager(_db, _db.spikeEntries);
}
