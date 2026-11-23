// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'centsy_database.dart';

// ignore_for_file: type=lint
class $CurrencyTableTable extends CurrencyTable
    with TableInfo<$CurrencyTableTable, CurrencyRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CurrencyTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    check: () => code.length.equals(3),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exponentMeta = const VerificationMeta(
    'exponent',
  );
  @override
  late final GeneratedColumn<int> exponent = GeneratedColumn<int>(
    'exponent',
    aliasedName,
    false,
    check: () => ComparableExpr(exponent).isBetweenValues(0, 4),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _symbolMeta = const VerificationMeta('symbol');
  @override
  late final GeneratedColumn<String> symbol = GeneratedColumn<String>(
    'symbol',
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
  List<GeneratedColumn> get $columns => [code, exponent, symbol, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'currencies';
  @override
  VerificationContext validateIntegrity(
    Insertable<CurrencyRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('exponent')) {
      context.handle(
        _exponentMeta,
        exponent.isAcceptableOrUnknown(data['exponent']!, _exponentMeta),
      );
    } else if (isInserting) {
      context.missing(_exponentMeta);
    }
    if (data.containsKey('symbol')) {
      context.handle(
        _symbolMeta,
        symbol.isAcceptableOrUnknown(data['symbol']!, _symbolMeta),
      );
    } else if (isInserting) {
      context.missing(_symbolMeta);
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
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  CurrencyRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CurrencyRow(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      exponent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exponent'],
      )!,
      symbol: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}symbol'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
    );
  }

  @override
  $CurrencyTableTable createAlias(String alias) {
    return $CurrencyTableTable(attachedDatabase, alias);
  }
}

class CurrencyRow extends DataClass implements Insertable<CurrencyRow> {
  final String code;
  final int exponent;
  final String symbol;
  final String name;
  const CurrencyRow({
    required this.code,
    required this.exponent,
    required this.symbol,
    required this.name,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['exponent'] = Variable<int>(exponent);
    map['symbol'] = Variable<String>(symbol);
    map['name'] = Variable<String>(name);
    return map;
  }

  CurrencyTableCompanion toCompanion(bool nullToAbsent) {
    return CurrencyTableCompanion(
      code: Value(code),
      exponent: Value(exponent),
      symbol: Value(symbol),
      name: Value(name),
    );
  }

  factory CurrencyRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CurrencyRow(
      code: serializer.fromJson<String>(json['code']),
      exponent: serializer.fromJson<int>(json['exponent']),
      symbol: serializer.fromJson<String>(json['symbol']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'exponent': serializer.toJson<int>(exponent),
      'symbol': serializer.toJson<String>(symbol),
      'name': serializer.toJson<String>(name),
    };
  }

  CurrencyRow copyWith({
    String? code,
    int? exponent,
    String? symbol,
    String? name,
  }) => CurrencyRow(
    code: code ?? this.code,
    exponent: exponent ?? this.exponent,
    symbol: symbol ?? this.symbol,
    name: name ?? this.name,
  );
  CurrencyRow copyWithCompanion(CurrencyTableCompanion data) {
    return CurrencyRow(
      code: data.code.present ? data.code.value : this.code,
      exponent: data.exponent.present ? data.exponent.value : this.exponent,
      symbol: data.symbol.present ? data.symbol.value : this.symbol,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CurrencyRow(')
          ..write('code: $code, ')
          ..write('exponent: $exponent, ')
          ..write('symbol: $symbol, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(code, exponent, symbol, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CurrencyRow &&
          other.code == this.code &&
          other.exponent == this.exponent &&
          other.symbol == this.symbol &&
          other.name == this.name);
}

class CurrencyTableCompanion extends UpdateCompanion<CurrencyRow> {
  final Value<String> code;
  final Value<int> exponent;
  final Value<String> symbol;
  final Value<String> name;
  final Value<int> rowid;
  const CurrencyTableCompanion({
    this.code = const Value.absent(),
    this.exponent = const Value.absent(),
    this.symbol = const Value.absent(),
    this.name = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CurrencyTableCompanion.insert({
    required String code,
    required int exponent,
    required String symbol,
    required String name,
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       exponent = Value(exponent),
       symbol = Value(symbol),
       name = Value(name);
  static Insertable<CurrencyRow> custom({
    Expression<String>? code,
    Expression<int>? exponent,
    Expression<String>? symbol,
    Expression<String>? name,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (exponent != null) 'exponent': exponent,
      if (symbol != null) 'symbol': symbol,
      if (name != null) 'name': name,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CurrencyTableCompanion copyWith({
    Value<String>? code,
    Value<int>? exponent,
    Value<String>? symbol,
    Value<String>? name,
    Value<int>? rowid,
  }) {
    return CurrencyTableCompanion(
      code: code ?? this.code,
      exponent: exponent ?? this.exponent,
      symbol: symbol ?? this.symbol,
      name: name ?? this.name,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (exponent.present) {
      map['exponent'] = Variable<int>(exponent.value);
    }
    if (symbol.present) {
      map['symbol'] = Variable<String>(symbol.value);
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
    return (StringBuffer('CurrencyTableCompanion(')
          ..write('code: $code, ')
          ..write('exponent: $exponent, ')
          ..write('symbol: $symbol, ')
          ..write('name: $name, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProfileTableTable extends ProfileTable
    with TableInfo<$ProfileTableTable, ProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfileTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _baseCurrencyMeta = const VerificationMeta(
    'baseCurrency',
  );
  @override
  late final GeneratedColumn<String> baseCurrency = GeneratedColumn<String>(
    'base_currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _remoteUserIdMeta = const VerificationMeta(
    'remoteUserId',
  );
  @override
  late final GeneratedColumn<String> remoteUserId = GeneratedColumn<String>(
    'remote_user_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _cloudEnabledMeta = const VerificationMeta(
    'cloudEnabled',
  );
  @override
  late final GeneratedColumn<bool> cloudEnabled = GeneratedColumn<bool>(
    'cloud_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("cloud_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    displayName,
    baseCurrency,
    remoteUserId,
    cloudEnabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('base_currency')) {
      context.handle(
        _baseCurrencyMeta,
        baseCurrency.isAcceptableOrUnknown(
          data['base_currency']!,
          _baseCurrencyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_baseCurrencyMeta);
    }
    if (data.containsKey('remote_user_id')) {
      context.handle(
        _remoteUserIdMeta,
        remoteUserId.isAcceptableOrUnknown(
          data['remote_user_id']!,
          _remoteUserIdMeta,
        ),
      );
    }
    if (data.containsKey('cloud_enabled')) {
      context.handle(
        _cloudEnabledMeta,
        cloudEnabled.isAcceptableOrUnknown(
          data['cloud_enabled']!,
          _cloudEnabledMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      ),
      baseCurrency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_currency'],
      )!,
      remoteUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_user_id'],
      ),
      cloudEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}cloud_enabled'],
      )!,
    );
  }

  @override
  $ProfileTableTable createAlias(String alias) {
    return $ProfileTableTable(attachedDatabase, alias);
  }
}

class ProfileRow extends DataClass implements Insertable<ProfileRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String? displayName;
  final String baseCurrency;
  final String? remoteUserId;
  final bool cloudEnabled;
  const ProfileRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    this.displayName,
    required this.baseCurrency,
    this.remoteUserId,
    required this.cloudEnabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    if (!nullToAbsent || displayName != null) {
      map['display_name'] = Variable<String>(displayName);
    }
    map['base_currency'] = Variable<String>(baseCurrency);
    if (!nullToAbsent || remoteUserId != null) {
      map['remote_user_id'] = Variable<String>(remoteUserId);
    }
    map['cloud_enabled'] = Variable<bool>(cloudEnabled);
    return map;
  }

  ProfileTableCompanion toCompanion(bool nullToAbsent) {
    return ProfileTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      displayName: displayName == null && nullToAbsent
          ? const Value.absent()
          : Value(displayName),
      baseCurrency: Value(baseCurrency),
      remoteUserId: remoteUserId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteUserId),
      cloudEnabled: Value(cloudEnabled),
    );
  }

  factory ProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProfileRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      displayName: serializer.fromJson<String?>(json['displayName']),
      baseCurrency: serializer.fromJson<String>(json['baseCurrency']),
      remoteUserId: serializer.fromJson<String?>(json['remoteUserId']),
      cloudEnabled: serializer.fromJson<bool>(json['cloudEnabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'displayName': serializer.toJson<String?>(displayName),
      'baseCurrency': serializer.toJson<String>(baseCurrency),
      'remoteUserId': serializer.toJson<String?>(remoteUserId),
      'cloudEnabled': serializer.toJson<bool>(cloudEnabled),
    };
  }

  ProfileRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    Value<String?> displayName = const Value.absent(),
    String? baseCurrency,
    Value<String?> remoteUserId = const Value.absent(),
    bool? cloudEnabled,
  }) => ProfileRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    displayName: displayName.present ? displayName.value : this.displayName,
    baseCurrency: baseCurrency ?? this.baseCurrency,
    remoteUserId: remoteUserId.present ? remoteUserId.value : this.remoteUserId,
    cloudEnabled: cloudEnabled ?? this.cloudEnabled,
  );
  ProfileRow copyWithCompanion(ProfileTableCompanion data) {
    return ProfileRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      baseCurrency: data.baseCurrency.present
          ? data.baseCurrency.value
          : this.baseCurrency,
      remoteUserId: data.remoteUserId.present
          ? data.remoteUserId.value
          : this.remoteUserId,
      cloudEnabled: data.cloudEnabled.present
          ? data.cloudEnabled.value
          : this.cloudEnabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProfileRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('displayName: $displayName, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('remoteUserId: $remoteUserId, ')
          ..write('cloudEnabled: $cloudEnabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    displayName,
    baseCurrency,
    remoteUserId,
    cloudEnabled,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProfileRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.displayName == this.displayName &&
          other.baseCurrency == this.baseCurrency &&
          other.remoteUserId == this.remoteUserId &&
          other.cloudEnabled == this.cloudEnabled);
}

class ProfileTableCompanion extends UpdateCompanion<ProfileRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String?> displayName;
  final Value<String> baseCurrency;
  final Value<String?> remoteUserId;
  final Value<bool> cloudEnabled;
  final Value<int> rowid;
  const ProfileTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.displayName = const Value.absent(),
    this.baseCurrency = const Value.absent(),
    this.remoteUserId = const Value.absent(),
    this.cloudEnabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfileTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.displayName = const Value.absent(),
    required String baseCurrency,
    this.remoteUserId = const Value.absent(),
    this.cloudEnabled = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       baseCurrency = Value(baseCurrency);
  static Insertable<ProfileRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? displayName,
    Expression<String>? baseCurrency,
    Expression<String>? remoteUserId,
    Expression<bool>? cloudEnabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (displayName != null) 'display_name': displayName,
      if (baseCurrency != null) 'base_currency': baseCurrency,
      if (remoteUserId != null) 'remote_user_id': remoteUserId,
      if (cloudEnabled != null) 'cloud_enabled': cloudEnabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfileTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String?>? displayName,
    Value<String>? baseCurrency,
    Value<String?>? remoteUserId,
    Value<bool>? cloudEnabled,
    Value<int>? rowid,
  }) {
    return ProfileTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      displayName: displayName ?? this.displayName,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      remoteUserId: remoteUserId ?? this.remoteUserId,
      cloudEnabled: cloudEnabled ?? this.cloudEnabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (baseCurrency.present) {
      map['base_currency'] = Variable<String>(baseCurrency.value);
    }
    if (remoteUserId.present) {
      map['remote_user_id'] = Variable<String>(remoteUserId.value);
    }
    if (cloudEnabled.present) {
      map['cloud_enabled'] = Variable<bool>(cloudEnabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfileTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('displayName: $displayName, ')
          ..write('baseCurrency: $baseCurrency, ')
          ..write('remoteUserId: $remoteUserId, ')
          ..write('cloudEnabled: $cloudEnabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AccountTableTable extends AccountTable
    with TableInfo<$AccountTableTable, AccountRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    check: () => ComparableExpr(
      StringExpressionOperators(name).trim().length,
    ).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<AccountKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<AccountKind>($AccountTableTable.$converterkind);
  @override
  late final GeneratedColumnWithTypeConverter<AccountClass, String>
  accountClass = GeneratedColumn<String>(
    'account_class',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<AccountClass>($AccountTableTable.$converteraccountClass);
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _institutionMeta = const VerificationMeta(
    'institution',
  );
  @override
  late final GeneratedColumn<String> institution = GeneratedColumn<String>(
    'institution',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _includeInNetWorthMeta = const VerificationMeta(
    'includeInNetWorth',
  );
  @override
  late final GeneratedColumn<bool> includeInNetWorth = GeneratedColumn<bool>(
    'include_in_net_worth',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("include_in_net_worth" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _isSpendableMeta = const VerificationMeta(
    'isSpendable',
  );
  @override
  late final GeneratedColumn<bool> isSpendable = GeneratedColumn<bool>(
    'is_spendable',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_spendable" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _creditLimitMinorMeta = const VerificationMeta(
    'creditLimitMinor',
  );
  @override
  late final GeneratedColumn<int> creditLimitMinor = GeneratedColumn<int>(
    'credit_limit_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statementDayMeta = const VerificationMeta(
    'statementDay',
  );
  @override
  late final GeneratedColumn<int> statementDay = GeneratedColumn<int>(
    'statement_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueDayMeta = const VerificationMeta('dueDay');
  @override
  late final GeneratedColumn<int> dueDay = GeneratedColumn<int>(
    'due_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueReminderDaysMeta = const VerificationMeta(
    'dueReminderDays',
  );
  @override
  late final GeneratedColumn<int> dueReminderDays = GeneratedColumn<int>(
    'due_reminder_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints:
        'NULL CHECK (due_reminder_days IS NULL OR (kind = \'credit_card\' AND due_reminder_days BETWEEN 0 AND 30))',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    kind,
    accountClass,
    currencyCode,
    institution,
    icon,
    color,
    sortOrder,
    notes,
    includeInNetWorth,
    isSpendable,
    isArchived,
    creditLimitMinor,
    statementDay,
    dueDay,
    dueReminderDays,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<AccountRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currencyCodeMeta);
    }
    if (data.containsKey('institution')) {
      context.handle(
        _institutionMeta,
        institution.isAcceptableOrUnknown(
          data['institution']!,
          _institutionMeta,
        ),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('include_in_net_worth')) {
      context.handle(
        _includeInNetWorthMeta,
        includeInNetWorth.isAcceptableOrUnknown(
          data['include_in_net_worth']!,
          _includeInNetWorthMeta,
        ),
      );
    }
    if (data.containsKey('is_spendable')) {
      context.handle(
        _isSpendableMeta,
        isSpendable.isAcceptableOrUnknown(
          data['is_spendable']!,
          _isSpendableMeta,
        ),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('credit_limit_minor')) {
      context.handle(
        _creditLimitMinorMeta,
        creditLimitMinor.isAcceptableOrUnknown(
          data['credit_limit_minor']!,
          _creditLimitMinorMeta,
        ),
      );
    }
    if (data.containsKey('statement_day')) {
      context.handle(
        _statementDayMeta,
        statementDay.isAcceptableOrUnknown(
          data['statement_day']!,
          _statementDayMeta,
        ),
      );
    }
    if (data.containsKey('due_day')) {
      context.handle(
        _dueDayMeta,
        dueDay.isAcceptableOrUnknown(data['due_day']!, _dueDayMeta),
      );
    }
    if (data.containsKey('due_reminder_days')) {
      context.handle(
        _dueReminderDaysMeta,
        dueReminderDays.isAcceptableOrUnknown(
          data['due_reminder_days']!,
          _dueReminderDaysMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AccountRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: $AccountTableTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      accountClass: $AccountTableTable.$converteraccountClass.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}account_class'],
        )!,
      ),
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      )!,
      institution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}institution'],
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      includeInNetWorth: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}include_in_net_worth'],
      )!,
      isSpendable: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_spendable'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      creditLimitMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}credit_limit_minor'],
      ),
      statementDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}statement_day'],
      ),
      dueDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}due_day'],
      ),
      dueReminderDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}due_reminder_days'],
      ),
    );
  }

  @override
  $AccountTableTable createAlias(String alias) {
    return $AccountTableTable(attachedDatabase, alias);
  }

  static TypeConverter<AccountKind, String> $converterkind =
      const CodedEnumConverter(AccountKind.values);
  static TypeConverter<AccountClass, String> $converteraccountClass =
      const CodedEnumConverter(AccountClass.values);
}

class AccountRow extends DataClass implements Insertable<AccountRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String name;
  final AccountKind kind;
  final AccountClass accountClass;

  /// Immutable once the account has entries (trigger).
  final String currencyCode;
  final String? institution;
  final String? icon;

  /// ARGB32.
  final int? color;
  final int sortOrder;
  final String? notes;
  final bool includeInNetWorth;
  final bool isSpendable;
  final bool isArchived;
  final int? creditLimitMinor;
  final int? statementDay;
  final int? dueDay;

  /// Days before each payment due date to remind (0: on the day); null:
  /// no reminder. Credit cards only (schema v6, M4.2). A column CHECK, so
  /// the migration adds it with ALTER TABLE.
  final int? dueReminderDays;
  const AccountRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.name,
    required this.kind,
    required this.accountClass,
    required this.currencyCode,
    this.institution,
    this.icon,
    this.color,
    required this.sortOrder,
    this.notes,
    required this.includeInNetWorth,
    required this.isSpendable,
    required this.isArchived,
    this.creditLimitMinor,
    this.statementDay,
    this.dueDay,
    this.dueReminderDays,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['name'] = Variable<String>(name);
    {
      map['kind'] = Variable<String>(
        $AccountTableTable.$converterkind.toSql(kind),
      );
    }
    {
      map['account_class'] = Variable<String>(
        $AccountTableTable.$converteraccountClass.toSql(accountClass),
      );
    }
    map['currency_code'] = Variable<String>(currencyCode);
    if (!nullToAbsent || institution != null) {
      map['institution'] = Variable<String>(institution);
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<int>(color);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['include_in_net_worth'] = Variable<bool>(includeInNetWorth);
    map['is_spendable'] = Variable<bool>(isSpendable);
    map['is_archived'] = Variable<bool>(isArchived);
    if (!nullToAbsent || creditLimitMinor != null) {
      map['credit_limit_minor'] = Variable<int>(creditLimitMinor);
    }
    if (!nullToAbsent || statementDay != null) {
      map['statement_day'] = Variable<int>(statementDay);
    }
    if (!nullToAbsent || dueDay != null) {
      map['due_day'] = Variable<int>(dueDay);
    }
    if (!nullToAbsent || dueReminderDays != null) {
      map['due_reminder_days'] = Variable<int>(dueReminderDays);
    }
    return map;
  }

  AccountTableCompanion toCompanion(bool nullToAbsent) {
    return AccountTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      name: Value(name),
      kind: Value(kind),
      accountClass: Value(accountClass),
      currencyCode: Value(currencyCode),
      institution: institution == null && nullToAbsent
          ? const Value.absent()
          : Value(institution),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      sortOrder: Value(sortOrder),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      includeInNetWorth: Value(includeInNetWorth),
      isSpendable: Value(isSpendable),
      isArchived: Value(isArchived),
      creditLimitMinor: creditLimitMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(creditLimitMinor),
      statementDay: statementDay == null && nullToAbsent
          ? const Value.absent()
          : Value(statementDay),
      dueDay: dueDay == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDay),
      dueReminderDays: dueReminderDays == null && nullToAbsent
          ? const Value.absent()
          : Value(dueReminderDays),
    );
  }

  factory AccountRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<AccountKind>(json['kind']),
      accountClass: serializer.fromJson<AccountClass>(json['accountClass']),
      currencyCode: serializer.fromJson<String>(json['currencyCode']),
      institution: serializer.fromJson<String?>(json['institution']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<int?>(json['color']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      notes: serializer.fromJson<String?>(json['notes']),
      includeInNetWorth: serializer.fromJson<bool>(json['includeInNetWorth']),
      isSpendable: serializer.fromJson<bool>(json['isSpendable']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      creditLimitMinor: serializer.fromJson<int?>(json['creditLimitMinor']),
      statementDay: serializer.fromJson<int?>(json['statementDay']),
      dueDay: serializer.fromJson<int?>(json['dueDay']),
      dueReminderDays: serializer.fromJson<int?>(json['dueReminderDays']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<AccountKind>(kind),
      'accountClass': serializer.toJson<AccountClass>(accountClass),
      'currencyCode': serializer.toJson<String>(currencyCode),
      'institution': serializer.toJson<String?>(institution),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<int?>(color),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'notes': serializer.toJson<String?>(notes),
      'includeInNetWorth': serializer.toJson<bool>(includeInNetWorth),
      'isSpendable': serializer.toJson<bool>(isSpendable),
      'isArchived': serializer.toJson<bool>(isArchived),
      'creditLimitMinor': serializer.toJson<int?>(creditLimitMinor),
      'statementDay': serializer.toJson<int?>(statementDay),
      'dueDay': serializer.toJson<int?>(dueDay),
      'dueReminderDays': serializer.toJson<int?>(dueReminderDays),
    };
  }

  AccountRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? name,
    AccountKind? kind,
    AccountClass? accountClass,
    String? currencyCode,
    Value<String?> institution = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    Value<int?> color = const Value.absent(),
    int? sortOrder,
    Value<String?> notes = const Value.absent(),
    bool? includeInNetWorth,
    bool? isSpendable,
    bool? isArchived,
    Value<int?> creditLimitMinor = const Value.absent(),
    Value<int?> statementDay = const Value.absent(),
    Value<int?> dueDay = const Value.absent(),
    Value<int?> dueReminderDays = const Value.absent(),
  }) => AccountRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    accountClass: accountClass ?? this.accountClass,
    currencyCode: currencyCode ?? this.currencyCode,
    institution: institution.present ? institution.value : this.institution,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
    sortOrder: sortOrder ?? this.sortOrder,
    notes: notes.present ? notes.value : this.notes,
    includeInNetWorth: includeInNetWorth ?? this.includeInNetWorth,
    isSpendable: isSpendable ?? this.isSpendable,
    isArchived: isArchived ?? this.isArchived,
    creditLimitMinor: creditLimitMinor.present
        ? creditLimitMinor.value
        : this.creditLimitMinor,
    statementDay: statementDay.present ? statementDay.value : this.statementDay,
    dueDay: dueDay.present ? dueDay.value : this.dueDay,
    dueReminderDays: dueReminderDays.present
        ? dueReminderDays.value
        : this.dueReminderDays,
  );
  AccountRow copyWithCompanion(AccountTableCompanion data) {
    return AccountRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      accountClass: data.accountClass.present
          ? data.accountClass.value
          : this.accountClass,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      institution: data.institution.present
          ? data.institution.value
          : this.institution,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      notes: data.notes.present ? data.notes.value : this.notes,
      includeInNetWorth: data.includeInNetWorth.present
          ? data.includeInNetWorth.value
          : this.includeInNetWorth,
      isSpendable: data.isSpendable.present
          ? data.isSpendable.value
          : this.isSpendable,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      creditLimitMinor: data.creditLimitMinor.present
          ? data.creditLimitMinor.value
          : this.creditLimitMinor,
      statementDay: data.statementDay.present
          ? data.statementDay.value
          : this.statementDay,
      dueDay: data.dueDay.present ? data.dueDay.value : this.dueDay,
      dueReminderDays: data.dueReminderDays.present
          ? data.dueReminderDays.value
          : this.dueReminderDays,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('accountClass: $accountClass, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('institution: $institution, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('notes: $notes, ')
          ..write('includeInNetWorth: $includeInNetWorth, ')
          ..write('isSpendable: $isSpendable, ')
          ..write('isArchived: $isArchived, ')
          ..write('creditLimitMinor: $creditLimitMinor, ')
          ..write('statementDay: $statementDay, ')
          ..write('dueDay: $dueDay, ')
          ..write('dueReminderDays: $dueReminderDays')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    kind,
    accountClass,
    currencyCode,
    institution,
    icon,
    color,
    sortOrder,
    notes,
    includeInNetWorth,
    isSpendable,
    isArchived,
    creditLimitMinor,
    statementDay,
    dueDay,
    dueReminderDays,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.accountClass == this.accountClass &&
          other.currencyCode == this.currencyCode &&
          other.institution == this.institution &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.sortOrder == this.sortOrder &&
          other.notes == this.notes &&
          other.includeInNetWorth == this.includeInNetWorth &&
          other.isSpendable == this.isSpendable &&
          other.isArchived == this.isArchived &&
          other.creditLimitMinor == this.creditLimitMinor &&
          other.statementDay == this.statementDay &&
          other.dueDay == this.dueDay &&
          other.dueReminderDays == this.dueReminderDays);
}

class AccountTableCompanion extends UpdateCompanion<AccountRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> name;
  final Value<AccountKind> kind;
  final Value<AccountClass> accountClass;
  final Value<String> currencyCode;
  final Value<String?> institution;
  final Value<String?> icon;
  final Value<int?> color;
  final Value<int> sortOrder;
  final Value<String?> notes;
  final Value<bool> includeInNetWorth;
  final Value<bool> isSpendable;
  final Value<bool> isArchived;
  final Value<int?> creditLimitMinor;
  final Value<int?> statementDay;
  final Value<int?> dueDay;
  final Value<int?> dueReminderDays;
  final Value<int> rowid;
  const AccountTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.accountClass = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.institution = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.notes = const Value.absent(),
    this.includeInNetWorth = const Value.absent(),
    this.isSpendable = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.creditLimitMinor = const Value.absent(),
    this.statementDay = const Value.absent(),
    this.dueDay = const Value.absent(),
    this.dueReminderDays = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String name,
    required AccountKind kind,
    required AccountClass accountClass,
    required String currencyCode,
    this.institution = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.notes = const Value.absent(),
    this.includeInNetWorth = const Value.absent(),
    this.isSpendable = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.creditLimitMinor = const Value.absent(),
    this.statementDay = const Value.absent(),
    this.dueDay = const Value.absent(),
    this.dueReminderDays = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       name = Value(name),
       kind = Value(kind),
       accountClass = Value(accountClass),
       currencyCode = Value(currencyCode);
  static Insertable<AccountRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<String>? accountClass,
    Expression<String>? currencyCode,
    Expression<String>? institution,
    Expression<String>? icon,
    Expression<int>? color,
    Expression<int>? sortOrder,
    Expression<String>? notes,
    Expression<bool>? includeInNetWorth,
    Expression<bool>? isSpendable,
    Expression<bool>? isArchived,
    Expression<int>? creditLimitMinor,
    Expression<int>? statementDay,
    Expression<int>? dueDay,
    Expression<int>? dueReminderDays,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (accountClass != null) 'account_class': accountClass,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (institution != null) 'institution': institution,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (notes != null) 'notes': notes,
      if (includeInNetWorth != null) 'include_in_net_worth': includeInNetWorth,
      if (isSpendable != null) 'is_spendable': isSpendable,
      if (isArchived != null) 'is_archived': isArchived,
      if (creditLimitMinor != null) 'credit_limit_minor': creditLimitMinor,
      if (statementDay != null) 'statement_day': statementDay,
      if (dueDay != null) 'due_day': dueDay,
      if (dueReminderDays != null) 'due_reminder_days': dueReminderDays,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? name,
    Value<AccountKind>? kind,
    Value<AccountClass>? accountClass,
    Value<String>? currencyCode,
    Value<String?>? institution,
    Value<String?>? icon,
    Value<int?>? color,
    Value<int>? sortOrder,
    Value<String?>? notes,
    Value<bool>? includeInNetWorth,
    Value<bool>? isSpendable,
    Value<bool>? isArchived,
    Value<int?>? creditLimitMinor,
    Value<int?>? statementDay,
    Value<int?>? dueDay,
    Value<int?>? dueReminderDays,
    Value<int>? rowid,
  }) {
    return AccountTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      accountClass: accountClass ?? this.accountClass,
      currencyCode: currencyCode ?? this.currencyCode,
      institution: institution ?? this.institution,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      notes: notes ?? this.notes,
      includeInNetWorth: includeInNetWorth ?? this.includeInNetWorth,
      isSpendable: isSpendable ?? this.isSpendable,
      isArchived: isArchived ?? this.isArchived,
      creditLimitMinor: creditLimitMinor ?? this.creditLimitMinor,
      statementDay: statementDay ?? this.statementDay,
      dueDay: dueDay ?? this.dueDay,
      dueReminderDays: dueReminderDays ?? this.dueReminderDays,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $AccountTableTable.$converterkind.toSql(kind.value),
      );
    }
    if (accountClass.present) {
      map['account_class'] = Variable<String>(
        $AccountTableTable.$converteraccountClass.toSql(accountClass.value),
      );
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (institution.present) {
      map['institution'] = Variable<String>(institution.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (includeInNetWorth.present) {
      map['include_in_net_worth'] = Variable<bool>(includeInNetWorth.value);
    }
    if (isSpendable.present) {
      map['is_spendable'] = Variable<bool>(isSpendable.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (creditLimitMinor.present) {
      map['credit_limit_minor'] = Variable<int>(creditLimitMinor.value);
    }
    if (statementDay.present) {
      map['statement_day'] = Variable<int>(statementDay.value);
    }
    if (dueDay.present) {
      map['due_day'] = Variable<int>(dueDay.value);
    }
    if (dueReminderDays.present) {
      map['due_reminder_days'] = Variable<int>(dueReminderDays.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('accountClass: $accountClass, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('institution: $institution, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('notes: $notes, ')
          ..write('includeInNetWorth: $includeInNetWorth, ')
          ..write('isSpendable: $isSpendable, ')
          ..write('isArchived: $isArchived, ')
          ..write('creditLimitMinor: $creditLimitMinor, ')
          ..write('statementDay: $statementDay, ')
          ..write('dueDay: $dueDay, ')
          ..write('dueReminderDays: $dueReminderDays, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryTableTable extends CategoryTable
    with TableInfo<$CategoryTableTable, CategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    check: () => ComparableExpr(
      StringExpressionOperators(name).trim().length,
    ).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<CategoryKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<CategoryKind>($CategoryTableTable.$converterkind);
  @override
  late final GeneratedColumnWithTypeConverter<SystemCategoryKey?, String>
  systemKey = GeneratedColumn<String>(
    'system_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  ).withConverter<SystemCategoryKey?>($CategoryTableTable.$convertersystemKey);
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    parentId,
    name,
    kind,
    systemKey,
    icon,
    color,
    isArchived,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: $CategoryTableTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      systemKey: $CategoryTableTable.$convertersystemKey.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}system_key'],
        ),
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      ),
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $CategoryTableTable createAlias(String alias) {
    return $CategoryTableTable(attachedDatabase, alias);
  }

  static TypeConverter<CategoryKind, String> $converterkind =
      const CodedEnumConverter(CategoryKind.values);
  static TypeConverter<SystemCategoryKey?, String?> $convertersystemKey =
      const NullAwareTypeConverter.wrap(
        CodedEnumConverter(SystemCategoryKey.values),
      );
}

class CategoryRow extends DataClass implements Insertable<CategoryRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;

  /// One level of nesting max, same kind and profile (trigger).
  final String? parentId;
  final String name;
  final CategoryKind kind;
  final SystemCategoryKey? systemKey;
  final String? icon;
  final int? color;
  final bool isArchived;
  final int sortOrder;
  const CategoryRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    this.parentId,
    required this.name,
    required this.kind,
    this.systemKey,
    this.icon,
    this.color,
    required this.isArchived,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['name'] = Variable<String>(name);
    {
      map['kind'] = Variable<String>(
        $CategoryTableTable.$converterkind.toSql(kind),
      );
    }
    if (!nullToAbsent || systemKey != null) {
      map['system_key'] = Variable<String>(
        $CategoryTableTable.$convertersystemKey.toSql(systemKey),
      );
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<int>(color);
    }
    map['is_archived'] = Variable<bool>(isArchived);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  CategoryTableCompanion toCompanion(bool nullToAbsent) {
    return CategoryTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      name: Value(name),
      kind: Value(kind),
      systemKey: systemKey == null && nullToAbsent
          ? const Value.absent()
          : Value(systemKey),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      isArchived: Value(isArchived),
      sortOrder: Value(sortOrder),
    );
  }

  factory CategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<CategoryKind>(json['kind']),
      systemKey: serializer.fromJson<SystemCategoryKey?>(json['systemKey']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<int?>(json['color']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'parentId': serializer.toJson<String?>(parentId),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<CategoryKind>(kind),
      'systemKey': serializer.toJson<SystemCategoryKey?>(systemKey),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<int?>(color),
      'isArchived': serializer.toJson<bool>(isArchived),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  CategoryRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    Value<String?> parentId = const Value.absent(),
    String? name,
    CategoryKind? kind,
    Value<SystemCategoryKey?> systemKey = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    Value<int?> color = const Value.absent(),
    bool? isArchived,
    int? sortOrder,
  }) => CategoryRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    parentId: parentId.present ? parentId.value : this.parentId,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    systemKey: systemKey.present ? systemKey.value : this.systemKey,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
    isArchived: isArchived ?? this.isArchived,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  CategoryRow copyWithCompanion(CategoryTableCompanion data) {
    return CategoryRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      systemKey: data.systemKey.present ? data.systemKey.value : this.systemKey,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('systemKey: $systemKey, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('isArchived: $isArchived, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    parentId,
    name,
    kind,
    systemKey,
    icon,
    color,
    isArchived,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.parentId == this.parentId &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.systemKey == this.systemKey &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.isArchived == this.isArchived &&
          other.sortOrder == this.sortOrder);
}

class CategoryTableCompanion extends UpdateCompanion<CategoryRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String?> parentId;
  final Value<String> name;
  final Value<CategoryKind> kind;
  final Value<SystemCategoryKey?> systemKey;
  final Value<String?> icon;
  final Value<int?> color;
  final Value<bool> isArchived;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const CategoryTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.parentId = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.systemKey = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    this.parentId = const Value.absent(),
    required String name,
    required CategoryKind kind,
    this.systemKey = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       name = Value(name),
       kind = Value(kind);
  static Insertable<CategoryRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? parentId,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<String>? systemKey,
    Expression<String>? icon,
    Expression<int>? color,
    Expression<bool>? isArchived,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (parentId != null) 'parent_id': parentId,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (systemKey != null) 'system_key': systemKey,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (isArchived != null) 'is_archived': isArchived,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String?>? parentId,
    Value<String>? name,
    Value<CategoryKind>? kind,
    Value<SystemCategoryKey?>? systemKey,
    Value<String?>? icon,
    Value<int?>? color,
    Value<bool>? isArchived,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return CategoryTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      systemKey: systemKey ?? this.systemKey,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isArchived: isArchived ?? this.isArchived,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $CategoryTableTable.$converterkind.toSql(kind.value),
      );
    }
    if (systemKey.present) {
      map['system_key'] = Variable<String>(
        $CategoryTableTable.$convertersystemKey.toSql(systemKey.value),
      );
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('systemKey: $systemKey, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('isArchived: $isArchived, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecurringTemplateTableTable extends RecurringTemplateTable
    with TableInfo<$RecurringTemplateTableTable, RecurringTemplateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecurringTemplateTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    check: () => ComparableExpr(
      StringExpressionOperators(name).trim().length,
    ).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransactionType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TransactionType>(
        $RecurringTemplateTableTable.$convertertype,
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
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _toAccountIdMeta = const VerificationMeta(
    'toAccountId',
  );
  @override
  late final GeneratedColumn<String> toAccountId = GeneratedColumn<String>(
    'to_account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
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
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _payeeMeta = const VerificationMeta('payee');
  @override
  late final GeneratedColumn<String> payee = GeneratedColumn<String>(
    'payee',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _memoMeta = const VerificationMeta('memo');
  @override
  late final GeneratedColumn<String> memo = GeneratedColumn<String>(
    'memo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleMeta = const VerificationMeta('rule');
  @override
  late final GeneratedColumn<String> rule = GeneratedColumn<String>(
    'rule',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startsOnMeta = const VerificationMeta(
    'startsOn',
  );
  @override
  late final GeneratedColumn<String> startsOn = GeneratedColumn<String>(
    'starts_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsOnMeta = const VerificationMeta('endsOn');
  @override
  late final GeneratedColumn<String> endsOn = GeneratedColumn<String>(
    'ends_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextDueOnMeta = const VerificationMeta(
    'nextDueOn',
  );
  @override
  late final GeneratedColumn<String> nextDueOn = GeneratedColumn<String>(
    'next_due_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _autoPostMeta = const VerificationMeta(
    'autoPost',
  );
  @override
  late final GeneratedColumn<bool> autoPost = GeneratedColumn<bool>(
    'auto_post',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_post" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _remindDaysBeforeMeta = const VerificationMeta(
    'remindDaysBefore',
  );
  @override
  late final GeneratedColumn<int> remindDaysBefore = GeneratedColumn<int>(
    'remind_days_before',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isPausedMeta = const VerificationMeta(
    'isPaused',
  );
  @override
  late final GeneratedColumn<bool> isPaused = GeneratedColumn<bool>(
    'is_paused',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_paused" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    type,
    accountId,
    toAccountId,
    categoryId,
    amountMinor,
    currencyCode,
    payee,
    memo,
    rule,
    startsOn,
    endsOn,
    nextDueOn,
    autoPost,
    remindDaysBefore,
    isPaused,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recurring_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecurringTemplateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('to_account_id')) {
      context.handle(
        _toAccountIdMeta,
        toAccountId.isAcceptableOrUnknown(
          data['to_account_id']!,
          _toAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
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
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currencyCodeMeta);
    }
    if (data.containsKey('payee')) {
      context.handle(
        _payeeMeta,
        payee.isAcceptableOrUnknown(data['payee']!, _payeeMeta),
      );
    }
    if (data.containsKey('memo')) {
      context.handle(
        _memoMeta,
        memo.isAcceptableOrUnknown(data['memo']!, _memoMeta),
      );
    }
    if (data.containsKey('rule')) {
      context.handle(
        _ruleMeta,
        rule.isAcceptableOrUnknown(data['rule']!, _ruleMeta),
      );
    } else if (isInserting) {
      context.missing(_ruleMeta);
    }
    if (data.containsKey('starts_on')) {
      context.handle(
        _startsOnMeta,
        startsOn.isAcceptableOrUnknown(data['starts_on']!, _startsOnMeta),
      );
    } else if (isInserting) {
      context.missing(_startsOnMeta);
    }
    if (data.containsKey('ends_on')) {
      context.handle(
        _endsOnMeta,
        endsOn.isAcceptableOrUnknown(data['ends_on']!, _endsOnMeta),
      );
    }
    if (data.containsKey('next_due_on')) {
      context.handle(
        _nextDueOnMeta,
        nextDueOn.isAcceptableOrUnknown(data['next_due_on']!, _nextDueOnMeta),
      );
    }
    if (data.containsKey('auto_post')) {
      context.handle(
        _autoPostMeta,
        autoPost.isAcceptableOrUnknown(data['auto_post']!, _autoPostMeta),
      );
    }
    if (data.containsKey('remind_days_before')) {
      context.handle(
        _remindDaysBeforeMeta,
        remindDaysBefore.isAcceptableOrUnknown(
          data['remind_days_before']!,
          _remindDaysBeforeMeta,
        ),
      );
    }
    if (data.containsKey('is_paused')) {
      context.handle(
        _isPausedMeta,
        isPaused.isAcceptableOrUnknown(data['is_paused']!, _isPausedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecurringTemplateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecurringTemplateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: $RecurringTemplateTableTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      toAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_account_id'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      )!,
      payee: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payee'],
      ),
      memo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo'],
      ),
      rule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule'],
      )!,
      startsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}starts_on'],
      )!,
      endsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ends_on'],
      ),
      nextDueOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_due_on'],
      ),
      autoPost: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_post'],
      )!,
      remindDaysBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}remind_days_before'],
      ),
      isPaused: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_paused'],
      )!,
    );
  }

  @override
  $RecurringTemplateTableTable createAlias(String alias) {
    return $RecurringTemplateTableTable(attachedDatabase, alias);
  }

  static TypeConverter<TransactionType, String> $convertertype =
      const CodedEnumConverter(TransactionType.values);
}

class RecurringTemplateRow extends DataClass
    implements Insertable<RecurringTemplateRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String name;

  /// expense, income or transfer.
  final TransactionType type;

  /// The account money leaves (expense, transfer) or arrives in (income).
  final String accountId;

  /// Transfers only: where the money goes.
  final String? toAccountId;

  /// Expense and income only: an expense or income category.
  final String? categoryId;

  /// Positive, in [currencyCode] (the accounts' currency, trigger).
  final int amountMinor;
  final String currencyCode;
  final String? payee;
  final String? memo;

  /// RRULE subset text (engine `RecurrenceRule`).
  final String rule;
  final String startsOn;
  final String? endsOn;
  final String? nextDueOn;

  /// Record each occurrence automatically on its date; otherwise it waits
  /// for the user to record or skip it.
  final bool autoPost;

  /// Days before the due date to remind (0 = on the day); null = none.
  final int? remindDaysBefore;
  final bool isPaused;
  const RecurringTemplateRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.name,
    required this.type,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    required this.amountMinor,
    required this.currencyCode,
    this.payee,
    this.memo,
    required this.rule,
    required this.startsOn,
    this.endsOn,
    this.nextDueOn,
    required this.autoPost,
    this.remindDaysBefore,
    required this.isPaused,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['name'] = Variable<String>(name);
    {
      map['type'] = Variable<String>(
        $RecurringTemplateTableTable.$convertertype.toSql(type),
      );
    }
    map['account_id'] = Variable<String>(accountId);
    if (!nullToAbsent || toAccountId != null) {
      map['to_account_id'] = Variable<String>(toAccountId);
    }
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    map['amount_minor'] = Variable<int>(amountMinor);
    map['currency_code'] = Variable<String>(currencyCode);
    if (!nullToAbsent || payee != null) {
      map['payee'] = Variable<String>(payee);
    }
    if (!nullToAbsent || memo != null) {
      map['memo'] = Variable<String>(memo);
    }
    map['rule'] = Variable<String>(rule);
    map['starts_on'] = Variable<String>(startsOn);
    if (!nullToAbsent || endsOn != null) {
      map['ends_on'] = Variable<String>(endsOn);
    }
    if (!nullToAbsent || nextDueOn != null) {
      map['next_due_on'] = Variable<String>(nextDueOn);
    }
    map['auto_post'] = Variable<bool>(autoPost);
    if (!nullToAbsent || remindDaysBefore != null) {
      map['remind_days_before'] = Variable<int>(remindDaysBefore);
    }
    map['is_paused'] = Variable<bool>(isPaused);
    return map;
  }

  RecurringTemplateTableCompanion toCompanion(bool nullToAbsent) {
    return RecurringTemplateTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      name: Value(name),
      type: Value(type),
      accountId: Value(accountId),
      toAccountId: toAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(toAccountId),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      amountMinor: Value(amountMinor),
      currencyCode: Value(currencyCode),
      payee: payee == null && nullToAbsent
          ? const Value.absent()
          : Value(payee),
      memo: memo == null && nullToAbsent ? const Value.absent() : Value(memo),
      rule: Value(rule),
      startsOn: Value(startsOn),
      endsOn: endsOn == null && nullToAbsent
          ? const Value.absent()
          : Value(endsOn),
      nextDueOn: nextDueOn == null && nullToAbsent
          ? const Value.absent()
          : Value(nextDueOn),
      autoPost: Value(autoPost),
      remindDaysBefore: remindDaysBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(remindDaysBefore),
      isPaused: Value(isPaused),
    );
  }

  factory RecurringTemplateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecurringTemplateRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<TransactionType>(json['type']),
      accountId: serializer.fromJson<String>(json['accountId']),
      toAccountId: serializer.fromJson<String?>(json['toAccountId']),
      categoryId: serializer.fromJson<String?>(json['categoryId']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      currencyCode: serializer.fromJson<String>(json['currencyCode']),
      payee: serializer.fromJson<String?>(json['payee']),
      memo: serializer.fromJson<String?>(json['memo']),
      rule: serializer.fromJson<String>(json['rule']),
      startsOn: serializer.fromJson<String>(json['startsOn']),
      endsOn: serializer.fromJson<String?>(json['endsOn']),
      nextDueOn: serializer.fromJson<String?>(json['nextDueOn']),
      autoPost: serializer.fromJson<bool>(json['autoPost']),
      remindDaysBefore: serializer.fromJson<int?>(json['remindDaysBefore']),
      isPaused: serializer.fromJson<bool>(json['isPaused']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<TransactionType>(type),
      'accountId': serializer.toJson<String>(accountId),
      'toAccountId': serializer.toJson<String?>(toAccountId),
      'categoryId': serializer.toJson<String?>(categoryId),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'currencyCode': serializer.toJson<String>(currencyCode),
      'payee': serializer.toJson<String?>(payee),
      'memo': serializer.toJson<String?>(memo),
      'rule': serializer.toJson<String>(rule),
      'startsOn': serializer.toJson<String>(startsOn),
      'endsOn': serializer.toJson<String?>(endsOn),
      'nextDueOn': serializer.toJson<String?>(nextDueOn),
      'autoPost': serializer.toJson<bool>(autoPost),
      'remindDaysBefore': serializer.toJson<int?>(remindDaysBefore),
      'isPaused': serializer.toJson<bool>(isPaused),
    };
  }

  RecurringTemplateRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? name,
    TransactionType? type,
    String? accountId,
    Value<String?> toAccountId = const Value.absent(),
    Value<String?> categoryId = const Value.absent(),
    int? amountMinor,
    String? currencyCode,
    Value<String?> payee = const Value.absent(),
    Value<String?> memo = const Value.absent(),
    String? rule,
    String? startsOn,
    Value<String?> endsOn = const Value.absent(),
    Value<String?> nextDueOn = const Value.absent(),
    bool? autoPost,
    Value<int?> remindDaysBefore = const Value.absent(),
    bool? isPaused,
  }) => RecurringTemplateRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    name: name ?? this.name,
    type: type ?? this.type,
    accountId: accountId ?? this.accountId,
    toAccountId: toAccountId.present ? toAccountId.value : this.toAccountId,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    amountMinor: amountMinor ?? this.amountMinor,
    currencyCode: currencyCode ?? this.currencyCode,
    payee: payee.present ? payee.value : this.payee,
    memo: memo.present ? memo.value : this.memo,
    rule: rule ?? this.rule,
    startsOn: startsOn ?? this.startsOn,
    endsOn: endsOn.present ? endsOn.value : this.endsOn,
    nextDueOn: nextDueOn.present ? nextDueOn.value : this.nextDueOn,
    autoPost: autoPost ?? this.autoPost,
    remindDaysBefore: remindDaysBefore.present
        ? remindDaysBefore.value
        : this.remindDaysBefore,
    isPaused: isPaused ?? this.isPaused,
  );
  RecurringTemplateRow copyWithCompanion(RecurringTemplateTableCompanion data) {
    return RecurringTemplateRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      toAccountId: data.toAccountId.present
          ? data.toAccountId.value
          : this.toAccountId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      payee: data.payee.present ? data.payee.value : this.payee,
      memo: data.memo.present ? data.memo.value : this.memo,
      rule: data.rule.present ? data.rule.value : this.rule,
      startsOn: data.startsOn.present ? data.startsOn.value : this.startsOn,
      endsOn: data.endsOn.present ? data.endsOn.value : this.endsOn,
      nextDueOn: data.nextDueOn.present ? data.nextDueOn.value : this.nextDueOn,
      autoPost: data.autoPost.present ? data.autoPost.value : this.autoPost,
      remindDaysBefore: data.remindDaysBefore.present
          ? data.remindDaysBefore.value
          : this.remindDaysBefore,
      isPaused: data.isPaused.present ? data.isPaused.value : this.isPaused,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecurringTemplateRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('accountId: $accountId, ')
          ..write('toAccountId: $toAccountId, ')
          ..write('categoryId: $categoryId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('payee: $payee, ')
          ..write('memo: $memo, ')
          ..write('rule: $rule, ')
          ..write('startsOn: $startsOn, ')
          ..write('endsOn: $endsOn, ')
          ..write('nextDueOn: $nextDueOn, ')
          ..write('autoPost: $autoPost, ')
          ..write('remindDaysBefore: $remindDaysBefore, ')
          ..write('isPaused: $isPaused')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    type,
    accountId,
    toAccountId,
    categoryId,
    amountMinor,
    currencyCode,
    payee,
    memo,
    rule,
    startsOn,
    endsOn,
    nextDueOn,
    autoPost,
    remindDaysBefore,
    isPaused,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecurringTemplateRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.name == this.name &&
          other.type == this.type &&
          other.accountId == this.accountId &&
          other.toAccountId == this.toAccountId &&
          other.categoryId == this.categoryId &&
          other.amountMinor == this.amountMinor &&
          other.currencyCode == this.currencyCode &&
          other.payee == this.payee &&
          other.memo == this.memo &&
          other.rule == this.rule &&
          other.startsOn == this.startsOn &&
          other.endsOn == this.endsOn &&
          other.nextDueOn == this.nextDueOn &&
          other.autoPost == this.autoPost &&
          other.remindDaysBefore == this.remindDaysBefore &&
          other.isPaused == this.isPaused);
}

class RecurringTemplateTableCompanion
    extends UpdateCompanion<RecurringTemplateRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> name;
  final Value<TransactionType> type;
  final Value<String> accountId;
  final Value<String?> toAccountId;
  final Value<String?> categoryId;
  final Value<int> amountMinor;
  final Value<String> currencyCode;
  final Value<String?> payee;
  final Value<String?> memo;
  final Value<String> rule;
  final Value<String> startsOn;
  final Value<String?> endsOn;
  final Value<String?> nextDueOn;
  final Value<bool> autoPost;
  final Value<int?> remindDaysBefore;
  final Value<bool> isPaused;
  final Value<int> rowid;
  const RecurringTemplateTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.accountId = const Value.absent(),
    this.toAccountId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.payee = const Value.absent(),
    this.memo = const Value.absent(),
    this.rule = const Value.absent(),
    this.startsOn = const Value.absent(),
    this.endsOn = const Value.absent(),
    this.nextDueOn = const Value.absent(),
    this.autoPost = const Value.absent(),
    this.remindDaysBefore = const Value.absent(),
    this.isPaused = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecurringTemplateTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String name,
    required TransactionType type,
    required String accountId,
    this.toAccountId = const Value.absent(),
    this.categoryId = const Value.absent(),
    required int amountMinor,
    required String currencyCode,
    this.payee = const Value.absent(),
    this.memo = const Value.absent(),
    required String rule,
    required String startsOn,
    this.endsOn = const Value.absent(),
    this.nextDueOn = const Value.absent(),
    this.autoPost = const Value.absent(),
    this.remindDaysBefore = const Value.absent(),
    this.isPaused = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       name = Value(name),
       type = Value(type),
       accountId = Value(accountId),
       amountMinor = Value(amountMinor),
       currencyCode = Value(currencyCode),
       rule = Value(rule),
       startsOn = Value(startsOn);
  static Insertable<RecurringTemplateRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? accountId,
    Expression<String>? toAccountId,
    Expression<String>? categoryId,
    Expression<int>? amountMinor,
    Expression<String>? currencyCode,
    Expression<String>? payee,
    Expression<String>? memo,
    Expression<String>? rule,
    Expression<String>? startsOn,
    Expression<String>? endsOn,
    Expression<String>? nextDueOn,
    Expression<bool>? autoPost,
    Expression<int>? remindDaysBefore,
    Expression<bool>? isPaused,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (accountId != null) 'account_id': accountId,
      if (toAccountId != null) 'to_account_id': toAccountId,
      if (categoryId != null) 'category_id': categoryId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (payee != null) 'payee': payee,
      if (memo != null) 'memo': memo,
      if (rule != null) 'rule': rule,
      if (startsOn != null) 'starts_on': startsOn,
      if (endsOn != null) 'ends_on': endsOn,
      if (nextDueOn != null) 'next_due_on': nextDueOn,
      if (autoPost != null) 'auto_post': autoPost,
      if (remindDaysBefore != null) 'remind_days_before': remindDaysBefore,
      if (isPaused != null) 'is_paused': isPaused,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecurringTemplateTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? name,
    Value<TransactionType>? type,
    Value<String>? accountId,
    Value<String?>? toAccountId,
    Value<String?>? categoryId,
    Value<int>? amountMinor,
    Value<String>? currencyCode,
    Value<String?>? payee,
    Value<String?>? memo,
    Value<String>? rule,
    Value<String>? startsOn,
    Value<String?>? endsOn,
    Value<String?>? nextDueOn,
    Value<bool>? autoPost,
    Value<int?>? remindDaysBefore,
    Value<bool>? isPaused,
    Value<int>? rowid,
  }) {
    return RecurringTemplateTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      name: name ?? this.name,
      type: type ?? this.type,
      accountId: accountId ?? this.accountId,
      toAccountId: toAccountId ?? this.toAccountId,
      categoryId: categoryId ?? this.categoryId,
      amountMinor: amountMinor ?? this.amountMinor,
      currencyCode: currencyCode ?? this.currencyCode,
      payee: payee ?? this.payee,
      memo: memo ?? this.memo,
      rule: rule ?? this.rule,
      startsOn: startsOn ?? this.startsOn,
      endsOn: endsOn ?? this.endsOn,
      nextDueOn: nextDueOn ?? this.nextDueOn,
      autoPost: autoPost ?? this.autoPost,
      remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
      isPaused: isPaused ?? this.isPaused,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $RecurringTemplateTableTable.$convertertype.toSql(type.value),
      );
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (toAccountId.present) {
      map['to_account_id'] = Variable<String>(toAccountId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (payee.present) {
      map['payee'] = Variable<String>(payee.value);
    }
    if (memo.present) {
      map['memo'] = Variable<String>(memo.value);
    }
    if (rule.present) {
      map['rule'] = Variable<String>(rule.value);
    }
    if (startsOn.present) {
      map['starts_on'] = Variable<String>(startsOn.value);
    }
    if (endsOn.present) {
      map['ends_on'] = Variable<String>(endsOn.value);
    }
    if (nextDueOn.present) {
      map['next_due_on'] = Variable<String>(nextDueOn.value);
    }
    if (autoPost.present) {
      map['auto_post'] = Variable<bool>(autoPost.value);
    }
    if (remindDaysBefore.present) {
      map['remind_days_before'] = Variable<int>(remindDaysBefore.value);
    }
    if (isPaused.present) {
      map['is_paused'] = Variable<bool>(isPaused.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecurringTemplateTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('accountId: $accountId, ')
          ..write('toAccountId: $toAccountId, ')
          ..write('categoryId: $categoryId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('payee: $payee, ')
          ..write('memo: $memo, ')
          ..write('rule: $rule, ')
          ..write('startsOn: $startsOn, ')
          ..write('endsOn: $endsOn, ')
          ..write('nextDueOn: $nextDueOn, ')
          ..write('autoPost: $autoPost, ')
          ..write('remindDaysBefore: $remindDaysBefore, ')
          ..write('isPaused: $isPaused, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionTableTable extends TransactionTable
    with TableInfo<$TransactionTableTable, TransactionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransactionType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TransactionType>($TransactionTableTable.$convertertype);
  static const VerificationMeta _occurredOnMeta = const VerificationMeta(
    'occurredOn',
  );
  @override
  late final GeneratedColumn<String> occurredOn = GeneratedColumn<String>(
    'occurred_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredTimeMeta = const VerificationMeta(
    'occurredTime',
  );
  @override
  late final GeneratedColumn<String> occurredTime = GeneratedColumn<String>(
    'occurred_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payeeMeta = const VerificationMeta('payee');
  @override
  late final GeneratedColumn<String> payee = GeneratedColumn<String>(
    'payee',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _memoMeta = const VerificationMeta('memo');
  @override
  late final GeneratedColumn<String> memo = GeneratedColumn<String>(
    'memo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransactionStatus, String>
  status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('posted'),
  ).withConverter<TransactionStatus>($TransactionTableTable.$converterstatus);
  static const VerificationMeta _refundOfIdMeta = const VerificationMeta(
    'refundOfId',
  );
  @override
  late final GeneratedColumn<String> refundOfId = GeneratedColumn<String>(
    'refund_of_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES transactions (id)',
    ),
  );
  static const VerificationMeta _recurringTemplateIdMeta =
      const VerificationMeta('recurringTemplateId');
  @override
  late final GeneratedColumn<String> recurringTemplateId =
      GeneratedColumn<String>(
        'recurring_template_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES recurring_templates (id)',
        ),
      );
  static const VerificationMeta _recurringOccurrenceKeyMeta =
      const VerificationMeta('recurringOccurrenceKey');
  @override
  late final GeneratedColumn<String> recurringOccurrenceKey =
      GeneratedColumn<String>(
        'recurring_occurrence_key',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    type,
    occurredOn,
    occurredTime,
    payee,
    memo,
    status,
    refundOfId,
    recurringTemplateId,
    recurringOccurrenceKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransactionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('occurred_on')) {
      context.handle(
        _occurredOnMeta,
        occurredOn.isAcceptableOrUnknown(data['occurred_on']!, _occurredOnMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredOnMeta);
    }
    if (data.containsKey('occurred_time')) {
      context.handle(
        _occurredTimeMeta,
        occurredTime.isAcceptableOrUnknown(
          data['occurred_time']!,
          _occurredTimeMeta,
        ),
      );
    }
    if (data.containsKey('payee')) {
      context.handle(
        _payeeMeta,
        payee.isAcceptableOrUnknown(data['payee']!, _payeeMeta),
      );
    }
    if (data.containsKey('memo')) {
      context.handle(
        _memoMeta,
        memo.isAcceptableOrUnknown(data['memo']!, _memoMeta),
      );
    }
    if (data.containsKey('refund_of_id')) {
      context.handle(
        _refundOfIdMeta,
        refundOfId.isAcceptableOrUnknown(
          data['refund_of_id']!,
          _refundOfIdMeta,
        ),
      );
    }
    if (data.containsKey('recurring_template_id')) {
      context.handle(
        _recurringTemplateIdMeta,
        recurringTemplateId.isAcceptableOrUnknown(
          data['recurring_template_id']!,
          _recurringTemplateIdMeta,
        ),
      );
    }
    if (data.containsKey('recurring_occurrence_key')) {
      context.handle(
        _recurringOccurrenceKeyMeta,
        recurringOccurrenceKey.isAcceptableOrUnknown(
          data['recurring_occurrence_key']!,
          _recurringOccurrenceKeyMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TransactionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransactionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      type: $TransactionTableTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      occurredOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurred_on'],
      )!,
      occurredTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurred_time'],
      ),
      payee: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payee'],
      ),
      memo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo'],
      ),
      status: $TransactionTableTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      refundOfId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}refund_of_id'],
      ),
      recurringTemplateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurring_template_id'],
      ),
      recurringOccurrenceKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recurring_occurrence_key'],
      ),
    );
  }

  @override
  $TransactionTableTable createAlias(String alias) {
    return $TransactionTableTable(attachedDatabase, alias);
  }

  static TypeConverter<TransactionType, String> $convertertype =
      const CodedEnumConverter(TransactionType.values);
  static TypeConverter<TransactionStatus, String> $converterstatus =
      const CodedEnumConverter(TransactionStatus.values);
}

class TransactionRow extends DataClass implements Insertable<TransactionRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final TransactionType type;

  /// Financial calendar date `YYYY-MM-DD` (user's local date).
  final String occurredOn;

  /// Optional local time `HH:MM`.
  final String? occurredTime;
  final String? payee;
  final String? memo;
  final TransactionStatus status;
  final String? refundOfId;

  /// The recurring template this occurrence came from (schema v4, M3.6).
  final String? recurringTemplateId;

  /// `template_id:YYYY-MM-DD` of the due date; UNIQUE, so an occurrence is
  /// recorded once. Kept when the transaction's own date is edited.
  /// Set together with [recurringTemplateId] (trigger).
  final String? recurringOccurrenceKey;
  const TransactionRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.type,
    required this.occurredOn,
    this.occurredTime,
    this.payee,
    this.memo,
    required this.status,
    this.refundOfId,
    this.recurringTemplateId,
    this.recurringOccurrenceKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    {
      map['type'] = Variable<String>(
        $TransactionTableTable.$convertertype.toSql(type),
      );
    }
    map['occurred_on'] = Variable<String>(occurredOn);
    if (!nullToAbsent || occurredTime != null) {
      map['occurred_time'] = Variable<String>(occurredTime);
    }
    if (!nullToAbsent || payee != null) {
      map['payee'] = Variable<String>(payee);
    }
    if (!nullToAbsent || memo != null) {
      map['memo'] = Variable<String>(memo);
    }
    {
      map['status'] = Variable<String>(
        $TransactionTableTable.$converterstatus.toSql(status),
      );
    }
    if (!nullToAbsent || refundOfId != null) {
      map['refund_of_id'] = Variable<String>(refundOfId);
    }
    if (!nullToAbsent || recurringTemplateId != null) {
      map['recurring_template_id'] = Variable<String>(recurringTemplateId);
    }
    if (!nullToAbsent || recurringOccurrenceKey != null) {
      map['recurring_occurrence_key'] = Variable<String>(
        recurringOccurrenceKey,
      );
    }
    return map;
  }

  TransactionTableCompanion toCompanion(bool nullToAbsent) {
    return TransactionTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      type: Value(type),
      occurredOn: Value(occurredOn),
      occurredTime: occurredTime == null && nullToAbsent
          ? const Value.absent()
          : Value(occurredTime),
      payee: payee == null && nullToAbsent
          ? const Value.absent()
          : Value(payee),
      memo: memo == null && nullToAbsent ? const Value.absent() : Value(memo),
      status: Value(status),
      refundOfId: refundOfId == null && nullToAbsent
          ? const Value.absent()
          : Value(refundOfId),
      recurringTemplateId: recurringTemplateId == null && nullToAbsent
          ? const Value.absent()
          : Value(recurringTemplateId),
      recurringOccurrenceKey: recurringOccurrenceKey == null && nullToAbsent
          ? const Value.absent()
          : Value(recurringOccurrenceKey),
    );
  }

  factory TransactionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransactionRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      type: serializer.fromJson<TransactionType>(json['type']),
      occurredOn: serializer.fromJson<String>(json['occurredOn']),
      occurredTime: serializer.fromJson<String?>(json['occurredTime']),
      payee: serializer.fromJson<String?>(json['payee']),
      memo: serializer.fromJson<String?>(json['memo']),
      status: serializer.fromJson<TransactionStatus>(json['status']),
      refundOfId: serializer.fromJson<String?>(json['refundOfId']),
      recurringTemplateId: serializer.fromJson<String?>(
        json['recurringTemplateId'],
      ),
      recurringOccurrenceKey: serializer.fromJson<String?>(
        json['recurringOccurrenceKey'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'type': serializer.toJson<TransactionType>(type),
      'occurredOn': serializer.toJson<String>(occurredOn),
      'occurredTime': serializer.toJson<String?>(occurredTime),
      'payee': serializer.toJson<String?>(payee),
      'memo': serializer.toJson<String?>(memo),
      'status': serializer.toJson<TransactionStatus>(status),
      'refundOfId': serializer.toJson<String?>(refundOfId),
      'recurringTemplateId': serializer.toJson<String?>(recurringTemplateId),
      'recurringOccurrenceKey': serializer.toJson<String?>(
        recurringOccurrenceKey,
      ),
    };
  }

  TransactionRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    TransactionType? type,
    String? occurredOn,
    Value<String?> occurredTime = const Value.absent(),
    Value<String?> payee = const Value.absent(),
    Value<String?> memo = const Value.absent(),
    TransactionStatus? status,
    Value<String?> refundOfId = const Value.absent(),
    Value<String?> recurringTemplateId = const Value.absent(),
    Value<String?> recurringOccurrenceKey = const Value.absent(),
  }) => TransactionRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    type: type ?? this.type,
    occurredOn: occurredOn ?? this.occurredOn,
    occurredTime: occurredTime.present ? occurredTime.value : this.occurredTime,
    payee: payee.present ? payee.value : this.payee,
    memo: memo.present ? memo.value : this.memo,
    status: status ?? this.status,
    refundOfId: refundOfId.present ? refundOfId.value : this.refundOfId,
    recurringTemplateId: recurringTemplateId.present
        ? recurringTemplateId.value
        : this.recurringTemplateId,
    recurringOccurrenceKey: recurringOccurrenceKey.present
        ? recurringOccurrenceKey.value
        : this.recurringOccurrenceKey,
  );
  TransactionRow copyWithCompanion(TransactionTableCompanion data) {
    return TransactionRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      type: data.type.present ? data.type.value : this.type,
      occurredOn: data.occurredOn.present
          ? data.occurredOn.value
          : this.occurredOn,
      occurredTime: data.occurredTime.present
          ? data.occurredTime.value
          : this.occurredTime,
      payee: data.payee.present ? data.payee.value : this.payee,
      memo: data.memo.present ? data.memo.value : this.memo,
      status: data.status.present ? data.status.value : this.status,
      refundOfId: data.refundOfId.present
          ? data.refundOfId.value
          : this.refundOfId,
      recurringTemplateId: data.recurringTemplateId.present
          ? data.recurringTemplateId.value
          : this.recurringTemplateId,
      recurringOccurrenceKey: data.recurringOccurrenceKey.present
          ? data.recurringOccurrenceKey.value
          : this.recurringOccurrenceKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransactionRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('type: $type, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('occurredTime: $occurredTime, ')
          ..write('payee: $payee, ')
          ..write('memo: $memo, ')
          ..write('status: $status, ')
          ..write('refundOfId: $refundOfId, ')
          ..write('recurringTemplateId: $recurringTemplateId, ')
          ..write('recurringOccurrenceKey: $recurringOccurrenceKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    type,
    occurredOn,
    occurredTime,
    payee,
    memo,
    status,
    refundOfId,
    recurringTemplateId,
    recurringOccurrenceKey,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.type == this.type &&
          other.occurredOn == this.occurredOn &&
          other.occurredTime == this.occurredTime &&
          other.payee == this.payee &&
          other.memo == this.memo &&
          other.status == this.status &&
          other.refundOfId == this.refundOfId &&
          other.recurringTemplateId == this.recurringTemplateId &&
          other.recurringOccurrenceKey == this.recurringOccurrenceKey);
}

class TransactionTableCompanion extends UpdateCompanion<TransactionRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<TransactionType> type;
  final Value<String> occurredOn;
  final Value<String?> occurredTime;
  final Value<String?> payee;
  final Value<String?> memo;
  final Value<TransactionStatus> status;
  final Value<String?> refundOfId;
  final Value<String?> recurringTemplateId;
  final Value<String?> recurringOccurrenceKey;
  final Value<int> rowid;
  const TransactionTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.type = const Value.absent(),
    this.occurredOn = const Value.absent(),
    this.occurredTime = const Value.absent(),
    this.payee = const Value.absent(),
    this.memo = const Value.absent(),
    this.status = const Value.absent(),
    this.refundOfId = const Value.absent(),
    this.recurringTemplateId = const Value.absent(),
    this.recurringOccurrenceKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required TransactionType type,
    required String occurredOn,
    this.occurredTime = const Value.absent(),
    this.payee = const Value.absent(),
    this.memo = const Value.absent(),
    this.status = const Value.absent(),
    this.refundOfId = const Value.absent(),
    this.recurringTemplateId = const Value.absent(),
    this.recurringOccurrenceKey = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       type = Value(type),
       occurredOn = Value(occurredOn);
  static Insertable<TransactionRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? type,
    Expression<String>? occurredOn,
    Expression<String>? occurredTime,
    Expression<String>? payee,
    Expression<String>? memo,
    Expression<String>? status,
    Expression<String>? refundOfId,
    Expression<String>? recurringTemplateId,
    Expression<String>? recurringOccurrenceKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (type != null) 'type': type,
      if (occurredOn != null) 'occurred_on': occurredOn,
      if (occurredTime != null) 'occurred_time': occurredTime,
      if (payee != null) 'payee': payee,
      if (memo != null) 'memo': memo,
      if (status != null) 'status': status,
      if (refundOfId != null) 'refund_of_id': refundOfId,
      if (recurringTemplateId != null)
        'recurring_template_id': recurringTemplateId,
      if (recurringOccurrenceKey != null)
        'recurring_occurrence_key': recurringOccurrenceKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<TransactionType>? type,
    Value<String>? occurredOn,
    Value<String?>? occurredTime,
    Value<String?>? payee,
    Value<String?>? memo,
    Value<TransactionStatus>? status,
    Value<String?>? refundOfId,
    Value<String?>? recurringTemplateId,
    Value<String?>? recurringOccurrenceKey,
    Value<int>? rowid,
  }) {
    return TransactionTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      type: type ?? this.type,
      occurredOn: occurredOn ?? this.occurredOn,
      occurredTime: occurredTime ?? this.occurredTime,
      payee: payee ?? this.payee,
      memo: memo ?? this.memo,
      status: status ?? this.status,
      refundOfId: refundOfId ?? this.refundOfId,
      recurringTemplateId: recurringTemplateId ?? this.recurringTemplateId,
      recurringOccurrenceKey:
          recurringOccurrenceKey ?? this.recurringOccurrenceKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $TransactionTableTable.$convertertype.toSql(type.value),
      );
    }
    if (occurredOn.present) {
      map['occurred_on'] = Variable<String>(occurredOn.value);
    }
    if (occurredTime.present) {
      map['occurred_time'] = Variable<String>(occurredTime.value);
    }
    if (payee.present) {
      map['payee'] = Variable<String>(payee.value);
    }
    if (memo.present) {
      map['memo'] = Variable<String>(memo.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $TransactionTableTable.$converterstatus.toSql(status.value),
      );
    }
    if (refundOfId.present) {
      map['refund_of_id'] = Variable<String>(refundOfId.value);
    }
    if (recurringTemplateId.present) {
      map['recurring_template_id'] = Variable<String>(
        recurringTemplateId.value,
      );
    }
    if (recurringOccurrenceKey.present) {
      map['recurring_occurrence_key'] = Variable<String>(
        recurringOccurrenceKey.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('type: $type, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('occurredTime: $occurredTime, ')
          ..write('payee: $payee, ')
          ..write('memo: $memo, ')
          ..write('status: $status, ')
          ..write('refundOfId: $refundOfId, ')
          ..write('recurringTemplateId: $recurringTemplateId, ')
          ..write('recurringOccurrenceKey: $recurringOccurrenceKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReconciliationTableTable extends ReconciliationTable
    with TableInfo<$ReconciliationTableTable, ReconciliationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReconciliationTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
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
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _statementOnMeta = const VerificationMeta(
    'statementOn',
  );
  @override
  late final GeneratedColumn<String> statementOn = GeneratedColumn<String>(
    'statement_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statementBalanceMinorMeta =
      const VerificationMeta('statementBalanceMinor');
  @override
  late final GeneratedColumn<int> statementBalanceMinor = GeneratedColumn<int>(
    'statement_balance_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReconciliationStatus, String>
  status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ReconciliationStatus>(
        $ReconciliationTableTable.$converterstatus,
      );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<int> completedAt = GeneratedColumn<int>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    accountId,
    statementOn,
    statementBalanceMinor,
    status,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reconciliations';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReconciliationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('statement_on')) {
      context.handle(
        _statementOnMeta,
        statementOn.isAcceptableOrUnknown(
          data['statement_on']!,
          _statementOnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_statementOnMeta);
    }
    if (data.containsKey('statement_balance_minor')) {
      context.handle(
        _statementBalanceMinorMeta,
        statementBalanceMinor.isAcceptableOrUnknown(
          data['statement_balance_minor']!,
          _statementBalanceMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_statementBalanceMinorMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReconciliationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReconciliationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      statementOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}statement_on'],
      )!,
      statementBalanceMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}statement_balance_minor'],
      )!,
      status: $ReconciliationTableTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $ReconciliationTableTable createAlias(String alias) {
    return $ReconciliationTableTable(attachedDatabase, alias);
  }

  static TypeConverter<ReconciliationStatus, String> $converterstatus =
      const CodedEnumConverter(ReconciliationStatus.values);
}

class ReconciliationRow extends DataClass
    implements Insertable<ReconciliationRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String accountId;

  /// `YYYY-MM-DD` the statement closes on (entries dated on it count).
  final String statementOn;

  /// What the statement says, in the account's currency and display terms
  /// (amount owed for a liability); may be negative.
  final int statementBalanceMinor;
  final ReconciliationStatus status;

  /// UTC epoch ms; set exactly when completed.
  final int? completedAt;
  const ReconciliationRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.accountId,
    required this.statementOn,
    required this.statementBalanceMinor,
    required this.status,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['account_id'] = Variable<String>(accountId);
    map['statement_on'] = Variable<String>(statementOn);
    map['statement_balance_minor'] = Variable<int>(statementBalanceMinor);
    {
      map['status'] = Variable<String>(
        $ReconciliationTableTable.$converterstatus.toSql(status),
      );
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<int>(completedAt);
    }
    return map;
  }

  ReconciliationTableCompanion toCompanion(bool nullToAbsent) {
    return ReconciliationTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      accountId: Value(accountId),
      statementOn: Value(statementOn),
      statementBalanceMinor: Value(statementBalanceMinor),
      status: Value(status),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory ReconciliationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReconciliationRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      accountId: serializer.fromJson<String>(json['accountId']),
      statementOn: serializer.fromJson<String>(json['statementOn']),
      statementBalanceMinor: serializer.fromJson<int>(
        json['statementBalanceMinor'],
      ),
      status: serializer.fromJson<ReconciliationStatus>(json['status']),
      completedAt: serializer.fromJson<int?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'accountId': serializer.toJson<String>(accountId),
      'statementOn': serializer.toJson<String>(statementOn),
      'statementBalanceMinor': serializer.toJson<int>(statementBalanceMinor),
      'status': serializer.toJson<ReconciliationStatus>(status),
      'completedAt': serializer.toJson<int?>(completedAt),
    };
  }

  ReconciliationRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? accountId,
    String? statementOn,
    int? statementBalanceMinor,
    ReconciliationStatus? status,
    Value<int?> completedAt = const Value.absent(),
  }) => ReconciliationRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    accountId: accountId ?? this.accountId,
    statementOn: statementOn ?? this.statementOn,
    statementBalanceMinor: statementBalanceMinor ?? this.statementBalanceMinor,
    status: status ?? this.status,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  ReconciliationRow copyWithCompanion(ReconciliationTableCompanion data) {
    return ReconciliationRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      statementOn: data.statementOn.present
          ? data.statementOn.value
          : this.statementOn,
      statementBalanceMinor: data.statementBalanceMinor.present
          ? data.statementBalanceMinor.value
          : this.statementBalanceMinor,
      status: data.status.present ? data.status.value : this.status,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReconciliationRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('accountId: $accountId, ')
          ..write('statementOn: $statementOn, ')
          ..write('statementBalanceMinor: $statementBalanceMinor, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    accountId,
    statementOn,
    statementBalanceMinor,
    status,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReconciliationRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.accountId == this.accountId &&
          other.statementOn == this.statementOn &&
          other.statementBalanceMinor == this.statementBalanceMinor &&
          other.status == this.status &&
          other.completedAt == this.completedAt);
}

class ReconciliationTableCompanion extends UpdateCompanion<ReconciliationRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> accountId;
  final Value<String> statementOn;
  final Value<int> statementBalanceMinor;
  final Value<ReconciliationStatus> status;
  final Value<int?> completedAt;
  final Value<int> rowid;
  const ReconciliationTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.accountId = const Value.absent(),
    this.statementOn = const Value.absent(),
    this.statementBalanceMinor = const Value.absent(),
    this.status = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReconciliationTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String accountId,
    required String statementOn,
    required int statementBalanceMinor,
    required ReconciliationStatus status,
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       accountId = Value(accountId),
       statementOn = Value(statementOn),
       statementBalanceMinor = Value(statementBalanceMinor),
       status = Value(status);
  static Insertable<ReconciliationRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? accountId,
    Expression<String>? statementOn,
    Expression<int>? statementBalanceMinor,
    Expression<String>? status,
    Expression<int>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (accountId != null) 'account_id': accountId,
      if (statementOn != null) 'statement_on': statementOn,
      if (statementBalanceMinor != null)
        'statement_balance_minor': statementBalanceMinor,
      if (status != null) 'status': status,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReconciliationTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? accountId,
    Value<String>? statementOn,
    Value<int>? statementBalanceMinor,
    Value<ReconciliationStatus>? status,
    Value<int?>? completedAt,
    Value<int>? rowid,
  }) {
    return ReconciliationTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      accountId: accountId ?? this.accountId,
      statementOn: statementOn ?? this.statementOn,
      statementBalanceMinor:
          statementBalanceMinor ?? this.statementBalanceMinor,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (statementOn.present) {
      map['statement_on'] = Variable<String>(statementOn.value);
    }
    if (statementBalanceMinor.present) {
      map['statement_balance_minor'] = Variable<int>(
        statementBalanceMinor.value,
      );
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $ReconciliationTableTable.$converterstatus.toSql(status.value),
      );
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<int>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReconciliationTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('accountId: $accountId, ')
          ..write('statementOn: $statementOn, ')
          ..write('statementBalanceMinor: $statementBalanceMinor, ')
          ..write('status: $status, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LedgerEntryTableTable extends LedgerEntryTable
    with TableInfo<$LedgerEntryTableTable, LedgerEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LedgerEntryTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transactionIdMeta = const VerificationMeta(
    'transactionId',
  );
  @override
  late final GeneratedColumn<String> transactionId = GeneratedColumn<String>(
    'transaction_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES transactions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _lineNoMeta = const VerificationMeta('lineNo');
  @override
  late final GeneratedColumn<int> lineNo = GeneratedColumn<int>(
    'line_no',
    aliasedName,
    false,
    check: () => ComparableExpr(lineNo).isBiggerOrEqualValue(0),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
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
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _memoMeta = const VerificationMeta('memo');
  @override
  late final GeneratedColumn<String> memo = GeneratedColumn<String>(
    'memo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ClearStatus, String> clearStatus =
      GeneratedColumn<String>(
        'clear_status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('uncleared'),
      ).withConverter<ClearStatus>(
        $LedgerEntryTableTable.$converterclearStatus,
      );
  static const VerificationMeta _occurredOnMeta = const VerificationMeta(
    'occurredOn',
  );
  @override
  late final GeneratedColumn<String> occurredOn = GeneratedColumn<String>(
    'occurred_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isLiveMeta = const VerificationMeta('isLive');
  @override
  late final GeneratedColumn<bool> isLive = GeneratedColumn<bool>(
    'is_live',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_live" IN (0, 1))',
    ),
  );
  static const VerificationMeta _reconciliationIdMeta = const VerificationMeta(
    'reconciliationId',
  );
  @override
  late final GeneratedColumn<String> reconciliationId = GeneratedColumn<String>(
    'reconciliation_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'NULL REFERENCES reconciliations(id) CHECK ((reconciliation_id IS NULL) = (clear_status <> \'reconciled\'))',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    transactionId,
    lineNo,
    accountId,
    categoryId,
    amountMinor,
    currencyCode,
    memo,
    clearStatus,
    occurredOn,
    isLive,
    reconciliationId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ledger_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<LedgerEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('transaction_id')) {
      context.handle(
        _transactionIdMeta,
        transactionId.isAcceptableOrUnknown(
          data['transaction_id']!,
          _transactionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_transactionIdMeta);
    }
    if (data.containsKey('line_no')) {
      context.handle(
        _lineNoMeta,
        lineNo.isAcceptableOrUnknown(data['line_no']!, _lineNoMeta),
      );
    } else if (isInserting) {
      context.missing(_lineNoMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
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
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currencyCodeMeta);
    }
    if (data.containsKey('memo')) {
      context.handle(
        _memoMeta,
        memo.isAcceptableOrUnknown(data['memo']!, _memoMeta),
      );
    }
    if (data.containsKey('occurred_on')) {
      context.handle(
        _occurredOnMeta,
        occurredOn.isAcceptableOrUnknown(data['occurred_on']!, _occurredOnMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredOnMeta);
    }
    if (data.containsKey('is_live')) {
      context.handle(
        _isLiveMeta,
        isLive.isAcceptableOrUnknown(data['is_live']!, _isLiveMeta),
      );
    } else if (isInserting) {
      context.missing(_isLiveMeta);
    }
    if (data.containsKey('reconciliation_id')) {
      context.handle(
        _reconciliationIdMeta,
        reconciliationId.isAcceptableOrUnknown(
          data['reconciliation_id']!,
          _reconciliationIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LedgerEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LedgerEntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      transactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transaction_id'],
      )!,
      lineNo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}line_no'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      )!,
      memo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memo'],
      ),
      clearStatus: $LedgerEntryTableTable.$converterclearStatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}clear_status'],
        )!,
      ),
      occurredOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurred_on'],
      )!,
      isLive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_live'],
      )!,
      reconciliationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reconciliation_id'],
      ),
    );
  }

  @override
  $LedgerEntryTableTable createAlias(String alias) {
    return $LedgerEntryTableTable(attachedDatabase, alias);
  }

  static TypeConverter<ClearStatus, String> $converterclearStatus =
      const CodedEnumConverter(ClearStatus.values);
}

class LedgerEntryRow extends DataClass implements Insertable<LedgerEntryRow> {
  final String id;
  final String transactionId;
  final int lineNo;
  final String? accountId;
  final String? categoryId;

  /// Signed, debit-positive minor units (FINANCIAL_ENGINE §2).
  final int amountMinor;
  final String currencyCode;
  final String? memo;
  final ClearStatus clearStatus;

  /// Copy of `transactions.occurred_on` (trigger-enforced).
  final String occurredOn;

  /// Copy of `transactions.deleted_at IS NULL` (trigger-enforced).
  final bool isLive;

  /// The completed reconciliation that matched this posting; set exactly
  /// when it is `reconciled` (schema v7, M4.3, ADR-039). Last, with a
  /// column CHECK, because the migration adds it with ALTER TABLE; triggers
  /// keep it on a completed reconciliation of the same account.
  final String? reconciliationId;
  const LedgerEntryRow({
    required this.id,
    required this.transactionId,
    required this.lineNo,
    this.accountId,
    this.categoryId,
    required this.amountMinor,
    required this.currencyCode,
    this.memo,
    required this.clearStatus,
    required this.occurredOn,
    required this.isLive,
    this.reconciliationId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['transaction_id'] = Variable<String>(transactionId);
    map['line_no'] = Variable<int>(lineNo);
    if (!nullToAbsent || accountId != null) {
      map['account_id'] = Variable<String>(accountId);
    }
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    map['amount_minor'] = Variable<int>(amountMinor);
    map['currency_code'] = Variable<String>(currencyCode);
    if (!nullToAbsent || memo != null) {
      map['memo'] = Variable<String>(memo);
    }
    {
      map['clear_status'] = Variable<String>(
        $LedgerEntryTableTable.$converterclearStatus.toSql(clearStatus),
      );
    }
    map['occurred_on'] = Variable<String>(occurredOn);
    map['is_live'] = Variable<bool>(isLive);
    if (!nullToAbsent || reconciliationId != null) {
      map['reconciliation_id'] = Variable<String>(reconciliationId);
    }
    return map;
  }

  LedgerEntryTableCompanion toCompanion(bool nullToAbsent) {
    return LedgerEntryTableCompanion(
      id: Value(id),
      transactionId: Value(transactionId),
      lineNo: Value(lineNo),
      accountId: accountId == null && nullToAbsent
          ? const Value.absent()
          : Value(accountId),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      amountMinor: Value(amountMinor),
      currencyCode: Value(currencyCode),
      memo: memo == null && nullToAbsent ? const Value.absent() : Value(memo),
      clearStatus: Value(clearStatus),
      occurredOn: Value(occurredOn),
      isLive: Value(isLive),
      reconciliationId: reconciliationId == null && nullToAbsent
          ? const Value.absent()
          : Value(reconciliationId),
    );
  }

  factory LedgerEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LedgerEntryRow(
      id: serializer.fromJson<String>(json['id']),
      transactionId: serializer.fromJson<String>(json['transactionId']),
      lineNo: serializer.fromJson<int>(json['lineNo']),
      accountId: serializer.fromJson<String?>(json['accountId']),
      categoryId: serializer.fromJson<String?>(json['categoryId']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      currencyCode: serializer.fromJson<String>(json['currencyCode']),
      memo: serializer.fromJson<String?>(json['memo']),
      clearStatus: serializer.fromJson<ClearStatus>(json['clearStatus']),
      occurredOn: serializer.fromJson<String>(json['occurredOn']),
      isLive: serializer.fromJson<bool>(json['isLive']),
      reconciliationId: serializer.fromJson<String?>(json['reconciliationId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'transactionId': serializer.toJson<String>(transactionId),
      'lineNo': serializer.toJson<int>(lineNo),
      'accountId': serializer.toJson<String?>(accountId),
      'categoryId': serializer.toJson<String?>(categoryId),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'currencyCode': serializer.toJson<String>(currencyCode),
      'memo': serializer.toJson<String?>(memo),
      'clearStatus': serializer.toJson<ClearStatus>(clearStatus),
      'occurredOn': serializer.toJson<String>(occurredOn),
      'isLive': serializer.toJson<bool>(isLive),
      'reconciliationId': serializer.toJson<String?>(reconciliationId),
    };
  }

  LedgerEntryRow copyWith({
    String? id,
    String? transactionId,
    int? lineNo,
    Value<String?> accountId = const Value.absent(),
    Value<String?> categoryId = const Value.absent(),
    int? amountMinor,
    String? currencyCode,
    Value<String?> memo = const Value.absent(),
    ClearStatus? clearStatus,
    String? occurredOn,
    bool? isLive,
    Value<String?> reconciliationId = const Value.absent(),
  }) => LedgerEntryRow(
    id: id ?? this.id,
    transactionId: transactionId ?? this.transactionId,
    lineNo: lineNo ?? this.lineNo,
    accountId: accountId.present ? accountId.value : this.accountId,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    amountMinor: amountMinor ?? this.amountMinor,
    currencyCode: currencyCode ?? this.currencyCode,
    memo: memo.present ? memo.value : this.memo,
    clearStatus: clearStatus ?? this.clearStatus,
    occurredOn: occurredOn ?? this.occurredOn,
    isLive: isLive ?? this.isLive,
    reconciliationId: reconciliationId.present
        ? reconciliationId.value
        : this.reconciliationId,
  );
  LedgerEntryRow copyWithCompanion(LedgerEntryTableCompanion data) {
    return LedgerEntryRow(
      id: data.id.present ? data.id.value : this.id,
      transactionId: data.transactionId.present
          ? data.transactionId.value
          : this.transactionId,
      lineNo: data.lineNo.present ? data.lineNo.value : this.lineNo,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      memo: data.memo.present ? data.memo.value : this.memo,
      clearStatus: data.clearStatus.present
          ? data.clearStatus.value
          : this.clearStatus,
      occurredOn: data.occurredOn.present
          ? data.occurredOn.value
          : this.occurredOn,
      isLive: data.isLive.present ? data.isLive.value : this.isLive,
      reconciliationId: data.reconciliationId.present
          ? data.reconciliationId.value
          : this.reconciliationId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LedgerEntryRow(')
          ..write('id: $id, ')
          ..write('transactionId: $transactionId, ')
          ..write('lineNo: $lineNo, ')
          ..write('accountId: $accountId, ')
          ..write('categoryId: $categoryId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('memo: $memo, ')
          ..write('clearStatus: $clearStatus, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('isLive: $isLive, ')
          ..write('reconciliationId: $reconciliationId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    transactionId,
    lineNo,
    accountId,
    categoryId,
    amountMinor,
    currencyCode,
    memo,
    clearStatus,
    occurredOn,
    isLive,
    reconciliationId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LedgerEntryRow &&
          other.id == this.id &&
          other.transactionId == this.transactionId &&
          other.lineNo == this.lineNo &&
          other.accountId == this.accountId &&
          other.categoryId == this.categoryId &&
          other.amountMinor == this.amountMinor &&
          other.currencyCode == this.currencyCode &&
          other.memo == this.memo &&
          other.clearStatus == this.clearStatus &&
          other.occurredOn == this.occurredOn &&
          other.isLive == this.isLive &&
          other.reconciliationId == this.reconciliationId);
}

class LedgerEntryTableCompanion extends UpdateCompanion<LedgerEntryRow> {
  final Value<String> id;
  final Value<String> transactionId;
  final Value<int> lineNo;
  final Value<String?> accountId;
  final Value<String?> categoryId;
  final Value<int> amountMinor;
  final Value<String> currencyCode;
  final Value<String?> memo;
  final Value<ClearStatus> clearStatus;
  final Value<String> occurredOn;
  final Value<bool> isLive;
  final Value<String?> reconciliationId;
  final Value<int> rowid;
  const LedgerEntryTableCompanion({
    this.id = const Value.absent(),
    this.transactionId = const Value.absent(),
    this.lineNo = const Value.absent(),
    this.accountId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.memo = const Value.absent(),
    this.clearStatus = const Value.absent(),
    this.occurredOn = const Value.absent(),
    this.isLive = const Value.absent(),
    this.reconciliationId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LedgerEntryTableCompanion.insert({
    required String id,
    required String transactionId,
    required int lineNo,
    this.accountId = const Value.absent(),
    this.categoryId = const Value.absent(),
    required int amountMinor,
    required String currencyCode,
    this.memo = const Value.absent(),
    this.clearStatus = const Value.absent(),
    required String occurredOn,
    required bool isLive,
    this.reconciliationId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       transactionId = Value(transactionId),
       lineNo = Value(lineNo),
       amountMinor = Value(amountMinor),
       currencyCode = Value(currencyCode),
       occurredOn = Value(occurredOn),
       isLive = Value(isLive);
  static Insertable<LedgerEntryRow> custom({
    Expression<String>? id,
    Expression<String>? transactionId,
    Expression<int>? lineNo,
    Expression<String>? accountId,
    Expression<String>? categoryId,
    Expression<int>? amountMinor,
    Expression<String>? currencyCode,
    Expression<String>? memo,
    Expression<String>? clearStatus,
    Expression<String>? occurredOn,
    Expression<bool>? isLive,
    Expression<String>? reconciliationId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (transactionId != null) 'transaction_id': transactionId,
      if (lineNo != null) 'line_no': lineNo,
      if (accountId != null) 'account_id': accountId,
      if (categoryId != null) 'category_id': categoryId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (memo != null) 'memo': memo,
      if (clearStatus != null) 'clear_status': clearStatus,
      if (occurredOn != null) 'occurred_on': occurredOn,
      if (isLive != null) 'is_live': isLive,
      if (reconciliationId != null) 'reconciliation_id': reconciliationId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LedgerEntryTableCompanion copyWith({
    Value<String>? id,
    Value<String>? transactionId,
    Value<int>? lineNo,
    Value<String?>? accountId,
    Value<String?>? categoryId,
    Value<int>? amountMinor,
    Value<String>? currencyCode,
    Value<String?>? memo,
    Value<ClearStatus>? clearStatus,
    Value<String>? occurredOn,
    Value<bool>? isLive,
    Value<String?>? reconciliationId,
    Value<int>? rowid,
  }) {
    return LedgerEntryTableCompanion(
      id: id ?? this.id,
      transactionId: transactionId ?? this.transactionId,
      lineNo: lineNo ?? this.lineNo,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
      amountMinor: amountMinor ?? this.amountMinor,
      currencyCode: currencyCode ?? this.currencyCode,
      memo: memo ?? this.memo,
      clearStatus: clearStatus ?? this.clearStatus,
      occurredOn: occurredOn ?? this.occurredOn,
      isLive: isLive ?? this.isLive,
      reconciliationId: reconciliationId ?? this.reconciliationId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (transactionId.present) {
      map['transaction_id'] = Variable<String>(transactionId.value);
    }
    if (lineNo.present) {
      map['line_no'] = Variable<int>(lineNo.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (memo.present) {
      map['memo'] = Variable<String>(memo.value);
    }
    if (clearStatus.present) {
      map['clear_status'] = Variable<String>(
        $LedgerEntryTableTable.$converterclearStatus.toSql(clearStatus.value),
      );
    }
    if (occurredOn.present) {
      map['occurred_on'] = Variable<String>(occurredOn.value);
    }
    if (isLive.present) {
      map['is_live'] = Variable<bool>(isLive.value);
    }
    if (reconciliationId.present) {
      map['reconciliation_id'] = Variable<String>(reconciliationId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LedgerEntryTableCompanion(')
          ..write('id: $id, ')
          ..write('transactionId: $transactionId, ')
          ..write('lineNo: $lineNo, ')
          ..write('accountId: $accountId, ')
          ..write('categoryId: $categoryId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('memo: $memo, ')
          ..write('clearStatus: $clearStatus, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('isLive: $isLive, ')
          ..write('reconciliationId: $reconciliationId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetTableTable extends BudgetTable
    with TableInfo<$BudgetTableTable, BudgetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    check: () => ComparableExpr(
      StringExpressionOperators(name).trim().length,
    ).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<BudgetPeriodType, String>
  periodType = GeneratedColumn<String>(
    'period_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<BudgetPeriodType>($BudgetTableTable.$converterperiodType);
  static const VerificationMeta _startsOnMeta = const VerificationMeta(
    'startsOn',
  );
  @override
  late final GeneratedColumn<String> startsOn = GeneratedColumn<String>(
    'starts_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _rolloverMeta = const VerificationMeta(
    'rollover',
  );
  @override
  late final GeneratedColumn<bool> rollover = GeneratedColumn<bool>(
    'rollover',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("rollover" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    periodType,
    startsOn,
    currencyCode,
    rollover,
    isArchived,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budgets';
  @override
  VerificationContext validateIntegrity(
    Insertable<BudgetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('starts_on')) {
      context.handle(
        _startsOnMeta,
        startsOn.isAcceptableOrUnknown(data['starts_on']!, _startsOnMeta),
      );
    } else if (isInserting) {
      context.missing(_startsOnMeta);
    }
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currencyCodeMeta);
    }
    if (data.containsKey('rollover')) {
      context.handle(
        _rolloverMeta,
        rollover.isAcceptableOrUnknown(data['rollover']!, _rolloverMeta),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BudgetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BudgetRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      periodType: $BudgetTableTable.$converterperiodType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}period_type'],
        )!,
      ),
      startsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}starts_on'],
      )!,
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      )!,
      rollover: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}rollover'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
    );
  }

  @override
  $BudgetTableTable createAlias(String alias) {
    return $BudgetTableTable(attachedDatabase, alias);
  }

  static TypeConverter<BudgetPeriodType, String> $converterperiodType =
      const CodedEnumConverter(BudgetPeriodType.values);
}

class BudgetRow extends DataClass implements Insertable<BudgetRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String name;
  final BudgetPeriodType periodType;

  /// First day the budget applies (`YYYY-MM-DD`); earlier periods show no
  /// budget.
  final String startsOn;

  /// Limits are in this currency; fixed once the budget has lines (trigger).
  final String currencyCode;
  final bool rollover;
  final bool isArchived;
  const BudgetRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.name,
    required this.periodType,
    required this.startsOn,
    required this.currencyCode,
    required this.rollover,
    required this.isArchived,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['name'] = Variable<String>(name);
    {
      map['period_type'] = Variable<String>(
        $BudgetTableTable.$converterperiodType.toSql(periodType),
      );
    }
    map['starts_on'] = Variable<String>(startsOn);
    map['currency_code'] = Variable<String>(currencyCode);
    map['rollover'] = Variable<bool>(rollover);
    map['is_archived'] = Variable<bool>(isArchived);
    return map;
  }

  BudgetTableCompanion toCompanion(bool nullToAbsent) {
    return BudgetTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      name: Value(name),
      periodType: Value(periodType),
      startsOn: Value(startsOn),
      currencyCode: Value(currencyCode),
      rollover: Value(rollover),
      isArchived: Value(isArchived),
    );
  }

  factory BudgetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BudgetRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      name: serializer.fromJson<String>(json['name']),
      periodType: serializer.fromJson<BudgetPeriodType>(json['periodType']),
      startsOn: serializer.fromJson<String>(json['startsOn']),
      currencyCode: serializer.fromJson<String>(json['currencyCode']),
      rollover: serializer.fromJson<bool>(json['rollover']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'name': serializer.toJson<String>(name),
      'periodType': serializer.toJson<BudgetPeriodType>(periodType),
      'startsOn': serializer.toJson<String>(startsOn),
      'currencyCode': serializer.toJson<String>(currencyCode),
      'rollover': serializer.toJson<bool>(rollover),
      'isArchived': serializer.toJson<bool>(isArchived),
    };
  }

  BudgetRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? name,
    BudgetPeriodType? periodType,
    String? startsOn,
    String? currencyCode,
    bool? rollover,
    bool? isArchived,
  }) => BudgetRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    name: name ?? this.name,
    periodType: periodType ?? this.periodType,
    startsOn: startsOn ?? this.startsOn,
    currencyCode: currencyCode ?? this.currencyCode,
    rollover: rollover ?? this.rollover,
    isArchived: isArchived ?? this.isArchived,
  );
  BudgetRow copyWithCompanion(BudgetTableCompanion data) {
    return BudgetRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      name: data.name.present ? data.name.value : this.name,
      periodType: data.periodType.present
          ? data.periodType.value
          : this.periodType,
      startsOn: data.startsOn.present ? data.startsOn.value : this.startsOn,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      rollover: data.rollover.present ? data.rollover.value : this.rollover,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BudgetRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('periodType: $periodType, ')
          ..write('startsOn: $startsOn, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('rollover: $rollover, ')
          ..write('isArchived: $isArchived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    periodType,
    startsOn,
    currencyCode,
    rollover,
    isArchived,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BudgetRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.name == this.name &&
          other.periodType == this.periodType &&
          other.startsOn == this.startsOn &&
          other.currencyCode == this.currencyCode &&
          other.rollover == this.rollover &&
          other.isArchived == this.isArchived);
}

class BudgetTableCompanion extends UpdateCompanion<BudgetRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> name;
  final Value<BudgetPeriodType> periodType;
  final Value<String> startsOn;
  final Value<String> currencyCode;
  final Value<bool> rollover;
  final Value<bool> isArchived;
  final Value<int> rowid;
  const BudgetTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.name = const Value.absent(),
    this.periodType = const Value.absent(),
    this.startsOn = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.rollover = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BudgetTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String name,
    required BudgetPeriodType periodType,
    required String startsOn,
    required String currencyCode,
    this.rollover = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       name = Value(name),
       periodType = Value(periodType),
       startsOn = Value(startsOn),
       currencyCode = Value(currencyCode);
  static Insertable<BudgetRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? name,
    Expression<String>? periodType,
    Expression<String>? startsOn,
    Expression<String>? currencyCode,
    Expression<bool>? rollover,
    Expression<bool>? isArchived,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (name != null) 'name': name,
      if (periodType != null) 'period_type': periodType,
      if (startsOn != null) 'starts_on': startsOn,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (rollover != null) 'rollover': rollover,
      if (isArchived != null) 'is_archived': isArchived,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BudgetTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? name,
    Value<BudgetPeriodType>? periodType,
    Value<String>? startsOn,
    Value<String>? currencyCode,
    Value<bool>? rollover,
    Value<bool>? isArchived,
    Value<int>? rowid,
  }) {
    return BudgetTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      name: name ?? this.name,
      periodType: periodType ?? this.periodType,
      startsOn: startsOn ?? this.startsOn,
      currencyCode: currencyCode ?? this.currencyCode,
      rollover: rollover ?? this.rollover,
      isArchived: isArchived ?? this.isArchived,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (periodType.present) {
      map['period_type'] = Variable<String>(
        $BudgetTableTable.$converterperiodType.toSql(periodType.value),
      );
    }
    if (startsOn.present) {
      map['starts_on'] = Variable<String>(startsOn.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (rollover.present) {
      map['rollover'] = Variable<bool>(rollover.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('periodType: $periodType, ')
          ..write('startsOn: $startsOn, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('rollover: $rollover, ')
          ..write('isArchived: $isArchived, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetLineTableTable extends BudgetLineTable
    with TableInfo<$BudgetLineTableTable, BudgetLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetLineTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _budgetIdMeta = const VerificationMeta(
    'budgetId',
  );
  @override
  late final GeneratedColumn<String> budgetId = GeneratedColumn<String>(
    'budget_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES budgets (id)',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
    ),
  );
  static const VerificationMeta _limitMinorMeta = const VerificationMeta(
    'limitMinor',
  );
  @override
  late final GeneratedColumn<int> limitMinor = GeneratedColumn<int>(
    'limit_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    budgetId,
    categoryId,
    limitMinor,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budget_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<BudgetLineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('budget_id')) {
      context.handle(
        _budgetIdMeta,
        budgetId.isAcceptableOrUnknown(data['budget_id']!, _budgetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_budgetIdMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('limit_minor')) {
      context.handle(
        _limitMinorMeta,
        limitMinor.isAcceptableOrUnknown(data['limit_minor']!, _limitMinorMeta),
      );
    } else if (isInserting) {
      context.missing(_limitMinorMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BudgetLineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BudgetLineRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      budgetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}budget_id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      limitMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}limit_minor'],
      )!,
    );
  }

  @override
  $BudgetLineTableTable createAlias(String alias) {
    return $BudgetLineTableTable(attachedDatabase, alias);
  }
}

class BudgetLineRow extends DataClass implements Insertable<BudgetLineRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String budgetId;
  final String categoryId;

  /// Per period, in the budget's currency.
  final int limitMinor;
  const BudgetLineRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.budgetId,
    required this.categoryId,
    required this.limitMinor,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['budget_id'] = Variable<String>(budgetId);
    map['category_id'] = Variable<String>(categoryId);
    map['limit_minor'] = Variable<int>(limitMinor);
    return map;
  }

  BudgetLineTableCompanion toCompanion(bool nullToAbsent) {
    return BudgetLineTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      budgetId: Value(budgetId),
      categoryId: Value(categoryId),
      limitMinor: Value(limitMinor),
    );
  }

  factory BudgetLineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BudgetLineRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      budgetId: serializer.fromJson<String>(json['budgetId']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      limitMinor: serializer.fromJson<int>(json['limitMinor']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'budgetId': serializer.toJson<String>(budgetId),
      'categoryId': serializer.toJson<String>(categoryId),
      'limitMinor': serializer.toJson<int>(limitMinor),
    };
  }

  BudgetLineRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? budgetId,
    String? categoryId,
    int? limitMinor,
  }) => BudgetLineRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    budgetId: budgetId ?? this.budgetId,
    categoryId: categoryId ?? this.categoryId,
    limitMinor: limitMinor ?? this.limitMinor,
  );
  BudgetLineRow copyWithCompanion(BudgetLineTableCompanion data) {
    return BudgetLineRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      budgetId: data.budgetId.present ? data.budgetId.value : this.budgetId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      limitMinor: data.limitMinor.present
          ? data.limitMinor.value
          : this.limitMinor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BudgetLineRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('budgetId: $budgetId, ')
          ..write('categoryId: $categoryId, ')
          ..write('limitMinor: $limitMinor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    budgetId,
    categoryId,
    limitMinor,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BudgetLineRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.budgetId == this.budgetId &&
          other.categoryId == this.categoryId &&
          other.limitMinor == this.limitMinor);
}

class BudgetLineTableCompanion extends UpdateCompanion<BudgetLineRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> budgetId;
  final Value<String> categoryId;
  final Value<int> limitMinor;
  final Value<int> rowid;
  const BudgetLineTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.budgetId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.limitMinor = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BudgetLineTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String budgetId,
    required String categoryId,
    required int limitMinor,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       budgetId = Value(budgetId),
       categoryId = Value(categoryId),
       limitMinor = Value(limitMinor);
  static Insertable<BudgetLineRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? budgetId,
    Expression<String>? categoryId,
    Expression<int>? limitMinor,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (budgetId != null) 'budget_id': budgetId,
      if (categoryId != null) 'category_id': categoryId,
      if (limitMinor != null) 'limit_minor': limitMinor,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BudgetLineTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? budgetId,
    Value<String>? categoryId,
    Value<int>? limitMinor,
    Value<int>? rowid,
  }) {
    return BudgetLineTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      budgetId: budgetId ?? this.budgetId,
      categoryId: categoryId ?? this.categoryId,
      limitMinor: limitMinor ?? this.limitMinor,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (budgetId.present) {
      map['budget_id'] = Variable<String>(budgetId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (limitMinor.present) {
      map['limit_minor'] = Variable<int>(limitMinor.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetLineTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('budgetId: $budgetId, ')
          ..write('categoryId: $categoryId, ')
          ..write('limitMinor: $limitMinor, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GoalTableTable extends GoalTable
    with TableInfo<$GoalTableTable, GoalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GoalTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    check: () => ComparableExpr(
      StringExpressionOperators(name).trim().length,
    ).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMinorMeta = const VerificationMeta(
    'targetMinor',
  );
  @override
  late final GeneratedColumn<int> targetMinor = GeneratedColumn<int>(
    'target_minor',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _targetOnMeta = const VerificationMeta(
    'targetOn',
  );
  @override
  late final GeneratedColumn<String> targetOn = GeneratedColumn<String>(
    'target_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<GoalMode, String> mode =
      GeneratedColumn<String>(
        'mode',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<GoalMode>($GoalTableTable.$convertermode);
  static const VerificationMeta _linkedAccountIdMeta = const VerificationMeta(
    'linkedAccountId',
  );
  @override
  late final GeneratedColumn<String> linkedAccountId = GeneratedColumn<String>(
    'linked_account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id)',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<GoalStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<GoalStatus>($GoalTableTable.$converterstatus);
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    targetMinor,
    currencyCode,
    targetOn,
    mode,
    linkedAccountId,
    status,
    icon,
    color,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'savings_goals';
  @override
  VerificationContext validateIntegrity(
    Insertable<GoalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('target_minor')) {
      context.handle(
        _targetMinorMeta,
        targetMinor.isAcceptableOrUnknown(
          data['target_minor']!,
          _targetMinorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_targetMinorMeta);
    }
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_currencyCodeMeta);
    }
    if (data.containsKey('target_on')) {
      context.handle(
        _targetOnMeta,
        targetOn.isAcceptableOrUnknown(data['target_on']!, _targetOnMeta),
      );
    }
    if (data.containsKey('linked_account_id')) {
      context.handle(
        _linkedAccountIdMeta,
        linkedAccountId.isAcceptableOrUnknown(
          data['linked_account_id']!,
          _linkedAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GoalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GoalRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      targetMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_minor'],
      )!,
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      )!,
      targetOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_on'],
      ),
      mode: $GoalTableTable.$convertermode.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}mode'],
        )!,
      ),
      linkedAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_account_id'],
      ),
      status: $GoalTableTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      ),
    );
  }

  @override
  $GoalTableTable createAlias(String alias) {
    return $GoalTableTable(attachedDatabase, alias);
  }

  static TypeConverter<GoalMode, String> $convertermode =
      const CodedEnumConverter(GoalMode.values);
  static TypeConverter<GoalStatus, String> $converterstatus =
      const CodedEnumConverter(GoalStatus.values);
}

class GoalRow extends DataClass implements Insertable<GoalRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String name;
  final int targetMinor;
  final String currencyCode;

  /// Optional `YYYY-MM-DD` to reach the target by.
  final String? targetOn;
  final GoalMode mode;

  /// Set iff [mode] is linked_account: an asset account of the same profile
  /// and currency (trigger).
  final String? linkedAccountId;
  final GoalStatus status;
  final String? icon;
  final int? color;
  const GoalRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.name,
    required this.targetMinor,
    required this.currencyCode,
    this.targetOn,
    required this.mode,
    this.linkedAccountId,
    required this.status,
    this.icon,
    this.color,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['name'] = Variable<String>(name);
    map['target_minor'] = Variable<int>(targetMinor);
    map['currency_code'] = Variable<String>(currencyCode);
    if (!nullToAbsent || targetOn != null) {
      map['target_on'] = Variable<String>(targetOn);
    }
    {
      map['mode'] = Variable<String>(
        $GoalTableTable.$convertermode.toSql(mode),
      );
    }
    if (!nullToAbsent || linkedAccountId != null) {
      map['linked_account_id'] = Variable<String>(linkedAccountId);
    }
    {
      map['status'] = Variable<String>(
        $GoalTableTable.$converterstatus.toSql(status),
      );
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<int>(color);
    }
    return map;
  }

  GoalTableCompanion toCompanion(bool nullToAbsent) {
    return GoalTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      name: Value(name),
      targetMinor: Value(targetMinor),
      currencyCode: Value(currencyCode),
      targetOn: targetOn == null && nullToAbsent
          ? const Value.absent()
          : Value(targetOn),
      mode: Value(mode),
      linkedAccountId: linkedAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedAccountId),
      status: Value(status),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
    );
  }

  factory GoalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GoalRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      name: serializer.fromJson<String>(json['name']),
      targetMinor: serializer.fromJson<int>(json['targetMinor']),
      currencyCode: serializer.fromJson<String>(json['currencyCode']),
      targetOn: serializer.fromJson<String?>(json['targetOn']),
      mode: serializer.fromJson<GoalMode>(json['mode']),
      linkedAccountId: serializer.fromJson<String?>(json['linkedAccountId']),
      status: serializer.fromJson<GoalStatus>(json['status']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<int?>(json['color']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'name': serializer.toJson<String>(name),
      'targetMinor': serializer.toJson<int>(targetMinor),
      'currencyCode': serializer.toJson<String>(currencyCode),
      'targetOn': serializer.toJson<String?>(targetOn),
      'mode': serializer.toJson<GoalMode>(mode),
      'linkedAccountId': serializer.toJson<String?>(linkedAccountId),
      'status': serializer.toJson<GoalStatus>(status),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<int?>(color),
    };
  }

  GoalRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? name,
    int? targetMinor,
    String? currencyCode,
    Value<String?> targetOn = const Value.absent(),
    GoalMode? mode,
    Value<String?> linkedAccountId = const Value.absent(),
    GoalStatus? status,
    Value<String?> icon = const Value.absent(),
    Value<int?> color = const Value.absent(),
  }) => GoalRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    name: name ?? this.name,
    targetMinor: targetMinor ?? this.targetMinor,
    currencyCode: currencyCode ?? this.currencyCode,
    targetOn: targetOn.present ? targetOn.value : this.targetOn,
    mode: mode ?? this.mode,
    linkedAccountId: linkedAccountId.present
        ? linkedAccountId.value
        : this.linkedAccountId,
    status: status ?? this.status,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
  );
  GoalRow copyWithCompanion(GoalTableCompanion data) {
    return GoalRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      name: data.name.present ? data.name.value : this.name,
      targetMinor: data.targetMinor.present
          ? data.targetMinor.value
          : this.targetMinor,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      targetOn: data.targetOn.present ? data.targetOn.value : this.targetOn,
      mode: data.mode.present ? data.mode.value : this.mode,
      linkedAccountId: data.linkedAccountId.present
          ? data.linkedAccountId.value
          : this.linkedAccountId,
      status: data.status.present ? data.status.value : this.status,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GoalRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('targetMinor: $targetMinor, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('targetOn: $targetOn, ')
          ..write('mode: $mode, ')
          ..write('linkedAccountId: $linkedAccountId, ')
          ..write('status: $status, ')
          ..write('icon: $icon, ')
          ..write('color: $color')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    name,
    targetMinor,
    currencyCode,
    targetOn,
    mode,
    linkedAccountId,
    status,
    icon,
    color,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GoalRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.name == this.name &&
          other.targetMinor == this.targetMinor &&
          other.currencyCode == this.currencyCode &&
          other.targetOn == this.targetOn &&
          other.mode == this.mode &&
          other.linkedAccountId == this.linkedAccountId &&
          other.status == this.status &&
          other.icon == this.icon &&
          other.color == this.color);
}

class GoalTableCompanion extends UpdateCompanion<GoalRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> name;
  final Value<int> targetMinor;
  final Value<String> currencyCode;
  final Value<String?> targetOn;
  final Value<GoalMode> mode;
  final Value<String?> linkedAccountId;
  final Value<GoalStatus> status;
  final Value<String?> icon;
  final Value<int?> color;
  final Value<int> rowid;
  const GoalTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.name = const Value.absent(),
    this.targetMinor = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.targetOn = const Value.absent(),
    this.mode = const Value.absent(),
    this.linkedAccountId = const Value.absent(),
    this.status = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GoalTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String name,
    required int targetMinor,
    required String currencyCode,
    this.targetOn = const Value.absent(),
    required GoalMode mode,
    this.linkedAccountId = const Value.absent(),
    required GoalStatus status,
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       name = Value(name),
       targetMinor = Value(targetMinor),
       currencyCode = Value(currencyCode),
       mode = Value(mode),
       status = Value(status);
  static Insertable<GoalRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? name,
    Expression<int>? targetMinor,
    Expression<String>? currencyCode,
    Expression<String>? targetOn,
    Expression<String>? mode,
    Expression<String>? linkedAccountId,
    Expression<String>? status,
    Expression<String>? icon,
    Expression<int>? color,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (name != null) 'name': name,
      if (targetMinor != null) 'target_minor': targetMinor,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (targetOn != null) 'target_on': targetOn,
      if (mode != null) 'mode': mode,
      if (linkedAccountId != null) 'linked_account_id': linkedAccountId,
      if (status != null) 'status': status,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GoalTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? name,
    Value<int>? targetMinor,
    Value<String>? currencyCode,
    Value<String?>? targetOn,
    Value<GoalMode>? mode,
    Value<String?>? linkedAccountId,
    Value<GoalStatus>? status,
    Value<String?>? icon,
    Value<int?>? color,
    Value<int>? rowid,
  }) {
    return GoalTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      name: name ?? this.name,
      targetMinor: targetMinor ?? this.targetMinor,
      currencyCode: currencyCode ?? this.currencyCode,
      targetOn: targetOn ?? this.targetOn,
      mode: mode ?? this.mode,
      linkedAccountId: linkedAccountId ?? this.linkedAccountId,
      status: status ?? this.status,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (targetMinor.present) {
      map['target_minor'] = Variable<int>(targetMinor.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (targetOn.present) {
      map['target_on'] = Variable<String>(targetOn.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(
        $GoalTableTable.$convertermode.toSql(mode.value),
      );
    }
    if (linkedAccountId.present) {
      map['linked_account_id'] = Variable<String>(linkedAccountId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $GoalTableTable.$converterstatus.toSql(status.value),
      );
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GoalTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('name: $name, ')
          ..write('targetMinor: $targetMinor, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('targetOn: $targetOn, ')
          ..write('mode: $mode, ')
          ..write('linkedAccountId: $linkedAccountId, ')
          ..write('status: $status, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GoalAllocationTableTable extends GoalAllocationTable
    with TableInfo<$GoalAllocationTableTable, GoalAllocationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GoalAllocationTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goalIdMeta = const VerificationMeta('goalId');
  @override
  late final GeneratedColumn<String> goalId = GeneratedColumn<String>(
    'goal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES savings_goals (id)',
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
  static const VerificationMeta _occurredOnMeta = const VerificationMeta(
    'occurredOn',
  );
  @override
  late final GeneratedColumn<String> occurredOn = GeneratedColumn<String>(
    'occurred_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    goalId,
    amountMinor,
    occurredOn,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'goal_allocations';
  @override
  VerificationContext validateIntegrity(
    Insertable<GoalAllocationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('goal_id')) {
      context.handle(
        _goalIdMeta,
        goalId.isAcceptableOrUnknown(data['goal_id']!, _goalIdMeta),
      );
    } else if (isInserting) {
      context.missing(_goalIdMeta);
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
    if (data.containsKey('occurred_on')) {
      context.handle(
        _occurredOnMeta,
        occurredOn.isAcceptableOrUnknown(data['occurred_on']!, _occurredOnMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredOnMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GoalAllocationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GoalAllocationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      goalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}goal_id'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      occurredOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurred_on'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $GoalAllocationTableTable createAlias(String alias) {
    return $GoalAllocationTableTable(attachedDatabase, alias);
  }
}

class GoalAllocationRow extends DataClass
    implements Insertable<GoalAllocationRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String goalId;
  final int amountMinor;
  final String occurredOn;
  final String? note;
  const GoalAllocationRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.goalId,
    required this.amountMinor,
    required this.occurredOn,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['goal_id'] = Variable<String>(goalId);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['occurred_on'] = Variable<String>(occurredOn);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  GoalAllocationTableCompanion toCompanion(bool nullToAbsent) {
    return GoalAllocationTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      goalId: Value(goalId),
      amountMinor: Value(amountMinor),
      occurredOn: Value(occurredOn),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory GoalAllocationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GoalAllocationRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      goalId: serializer.fromJson<String>(json['goalId']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      occurredOn: serializer.fromJson<String>(json['occurredOn']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'goalId': serializer.toJson<String>(goalId),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'occurredOn': serializer.toJson<String>(occurredOn),
      'note': serializer.toJson<String?>(note),
    };
  }

  GoalAllocationRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? goalId,
    int? amountMinor,
    String? occurredOn,
    Value<String?> note = const Value.absent(),
  }) => GoalAllocationRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    goalId: goalId ?? this.goalId,
    amountMinor: amountMinor ?? this.amountMinor,
    occurredOn: occurredOn ?? this.occurredOn,
    note: note.present ? note.value : this.note,
  );
  GoalAllocationRow copyWithCompanion(GoalAllocationTableCompanion data) {
    return GoalAllocationRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      goalId: data.goalId.present ? data.goalId.value : this.goalId,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      occurredOn: data.occurredOn.present
          ? data.occurredOn.value
          : this.occurredOn,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GoalAllocationRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('goalId: $goalId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    goalId,
    amountMinor,
    occurredOn,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GoalAllocationRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.goalId == this.goalId &&
          other.amountMinor == this.amountMinor &&
          other.occurredOn == this.occurredOn &&
          other.note == this.note);
}

class GoalAllocationTableCompanion extends UpdateCompanion<GoalAllocationRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> goalId;
  final Value<int> amountMinor;
  final Value<String> occurredOn;
  final Value<String?> note;
  final Value<int> rowid;
  const GoalAllocationTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.goalId = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.occurredOn = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GoalAllocationTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String goalId,
    required int amountMinor,
    required String occurredOn,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       goalId = Value(goalId),
       amountMinor = Value(amountMinor),
       occurredOn = Value(occurredOn);
  static Insertable<GoalAllocationRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? goalId,
    Expression<int>? amountMinor,
    Expression<String>? occurredOn,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (goalId != null) 'goal_id': goalId,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (occurredOn != null) 'occurred_on': occurredOn,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GoalAllocationTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? goalId,
    Value<int>? amountMinor,
    Value<String>? occurredOn,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return GoalAllocationTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      goalId: goalId ?? this.goalId,
      amountMinor: amountMinor ?? this.amountMinor,
      occurredOn: occurredOn ?? this.occurredOn,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (goalId.present) {
      map['goal_id'] = Variable<String>(goalId.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (occurredOn.present) {
      map['occurred_on'] = Variable<String>(occurredOn.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GoalAllocationTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('goalId: $goalId, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DebtTableTable extends DebtTable
    with TableInfo<$DebtTableTable, DebtRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DebtTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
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
      'UNIQUE REFERENCES accounts (id)',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DebtDirection, String> direction =
      GeneratedColumn<String>(
        'direction',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DebtDirection>($DebtTableTable.$converterdirection);
  static const VerificationMeta _counterpartyMeta = const VerificationMeta(
    'counterparty',
  );
  @override
  late final GeneratedColumn<String> counterparty = GeneratedColumn<String>(
    'counterparty',
    aliasedName,
    false,
    check: () => ComparableExpr(
      StringExpressionOperators(counterparty).trim().length,
    ).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _interestRateBpsMeta = const VerificationMeta(
    'interestRateBps',
  );
  @override
  late final GeneratedColumn<int> interestRateBps = GeneratedColumn<int>(
    'interest_rate_bps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueOnMeta = const VerificationMeta('dueOn');
  @override
  late final GeneratedColumn<String> dueOn = GeneratedColumn<String>(
    'due_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    accountId,
    direction,
    counterparty,
    interestRateBps,
    dueOn,
    notes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'debts';
  @override
  VerificationContext validateIntegrity(
    Insertable<DebtRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('counterparty')) {
      context.handle(
        _counterpartyMeta,
        counterparty.isAcceptableOrUnknown(
          data['counterparty']!,
          _counterpartyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_counterpartyMeta);
    }
    if (data.containsKey('interest_rate_bps')) {
      context.handle(
        _interestRateBpsMeta,
        interestRateBps.isAcceptableOrUnknown(
          data['interest_rate_bps']!,
          _interestRateBpsMeta,
        ),
      );
    }
    if (data.containsKey('due_on')) {
      context.handle(
        _dueOnMeta,
        dueOn.isAcceptableOrUnknown(data['due_on']!, _dueOnMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DebtRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DebtRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      direction: $DebtTableTable.$converterdirection.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}direction'],
        )!,
      ),
      counterparty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterparty'],
      )!,
      interestRateBps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interest_rate_bps'],
      ),
      dueOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_on'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
    );
  }

  @override
  $DebtTableTable createAlias(String alias) {
    return $DebtTableTable(attachedDatabase, alias);
  }

  static TypeConverter<DebtDirection, String> $converterdirection =
      const CodedEnumConverter(DebtDirection.values);
}

class DebtRow extends DataClass implements Insertable<DebtRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;

  /// The receivable or loan account; one debt per account, ever.
  final String accountId;
  final DebtDirection direction;

  /// The person or lender; also the account's name.
  final String counterparty;

  /// Yearly rate for reference, in basis points (1250 = 12.5 %).
  final int? interestRateBps;

  /// Optional `YYYY-MM-DD` the money should be back by.
  final String? dueOn;
  final String? notes;
  const DebtRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.accountId,
    required this.direction,
    required this.counterparty,
    this.interestRateBps,
    this.dueOn,
    this.notes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['account_id'] = Variable<String>(accountId);
    {
      map['direction'] = Variable<String>(
        $DebtTableTable.$converterdirection.toSql(direction),
      );
    }
    map['counterparty'] = Variable<String>(counterparty);
    if (!nullToAbsent || interestRateBps != null) {
      map['interest_rate_bps'] = Variable<int>(interestRateBps);
    }
    if (!nullToAbsent || dueOn != null) {
      map['due_on'] = Variable<String>(dueOn);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    return map;
  }

  DebtTableCompanion toCompanion(bool nullToAbsent) {
    return DebtTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      accountId: Value(accountId),
      direction: Value(direction),
      counterparty: Value(counterparty),
      interestRateBps: interestRateBps == null && nullToAbsent
          ? const Value.absent()
          : Value(interestRateBps),
      dueOn: dueOn == null && nullToAbsent
          ? const Value.absent()
          : Value(dueOn),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
    );
  }

  factory DebtRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DebtRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      accountId: serializer.fromJson<String>(json['accountId']),
      direction: serializer.fromJson<DebtDirection>(json['direction']),
      counterparty: serializer.fromJson<String>(json['counterparty']),
      interestRateBps: serializer.fromJson<int?>(json['interestRateBps']),
      dueOn: serializer.fromJson<String?>(json['dueOn']),
      notes: serializer.fromJson<String?>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'accountId': serializer.toJson<String>(accountId),
      'direction': serializer.toJson<DebtDirection>(direction),
      'counterparty': serializer.toJson<String>(counterparty),
      'interestRateBps': serializer.toJson<int?>(interestRateBps),
      'dueOn': serializer.toJson<String?>(dueOn),
      'notes': serializer.toJson<String?>(notes),
    };
  }

  DebtRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? accountId,
    DebtDirection? direction,
    String? counterparty,
    Value<int?> interestRateBps = const Value.absent(),
    Value<String?> dueOn = const Value.absent(),
    Value<String?> notes = const Value.absent(),
  }) => DebtRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    accountId: accountId ?? this.accountId,
    direction: direction ?? this.direction,
    counterparty: counterparty ?? this.counterparty,
    interestRateBps: interestRateBps.present
        ? interestRateBps.value
        : this.interestRateBps,
    dueOn: dueOn.present ? dueOn.value : this.dueOn,
    notes: notes.present ? notes.value : this.notes,
  );
  DebtRow copyWithCompanion(DebtTableCompanion data) {
    return DebtRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      direction: data.direction.present ? data.direction.value : this.direction,
      counterparty: data.counterparty.present
          ? data.counterparty.value
          : this.counterparty,
      interestRateBps: data.interestRateBps.present
          ? data.interestRateBps.value
          : this.interestRateBps,
      dueOn: data.dueOn.present ? data.dueOn.value : this.dueOn,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DebtRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('accountId: $accountId, ')
          ..write('direction: $direction, ')
          ..write('counterparty: $counterparty, ')
          ..write('interestRateBps: $interestRateBps, ')
          ..write('dueOn: $dueOn, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    accountId,
    direction,
    counterparty,
    interestRateBps,
    dueOn,
    notes,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DebtRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.accountId == this.accountId &&
          other.direction == this.direction &&
          other.counterparty == this.counterparty &&
          other.interestRateBps == this.interestRateBps &&
          other.dueOn == this.dueOn &&
          other.notes == this.notes);
}

class DebtTableCompanion extends UpdateCompanion<DebtRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> accountId;
  final Value<DebtDirection> direction;
  final Value<String> counterparty;
  final Value<int?> interestRateBps;
  final Value<String?> dueOn;
  final Value<String?> notes;
  final Value<int> rowid;
  const DebtTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.accountId = const Value.absent(),
    this.direction = const Value.absent(),
    this.counterparty = const Value.absent(),
    this.interestRateBps = const Value.absent(),
    this.dueOn = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DebtTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String accountId,
    required DebtDirection direction,
    required String counterparty,
    this.interestRateBps = const Value.absent(),
    this.dueOn = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       accountId = Value(accountId),
       direction = Value(direction),
       counterparty = Value(counterparty);
  static Insertable<DebtRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? accountId,
    Expression<String>? direction,
    Expression<String>? counterparty,
    Expression<int>? interestRateBps,
    Expression<String>? dueOn,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (accountId != null) 'account_id': accountId,
      if (direction != null) 'direction': direction,
      if (counterparty != null) 'counterparty': counterparty,
      if (interestRateBps != null) 'interest_rate_bps': interestRateBps,
      if (dueOn != null) 'due_on': dueOn,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DebtTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? accountId,
    Value<DebtDirection>? direction,
    Value<String>? counterparty,
    Value<int?>? interestRateBps,
    Value<String?>? dueOn,
    Value<String?>? notes,
    Value<int>? rowid,
  }) {
    return DebtTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      accountId: accountId ?? this.accountId,
      direction: direction ?? this.direction,
      counterparty: counterparty ?? this.counterparty,
      interestRateBps: interestRateBps ?? this.interestRateBps,
      dueOn: dueOn ?? this.dueOn,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(
        $DebtTableTable.$converterdirection.toSql(direction.value),
      );
    }
    if (counterparty.present) {
      map['counterparty'] = Variable<String>(counterparty.value);
    }
    if (interestRateBps.present) {
      map['interest_rate_bps'] = Variable<int>(interestRateBps.value);
    }
    if (dueOn.present) {
      map['due_on'] = Variable<String>(dueOn.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DebtTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('accountId: $accountId, ')
          ..write('direction: $direction, ')
          ..write('counterparty: $counterparty, ')
          ..write('interestRateBps: $interestRateBps, ')
          ..write('dueOn: $dueOn, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExchangeRateTableTable extends ExchangeRateTable
    with TableInfo<$ExchangeRateTableTable, ExchangeRateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExchangeRateTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _baseCodeMeta = const VerificationMeta(
    'baseCode',
  );
  @override
  late final GeneratedColumn<String> baseCode = GeneratedColumn<String>(
    'base_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _quoteCodeMeta = const VerificationMeta(
    'quoteCode',
  );
  @override
  late final GeneratedColumn<String> quoteCode = GeneratedColumn<String>(
    'quote_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES currencies (code)',
    ),
  );
  static const VerificationMeta _rateMeta = const VerificationMeta('rate');
  @override
  late final GeneratedColumn<String> rate = GeneratedColumn<String>(
    'rate',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _asOfMeta = const VerificationMeta('asOf');
  @override
  late final GeneratedColumn<String> asOf = GeneratedColumn<String>(
    'as_of',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    baseCode,
    quoteCode,
    rate,
    asOf,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exchange_rates';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExchangeRateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('base_code')) {
      context.handle(
        _baseCodeMeta,
        baseCode.isAcceptableOrUnknown(data['base_code']!, _baseCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_baseCodeMeta);
    }
    if (data.containsKey('quote_code')) {
      context.handle(
        _quoteCodeMeta,
        quoteCode.isAcceptableOrUnknown(data['quote_code']!, _quoteCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_quoteCodeMeta);
    }
    if (data.containsKey('rate')) {
      context.handle(
        _rateMeta,
        rate.isAcceptableOrUnknown(data['rate']!, _rateMeta),
      );
    } else if (isInserting) {
      context.missing(_rateMeta);
    }
    if (data.containsKey('as_of')) {
      context.handle(
        _asOfMeta,
        asOf.isAcceptableOrUnknown(data['as_of']!, _asOfMeta),
      );
    } else if (isInserting) {
      context.missing(_asOfMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExchangeRateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExchangeRateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      baseCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_code'],
      )!,
      quoteCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote_code'],
      )!,
      rate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rate'],
      )!,
      asOf: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}as_of'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $ExchangeRateTableTable createAlias(String alias) {
    return $ExchangeRateTableTable(attachedDatabase, alias);
  }
}

class ExchangeRateRow extends DataClass implements Insertable<ExchangeRateRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String baseCode;
  final String quoteCode;

  /// Positive decimal text in one spelling (`ExchangeRate.rateText`): no
  /// sign, no leading or trailing zeros, at most 18 significant digits.
  final String rate;

  /// `YYYY-MM-DD` the rate applies from.
  final String asOf;

  /// Where it came from: only `manual` (typed, or taken from an exchange)
  /// until rates can be fetched.
  final String source;
  const ExchangeRateRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.baseCode,
    required this.quoteCode,
    required this.rate,
    required this.asOf,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['base_code'] = Variable<String>(baseCode);
    map['quote_code'] = Variable<String>(quoteCode);
    map['rate'] = Variable<String>(rate);
    map['as_of'] = Variable<String>(asOf);
    map['source'] = Variable<String>(source);
    return map;
  }

  ExchangeRateTableCompanion toCompanion(bool nullToAbsent) {
    return ExchangeRateTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      baseCode: Value(baseCode),
      quoteCode: Value(quoteCode),
      rate: Value(rate),
      asOf: Value(asOf),
      source: Value(source),
    );
  }

  factory ExchangeRateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExchangeRateRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      baseCode: serializer.fromJson<String>(json['baseCode']),
      quoteCode: serializer.fromJson<String>(json['quoteCode']),
      rate: serializer.fromJson<String>(json['rate']),
      asOf: serializer.fromJson<String>(json['asOf']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'baseCode': serializer.toJson<String>(baseCode),
      'quoteCode': serializer.toJson<String>(quoteCode),
      'rate': serializer.toJson<String>(rate),
      'asOf': serializer.toJson<String>(asOf),
      'source': serializer.toJson<String>(source),
    };
  }

  ExchangeRateRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? baseCode,
    String? quoteCode,
    String? rate,
    String? asOf,
    String? source,
  }) => ExchangeRateRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    baseCode: baseCode ?? this.baseCode,
    quoteCode: quoteCode ?? this.quoteCode,
    rate: rate ?? this.rate,
    asOf: asOf ?? this.asOf,
    source: source ?? this.source,
  );
  ExchangeRateRow copyWithCompanion(ExchangeRateTableCompanion data) {
    return ExchangeRateRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      baseCode: data.baseCode.present ? data.baseCode.value : this.baseCode,
      quoteCode: data.quoteCode.present ? data.quoteCode.value : this.quoteCode,
      rate: data.rate.present ? data.rate.value : this.rate,
      asOf: data.asOf.present ? data.asOf.value : this.asOf,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExchangeRateRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('baseCode: $baseCode, ')
          ..write('quoteCode: $quoteCode, ')
          ..write('rate: $rate, ')
          ..write('asOf: $asOf, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    baseCode,
    quoteCode,
    rate,
    asOf,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExchangeRateRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.baseCode == this.baseCode &&
          other.quoteCode == this.quoteCode &&
          other.rate == this.rate &&
          other.asOf == this.asOf &&
          other.source == this.source);
}

class ExchangeRateTableCompanion extends UpdateCompanion<ExchangeRateRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> baseCode;
  final Value<String> quoteCode;
  final Value<String> rate;
  final Value<String> asOf;
  final Value<String> source;
  final Value<int> rowid;
  const ExchangeRateTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.baseCode = const Value.absent(),
    this.quoteCode = const Value.absent(),
    this.rate = const Value.absent(),
    this.asOf = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExchangeRateTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String baseCode,
    required String quoteCode,
    required String rate,
    required String asOf,
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       baseCode = Value(baseCode),
       quoteCode = Value(quoteCode),
       rate = Value(rate),
       asOf = Value(asOf);
  static Insertable<ExchangeRateRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? baseCode,
    Expression<String>? quoteCode,
    Expression<String>? rate,
    Expression<String>? asOf,
    Expression<String>? source,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (baseCode != null) 'base_code': baseCode,
      if (quoteCode != null) 'quote_code': quoteCode,
      if (rate != null) 'rate': rate,
      if (asOf != null) 'as_of': asOf,
      if (source != null) 'source': source,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExchangeRateTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? baseCode,
    Value<String>? quoteCode,
    Value<String>? rate,
    Value<String>? asOf,
    Value<String>? source,
    Value<int>? rowid,
  }) {
    return ExchangeRateTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      baseCode: baseCode ?? this.baseCode,
      quoteCode: quoteCode ?? this.quoteCode,
      rate: rate ?? this.rate,
      asOf: asOf ?? this.asOf,
      source: source ?? this.source,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (baseCode.present) {
      map['base_code'] = Variable<String>(baseCode.value);
    }
    if (quoteCode.present) {
      map['quote_code'] = Variable<String>(quoteCode.value);
    }
    if (rate.present) {
      map['rate'] = Variable<String>(rate.value);
    }
    if (asOf.present) {
      map['as_of'] = Variable<String>(asOf.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExchangeRateTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('baseCode: $baseCode, ')
          ..write('quoteCode: $quoteCode, ')
          ..write('rate: $rate, ')
          ..write('asOf: $asOf, ')
          ..write('source: $source, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttachmentTableTable extends AttachmentTable
    with TableInfo<$AttachmentTableTable, AttachmentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttachmentTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    check: () => id.length.equals(36),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAt).isBiggerOrEqual(createdAt),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    check: () => ComparableExpr(version).isBiggerOrEqualValue(1),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES profiles (id)',
    ),
  );
  static const VerificationMeta _transactionIdMeta = const VerificationMeta(
    'transactionId',
  );
  @override
  late final GeneratedColumn<String> transactionId = GeneratedColumn<String>(
    'transaction_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES transactions (id)',
    ),
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remoteKeyMeta = const VerificationMeta(
    'remoteKey',
  );
  @override
  late final GeneratedColumn<String> remoteKey = GeneratedColumn<String>(
    'remote_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _uploadStateMeta = const VerificationMeta(
    'uploadState',
  );
  @override
  late final GeneratedColumn<String> uploadState = GeneratedColumn<String>(
    'upload_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('local'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    transactionId,
    fileName,
    mimeType,
    sizeBytes,
    sha256,
    remoteKey,
    uploadState,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attachments';
  @override
  VerificationContext validateIntegrity(
    Insertable<AttachmentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('transaction_id')) {
      context.handle(
        _transactionIdMeta,
        transactionId.isAcceptableOrUnknown(
          data['transaction_id']!,
          _transactionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_transactionIdMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('remote_key')) {
      context.handle(
        _remoteKeyMeta,
        remoteKey.isAcceptableOrUnknown(data['remote_key']!, _remoteKeyMeta),
      );
    }
    if (data.containsKey('upload_state')) {
      context.handle(
        _uploadStateMeta,
        uploadState.isAcceptableOrUnknown(
          data['upload_state']!,
          _uploadStateMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AttachmentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttachmentRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      transactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transaction_id'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      remoteKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_key'],
      ),
      uploadState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upload_state'],
      )!,
    );
  }

  @override
  $AttachmentTableTable createAlias(String alias) {
    return $AttachmentTableTable(attachedDatabase, alias);
  }
}

class AttachmentRow extends DataClass implements Insertable<AttachmentRow> {
  /// UUIDv7, lowercase canonical form.
  final String id;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  /// Local edit counter, bumped on every change.
  final int version;

  /// Last version acknowledged by the server; null until synced.
  final int? serverVersion;
  final String profileId;
  final String transactionId;

  /// What the user sees ("receipt.jpg"): a name, never a path.
  final String fileName;

  /// Read from the bytes when added, never from the name.
  final String mimeType;
  final int sizeBytes;

  /// SHA-256 of the bytes, lowercase hex; checked whenever they are read.
  final String sha256;

  /// Where the bytes are stored in the cloud (Phase 5); null until then.
  final String? remoteKey;

  /// Only `local` until cloud sync uploads files.
  final String uploadState;
  const AttachmentRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.version,
    this.serverVersion,
    required this.profileId,
    required this.transactionId,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.sha256,
    this.remoteKey,
    required this.uploadState,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['version'] = Variable<int>(version);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['profile_id'] = Variable<String>(profileId);
    map['transaction_id'] = Variable<String>(transactionId);
    map['file_name'] = Variable<String>(fileName);
    map['mime_type'] = Variable<String>(mimeType);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['sha256'] = Variable<String>(sha256);
    if (!nullToAbsent || remoteKey != null) {
      map['remote_key'] = Variable<String>(remoteKey);
    }
    map['upload_state'] = Variable<String>(uploadState);
    return map;
  }

  AttachmentTableCompanion toCompanion(bool nullToAbsent) {
    return AttachmentTableCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      version: Value(version),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      profileId: Value(profileId),
      transactionId: Value(transactionId),
      fileName: Value(fileName),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      sha256: Value(sha256),
      remoteKey: remoteKey == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteKey),
      uploadState: Value(uploadState),
    );
  }

  factory AttachmentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttachmentRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      version: serializer.fromJson<int>(json['version']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      profileId: serializer.fromJson<String>(json['profileId']),
      transactionId: serializer.fromJson<String>(json['transactionId']),
      fileName: serializer.fromJson<String>(json['fileName']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      sha256: serializer.fromJson<String>(json['sha256']),
      remoteKey: serializer.fromJson<String?>(json['remoteKey']),
      uploadState: serializer.fromJson<String>(json['uploadState']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'version': serializer.toJson<int>(version),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'profileId': serializer.toJson<String>(profileId),
      'transactionId': serializer.toJson<String>(transactionId),
      'fileName': serializer.toJson<String>(fileName),
      'mimeType': serializer.toJson<String>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'sha256': serializer.toJson<String>(sha256),
      'remoteKey': serializer.toJson<String?>(remoteKey),
      'uploadState': serializer.toJson<String>(uploadState),
    };
  }

  AttachmentRow copyWith({
    String? id,
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
    int? version,
    Value<int?> serverVersion = const Value.absent(),
    String? profileId,
    String? transactionId,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    String? sha256,
    Value<String?> remoteKey = const Value.absent(),
    String? uploadState,
  }) => AttachmentRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    version: version ?? this.version,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    profileId: profileId ?? this.profileId,
    transactionId: transactionId ?? this.transactionId,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    sha256: sha256 ?? this.sha256,
    remoteKey: remoteKey.present ? remoteKey.value : this.remoteKey,
    uploadState: uploadState ?? this.uploadState,
  );
  AttachmentRow copyWithCompanion(AttachmentTableCompanion data) {
    return AttachmentRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      version: data.version.present ? data.version.value : this.version,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      transactionId: data.transactionId.present
          ? data.transactionId.value
          : this.transactionId,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      remoteKey: data.remoteKey.present ? data.remoteKey.value : this.remoteKey,
      uploadState: data.uploadState.present
          ? data.uploadState.value
          : this.uploadState,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('transactionId: $transactionId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('sha256: $sha256, ')
          ..write('remoteKey: $remoteKey, ')
          ..write('uploadState: $uploadState')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    version,
    serverVersion,
    profileId,
    transactionId,
    fileName,
    mimeType,
    sizeBytes,
    sha256,
    remoteKey,
    uploadState,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttachmentRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.version == this.version &&
          other.serverVersion == this.serverVersion &&
          other.profileId == this.profileId &&
          other.transactionId == this.transactionId &&
          other.fileName == this.fileName &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.sha256 == this.sha256 &&
          other.remoteKey == this.remoteKey &&
          other.uploadState == this.uploadState);
}

class AttachmentTableCompanion extends UpdateCompanion<AttachmentRow> {
  final Value<String> id;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> version;
  final Value<int?> serverVersion;
  final Value<String> profileId;
  final Value<String> transactionId;
  final Value<String> fileName;
  final Value<String> mimeType;
  final Value<int> sizeBytes;
  final Value<String> sha256;
  final Value<String?> remoteKey;
  final Value<String> uploadState;
  final Value<int> rowid;
  const AttachmentTableCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.profileId = const Value.absent(),
    this.transactionId = const Value.absent(),
    this.fileName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.remoteKey = const Value.absent(),
    this.uploadState = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttachmentTableCompanion.insert({
    required String id,
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.version = const Value.absent(),
    this.serverVersion = const Value.absent(),
    required String profileId,
    required String transactionId,
    required String fileName,
    required String mimeType,
    required int sizeBytes,
    required String sha256,
    this.remoteKey = const Value.absent(),
    this.uploadState = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       profileId = Value(profileId),
       transactionId = Value(transactionId),
       fileName = Value(fileName),
       mimeType = Value(mimeType),
       sizeBytes = Value(sizeBytes),
       sha256 = Value(sha256);
  static Insertable<AttachmentRow> custom({
    Expression<String>? id,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? version,
    Expression<int>? serverVersion,
    Expression<String>? profileId,
    Expression<String>? transactionId,
    Expression<String>? fileName,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<String>? sha256,
    Expression<String>? remoteKey,
    Expression<String>? uploadState,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (version != null) 'version': version,
      if (serverVersion != null) 'server_version': serverVersion,
      if (profileId != null) 'profile_id': profileId,
      if (transactionId != null) 'transaction_id': transactionId,
      if (fileName != null) 'file_name': fileName,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (sha256 != null) 'sha256': sha256,
      if (remoteKey != null) 'remote_key': remoteKey,
      if (uploadState != null) 'upload_state': uploadState,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttachmentTableCompanion copyWith({
    Value<String>? id,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? version,
    Value<int?>? serverVersion,
    Value<String>? profileId,
    Value<String>? transactionId,
    Value<String>? fileName,
    Value<String>? mimeType,
    Value<int>? sizeBytes,
    Value<String>? sha256,
    Value<String?>? remoteKey,
    Value<String>? uploadState,
    Value<int>? rowid,
  }) {
    return AttachmentTableCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      version: version ?? this.version,
      serverVersion: serverVersion ?? this.serverVersion,
      profileId: profileId ?? this.profileId,
      transactionId: transactionId ?? this.transactionId,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      sha256: sha256 ?? this.sha256,
      remoteKey: remoteKey ?? this.remoteKey,
      uploadState: uploadState ?? this.uploadState,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (transactionId.present) {
      map['transaction_id'] = Variable<String>(transactionId.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (remoteKey.present) {
      map['remote_key'] = Variable<String>(remoteKey.value);
    }
    if (uploadState.present) {
      map['upload_state'] = Variable<String>(uploadState.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentTableCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('version: $version, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('profileId: $profileId, ')
          ..write('transactionId: $transactionId, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('sha256: $sha256, ')
          ..write('remoteKey: $remoteKey, ')
          ..write('uploadState: $uploadState, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttachmentContentTableTable extends AttachmentContentTable
    with TableInfo<$AttachmentContentTableTable, AttachmentContentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttachmentContentTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _attachmentIdMeta = const VerificationMeta(
    'attachmentId',
  );
  @override
  late final GeneratedColumn<String> attachmentId = GeneratedColumn<String>(
    'attachment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES attachments (id)',
    ),
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<Uint8List> bytes = GeneratedColumn<Uint8List>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [attachmentId, bytes];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attachment_contents';
  @override
  VerificationContext validateIntegrity(
    Insertable<AttachmentContentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('attachment_id')) {
      context.handle(
        _attachmentIdMeta,
        attachmentId.isAcceptableOrUnknown(
          data['attachment_id']!,
          _attachmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_attachmentIdMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {attachmentId};
  @override
  AttachmentContentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttachmentContentRow(
      attachmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attachment_id'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}bytes'],
      )!,
    );
  }

  @override
  $AttachmentContentTableTable createAlias(String alias) {
    return $AttachmentContentTableTable(attachedDatabase, alias);
  }
}

class AttachmentContentRow extends DataClass
    implements Insertable<AttachmentContentRow> {
  final String attachmentId;
  final Uint8List bytes;
  const AttachmentContentRow({required this.attachmentId, required this.bytes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['attachment_id'] = Variable<String>(attachmentId);
    map['bytes'] = Variable<Uint8List>(bytes);
    return map;
  }

  AttachmentContentTableCompanion toCompanion(bool nullToAbsent) {
    return AttachmentContentTableCompanion(
      attachmentId: Value(attachmentId),
      bytes: Value(bytes),
    );
  }

  factory AttachmentContentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttachmentContentRow(
      attachmentId: serializer.fromJson<String>(json['attachmentId']),
      bytes: serializer.fromJson<Uint8List>(json['bytes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'attachmentId': serializer.toJson<String>(attachmentId),
      'bytes': serializer.toJson<Uint8List>(bytes),
    };
  }

  AttachmentContentRow copyWith({String? attachmentId, Uint8List? bytes}) =>
      AttachmentContentRow(
        attachmentId: attachmentId ?? this.attachmentId,
        bytes: bytes ?? this.bytes,
      );
  AttachmentContentRow copyWithCompanion(AttachmentContentTableCompanion data) {
    return AttachmentContentRow(
      attachmentId: data.attachmentId.present
          ? data.attachmentId.value
          : this.attachmentId,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentContentRow(')
          ..write('attachmentId: $attachmentId, ')
          ..write('bytes: $bytes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(attachmentId, $driftBlobEquality.hash(bytes));
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttachmentContentRow &&
          other.attachmentId == this.attachmentId &&
          $driftBlobEquality.equals(other.bytes, this.bytes));
}

class AttachmentContentTableCompanion
    extends UpdateCompanion<AttachmentContentRow> {
  final Value<String> attachmentId;
  final Value<Uint8List> bytes;
  final Value<int> rowid;
  const AttachmentContentTableCompanion({
    this.attachmentId = const Value.absent(),
    this.bytes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttachmentContentTableCompanion.insert({
    required String attachmentId,
    required Uint8List bytes,
    this.rowid = const Value.absent(),
  }) : attachmentId = Value(attachmentId),
       bytes = Value(bytes);
  static Insertable<AttachmentContentRow> custom({
    Expression<String>? attachmentId,
    Expression<Uint8List>? bytes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (attachmentId != null) 'attachment_id': attachmentId,
      if (bytes != null) 'bytes': bytes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttachmentContentTableCompanion copyWith({
    Value<String>? attachmentId,
    Value<Uint8List>? bytes,
    Value<int>? rowid,
  }) {
    return AttachmentContentTableCompanion(
      attachmentId: attachmentId ?? this.attachmentId,
      bytes: bytes ?? this.bytes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (attachmentId.present) {
      map['attachment_id'] = Variable<String>(attachmentId.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<Uint8List>(bytes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentContentTableCompanion(')
          ..write('attachmentId: $attachmentId, ')
          ..write('bytes: $bytes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingTableTable extends AppSettingTable
    with TableInfo<$AppSettingTableTable, AppSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    check: () => ComparableExpr(key.length).isBetweenValues(1, 100),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, scope, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AppSettingTableTable createAlias(String alias) {
    return $AppSettingTableTable(attachedDatabase, alias);
  }
}

class AppSettingRow extends DataClass implements Insertable<AppSettingRow> {
  final String key;

  /// `device` (never synced) or `profile` (synced).
  final String scope;
  final String value;
  final int updatedAt;
  const AppSettingRow({
    required this.key,
    required this.scope,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['scope'] = Variable<String>(scope);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  AppSettingTableCompanion toCompanion(bool nullToAbsent) {
    return AppSettingTableCompanion(
      key: Value(key),
      scope: Value(scope),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory AppSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingRow(
      key: serializer.fromJson<String>(json['key']),
      scope: serializer.fromJson<String>(json['scope']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'scope': serializer.toJson<String>(scope),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  AppSettingRow copyWith({
    String? key,
    String? scope,
    String? value,
    int? updatedAt,
  }) => AppSettingRow(
    key: key ?? this.key,
    scope: scope ?? this.scope,
    value: value ?? this.value,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AppSettingRow copyWithCompanion(AppSettingTableCompanion data) {
    return AppSettingRow(
      key: data.key.present ? data.key.value : this.key,
      scope: data.scope.present ? data.scope.value : this.scope,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRow(')
          ..write('key: $key, ')
          ..write('scope: $scope, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, scope, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingRow &&
          other.key == this.key &&
          other.scope == this.scope &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class AppSettingTableCompanion extends UpdateCompanion<AppSettingRow> {
  final Value<String> key;
  final Value<String> scope;
  final Value<String> value;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const AppSettingTableCompanion({
    this.key = const Value.absent(),
    this.scope = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingTableCompanion.insert({
    required String key,
    required String scope,
    required String value,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       scope = Value(scope),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<AppSettingRow> custom({
    Expression<String>? key,
    Expression<String>? scope,
    Expression<String>? value,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (scope != null) 'scope': scope,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingTableCompanion copyWith({
    Value<String>? key,
    Value<String>? scope,
    Value<String>? value,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return AppSettingTableCompanion(
      key: key ?? this.key,
      scope: scope ?? this.scope,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingTableCompanion(')
          ..write('key: $key, ')
          ..write('scope: $scope, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$CentsyDatabase extends GeneratedDatabase {
  _$CentsyDatabase(QueryExecutor e) : super(e);
  $CentsyDatabaseManager get managers => $CentsyDatabaseManager(this);
  late final $CurrencyTableTable currencyTable = $CurrencyTableTable(this);
  late final $ProfileTableTable profileTable = $ProfileTableTable(this);
  late final $AccountTableTable accountTable = $AccountTableTable(this);
  late final $CategoryTableTable categoryTable = $CategoryTableTable(this);
  late final $RecurringTemplateTableTable recurringTemplateTable =
      $RecurringTemplateTableTable(this);
  late final $TransactionTableTable transactionTable = $TransactionTableTable(
    this,
  );
  late final $ReconciliationTableTable reconciliationTable =
      $ReconciliationTableTable(this);
  late final $LedgerEntryTableTable ledgerEntryTable = $LedgerEntryTableTable(
    this,
  );
  late final Trigger accountsCurrencyClassImmutable = Trigger(
    'CREATE TRIGGER accounts_currency_class_immutable BEFORE UPDATE OF currency_code, account_class ON accounts WHEN(NEW.currency_code <> OLD.currency_code OR NEW.account_class <> OLD.account_class)AND EXISTS (SELECT 1 FROM ledger_entries WHERE account_id = OLD.id) BEGIN SELECT RAISE (ABORT, \'account currency/class is immutable once it has entries\');END',
    'accounts_currency_class_immutable',
  );
  late final Trigger ledgerEntriesCurrencyInsert = Trigger(
    'CREATE TRIGGER ledger_entries_currency_insert BEFORE INSERT ON ledger_entries WHEN NEW.account_id IS NOT NULL AND NEW.currency_code <> (SELECT currency_code FROM accounts WHERE id = NEW.account_id) BEGIN SELECT RAISE (ABORT, \'entry currency must match account currency\');END',
    'ledger_entries_currency_insert',
  );
  late final Trigger ledgerEntriesCurrencyUpdate = Trigger(
    'CREATE TRIGGER ledger_entries_currency_update BEFORE UPDATE OF account_id, currency_code ON ledger_entries WHEN NEW.account_id IS NOT NULL AND NEW.currency_code <> (SELECT currency_code FROM accounts WHERE id = NEW.account_id) BEGIN SELECT RAISE (ABORT, \'entry currency must match account currency\');END',
    'ledger_entries_currency_update',
  );
  late final Trigger categoriesParentInsert = Trigger(
    'CREATE TRIGGER categories_parent_insert BEFORE INSERT ON categories WHEN NEW.parent_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM categories AS p WHERE p.id = NEW.parent_id AND p.parent_id IS NULL AND p.system_key IS NULL AND p.kind = NEW.kind AND p.profile_id = NEW.profile_id) BEGIN SELECT RAISE (ABORT, \'invalid parent category\');END',
    'categories_parent_insert',
  );
  late final Trigger categoriesParentUpdate = Trigger(
    'CREATE TRIGGER categories_parent_update BEFORE UPDATE OF parent_id, kind, profile_id ON categories WHEN NEW.parent_id IS NOT NULL AND(NOT EXISTS (SELECT 1 FROM categories AS p WHERE p.id = NEW.parent_id AND p.parent_id IS NULL AND p.system_key IS NULL AND p.kind = NEW.kind AND p.profile_id = NEW.profile_id) OR EXISTS (SELECT 1 FROM categories AS c WHERE c.parent_id = NEW.id))BEGIN SELECT RAISE (ABORT, \'invalid parent category\');END',
    'categories_parent_update',
  );
  late final Trigger categoriesKindImmutable = Trigger(
    'CREATE TRIGGER categories_kind_immutable BEFORE UPDATE OF kind ON categories WHEN NEW.kind <> OLD.kind AND(EXISTS (SELECT 1 FROM categories AS c WHERE c.parent_id = OLD.id) OR EXISTS (SELECT 1 FROM ledger_entries AS e WHERE e.category_id = OLD.id))BEGIN SELECT RAISE (ABORT, \'category kind is immutable once used\');END',
    'categories_kind_immutable',
  );
  late final Trigger categoriesSystemNoDelete = Trigger(
    'CREATE TRIGGER categories_system_no_delete BEFORE DELETE ON categories WHEN OLD.system_key IS NOT NULL BEGIN SELECT RAISE (ABORT, \'system categories cannot be deleted\');END',
    'categories_system_no_delete',
  );
  late final Trigger categoriesSystemNoSoftDelete = Trigger(
    'CREATE TRIGGER categories_system_no_soft_delete BEFORE UPDATE OF deleted_at, system_key ON categories WHEN OLD.system_key IS NOT NULL AND(NEW.deleted_at IS NOT NULL OR NEW.system_key IS NOT OLD.system_key)BEGIN SELECT RAISE (ABORT, \'system categories cannot be deleted or changed\');END',
    'categories_system_no_soft_delete',
  );
  late final Trigger ledgerEntriesCopyCheckInsert = Trigger(
    'CREATE TRIGGER ledger_entries_copy_check_insert BEFORE INSERT ON ledger_entries WHEN NEW.occurred_on IS NOT (SELECT occurred_on FROM transactions WHERE id = NEW.transaction_id) OR NEW.is_live IS NOT (SELECT deleted_at IS NULL FROM transactions WHERE id = NEW.transaction_id) BEGIN SELECT RAISE (ABORT, \'entry date/live flag must match its transaction\');END',
    'ledger_entries_copy_check_insert',
  );
  late final Trigger ledgerEntriesCopyCheckUpdate = Trigger(
    'CREATE TRIGGER ledger_entries_copy_check_update BEFORE UPDATE OF occurred_on, is_live, transaction_id ON ledger_entries WHEN NEW.occurred_on IS NOT (SELECT occurred_on FROM transactions WHERE id = NEW.transaction_id) OR NEW.is_live IS NOT (SELECT deleted_at IS NULL FROM transactions WHERE id = NEW.transaction_id) BEGIN SELECT RAISE (ABORT, \'entry date/live flag must match its transaction\');END',
    'ledger_entries_copy_check_update',
  );
  late final Trigger transactionsPropagateToEntries = Trigger(
    'CREATE TRIGGER transactions_propagate_to_entries AFTER UPDATE OF occurred_on, deleted_at ON transactions BEGIN UPDATE ledger_entries SET occurred_on = NEW.occurred_on, is_live =(NEW.deleted_at IS NULL)WHERE transaction_id = NEW.id;END',
    'transactions_propagate_to_entries',
  );
  late final Index ledgerEntriesLiveAccountBalance = Index(
    'ledger_entries_live_account_balance',
    'CREATE INDEX ledger_entries_live_account_balance ON ledger_entries (account_id, occurred_on, amount_minor) WHERE is_live = 1 AND account_id IS NOT NULL',
  );
  late final Index ledgerEntriesLiveCategoryPeriod = Index(
    'ledger_entries_live_category_period',
    'CREATE INDEX ledger_entries_live_category_period ON ledger_entries (occurred_on, category_id, currency_code, amount_minor) WHERE is_live = 1 AND category_id IS NOT NULL',
  );
  late final $BudgetTableTable budgetTable = $BudgetTableTable(this);
  late final $BudgetLineTableTable budgetLineTable = $BudgetLineTableTable(
    this,
  );
  late final Trigger budgetLinesCategoryInsert = Trigger(
    'CREATE TRIGGER budget_lines_category_insert BEFORE INSERT ON budget_lines WHEN NOT EXISTS (SELECT 1 FROM categories AS c JOIN budgets AS b ON b.id = NEW.budget_id WHERE c.id = NEW.category_id AND c.kind = \'expense\' AND c.system_key IS NULL AND c.profile_id = b.profile_id AND c.deleted_at IS NULL) BEGIN SELECT RAISE (ABORT, \'budget line needs an expense category of the same profile\');END',
    'budget_lines_category_insert',
  );
  late final Trigger budgetLinesCategoryUpdate = Trigger(
    'CREATE TRIGGER budget_lines_category_update BEFORE UPDATE OF category_id, budget_id ON budget_lines WHEN NOT EXISTS (SELECT 1 FROM categories AS c JOIN budgets AS b ON b.id = NEW.budget_id WHERE c.id = NEW.category_id AND c.kind = \'expense\' AND c.system_key IS NULL AND c.profile_id = b.profile_id AND c.deleted_at IS NULL) BEGIN SELECT RAISE (ABORT, \'budget line needs an expense category of the same profile\');END',
    'budget_lines_category_update',
  );
  late final Trigger budgetLinesNoOverlapInsert = Trigger(
    'CREATE TRIGGER budget_lines_no_overlap_insert BEFORE INSERT ON budget_lines WHEN NEW.deleted_at IS NULL AND EXISTS (SELECT 1 FROM budget_lines AS l JOIN categories AS c ON c.id = l.category_id WHERE l.budget_id = NEW.budget_id AND l.deleted_at IS NULL AND l.id <> NEW.id AND(c.parent_id = NEW.category_id OR c.id = (SELECT parent_id FROM categories WHERE id = NEW.category_id))) BEGIN SELECT RAISE (ABORT, \'budget lines must not overlap\');END',
    'budget_lines_no_overlap_insert',
  );
  late final Trigger budgetLinesNoOverlapUpdate = Trigger(
    'CREATE TRIGGER budget_lines_no_overlap_update BEFORE UPDATE OF deleted_at, category_id, budget_id ON budget_lines WHEN NEW.deleted_at IS NULL AND EXISTS (SELECT 1 FROM budget_lines AS l JOIN categories AS c ON c.id = l.category_id WHERE l.budget_id = NEW.budget_id AND l.deleted_at IS NULL AND l.id <> NEW.id AND(c.parent_id = NEW.category_id OR c.id = (SELECT parent_id FROM categories WHERE id = NEW.category_id))) BEGIN SELECT RAISE (ABORT, \'budget lines must not overlap\');END',
    'budget_lines_no_overlap_update',
  );
  late final Trigger budgetsCurrencyImmutable = Trigger(
    'CREATE TRIGGER budgets_currency_immutable BEFORE UPDATE OF currency_code ON budgets WHEN NEW.currency_code <> OLD.currency_code AND EXISTS (SELECT 1 FROM budget_lines WHERE budget_id = OLD.id) BEGIN SELECT RAISE (ABORT, \'budget currency is immutable once it has lines\');END',
    'budgets_currency_immutable',
  );
  late final $GoalTableTable goalTable = $GoalTableTable(this);
  late final Trigger savingsGoalsLinkedAccountInsert = Trigger(
    'CREATE TRIGGER savings_goals_linked_account_insert BEFORE INSERT ON savings_goals WHEN NEW.linked_account_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.linked_account_id AND a.profile_id = NEW.profile_id AND a.account_class = \'asset\' AND a.currency_code = NEW.currency_code AND a.deleted_at IS NULL) BEGIN SELECT RAISE (ABORT, \'goal account must be an asset account in the goal currency\');END',
    'savings_goals_linked_account_insert',
  );
  late final Trigger savingsGoalsLinkedAccountUpdate = Trigger(
    'CREATE TRIGGER savings_goals_linked_account_update BEFORE UPDATE OF linked_account_id, currency_code, profile_id ON savings_goals WHEN NEW.linked_account_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.linked_account_id AND a.profile_id = NEW.profile_id AND a.account_class = \'asset\' AND a.currency_code = NEW.currency_code AND a.deleted_at IS NULL) BEGIN SELECT RAISE (ABORT, \'goal account must be an asset account in the goal currency\');END',
    'savings_goals_linked_account_update',
  );
  late final $GoalAllocationTableTable goalAllocationTable =
      $GoalAllocationTableTable(this);
  late final Trigger savingsGoalsModeCurrencyImmutable = Trigger(
    'CREATE TRIGGER savings_goals_mode_currency_immutable BEFORE UPDATE OF mode, currency_code ON savings_goals WHEN(NEW.mode <> OLD.mode OR NEW.currency_code <> OLD.currency_code)AND EXISTS (SELECT 1 FROM goal_allocations WHERE goal_id = OLD.id) BEGIN SELECT RAISE (ABORT, \'goal mode/currency is immutable once it has allocations\');END',
    'savings_goals_mode_currency_immutable',
  );
  late final Trigger goalAllocationsInsert = Trigger(
    'CREATE TRIGGER goal_allocations_insert BEFORE INSERT ON goal_allocations WHEN (SELECT mode FROM savings_goals WHERE id = NEW.goal_id) IS NOT \'allocations\' OR(NEW.deleted_at IS NULL AND (SELECT COALESCE(SUM(amount_minor), 0) FROM goal_allocations WHERE goal_id = NEW.goal_id AND deleted_at IS NULL) + NEW.amount_minor < 0)BEGIN SELECT RAISE (ABORT, \'goal allocations must stay at or above zero\');END',
    'goal_allocations_insert',
  );
  late final Trigger goalAllocationsUpdate = Trigger(
    'CREATE TRIGGER goal_allocations_update BEFORE UPDATE OF amount_minor, deleted_at, goal_id ON goal_allocations WHEN (SELECT COALESCE(SUM(amount_minor), 0) FROM goal_allocations WHERE goal_id = NEW.goal_id AND deleted_at IS NULL AND id <> NEW.id) +(CASE WHEN NEW.deleted_at IS NULL THEN NEW.amount_minor ELSE 0 END)< 0 BEGIN SELECT RAISE (ABORT, \'goal allocations must stay at or above zero\');END',
    'goal_allocations_update',
  );
  late final Trigger recurringTemplatesRefsInsert = Trigger(
    'CREATE TRIGGER recurring_templates_refs_insert BEFORE INSERT ON recurring_templates WHEN NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.account_id AND a.profile_id = NEW.profile_id AND a.currency_code = NEW.currency_code AND a.deleted_at IS NULL) OR(NEW.to_account_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.to_account_id AND a.profile_id = NEW.profile_id AND a.currency_code = NEW.currency_code AND a.deleted_at IS NULL))OR(NEW.category_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM categories AS c WHERE c.id = NEW.category_id AND c.profile_id = NEW.profile_id AND c.kind = NEW.type AND c.system_key IS NULL AND c.deleted_at IS NULL))BEGIN SELECT RAISE (ABORT, \'recurring template references must match its profile, currency and type\');END',
    'recurring_templates_refs_insert',
  );
  late final Trigger recurringTemplatesRefsUpdate = Trigger(
    'CREATE TRIGGER recurring_templates_refs_update BEFORE UPDATE OF profile_id, type, account_id, to_account_id, category_id, currency_code ON recurring_templates WHEN NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.account_id AND a.profile_id = NEW.profile_id AND a.currency_code = NEW.currency_code AND a.deleted_at IS NULL) OR(NEW.to_account_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.to_account_id AND a.profile_id = NEW.profile_id AND a.currency_code = NEW.currency_code AND a.deleted_at IS NULL))OR(NEW.category_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM categories AS c WHERE c.id = NEW.category_id AND c.profile_id = NEW.profile_id AND c.kind = NEW.type AND c.system_key IS NULL AND c.deleted_at IS NULL))BEGIN SELECT RAISE (ABORT, \'recurring template references must match its profile, currency and type\');END',
    'recurring_templates_refs_update',
  );
  late final Trigger transactionsRecurringInsert = Trigger(
    'CREATE TRIGGER transactions_recurring_insert BEFORE INSERT ON transactions WHEN(NEW.recurring_template_id IS NULL)<>(NEW.recurring_occurrence_key IS NULL)OR(NEW.recurring_template_id IS NOT NULL AND(length(NEW.recurring_occurrence_key) <> 47 OR substr(NEW.recurring_occurrence_key, 1, 37) <> NEW.recurring_template_id || \':\' OR date(substr(NEW.recurring_occurrence_key, 38)) IS NOT substr(NEW.recurring_occurrence_key, 38) OR NOT EXISTS (SELECT 1 FROM recurring_templates AS r WHERE r.id = NEW.recurring_template_id AND r.profile_id = NEW.profile_id)))BEGIN SELECT RAISE (ABORT, \'invalid recurring occurrence\');END',
    'transactions_recurring_insert',
  );
  late final Trigger transactionsRecurringUpdate = Trigger(
    'CREATE TRIGGER transactions_recurring_update BEFORE UPDATE OF recurring_template_id, recurring_occurrence_key, profile_id ON transactions WHEN(NEW.recurring_template_id IS NULL)<>(NEW.recurring_occurrence_key IS NULL)OR(NEW.recurring_template_id IS NOT NULL AND(length(NEW.recurring_occurrence_key) <> 47 OR substr(NEW.recurring_occurrence_key, 1, 37) <> NEW.recurring_template_id || \':\' OR date(substr(NEW.recurring_occurrence_key, 38)) IS NOT substr(NEW.recurring_occurrence_key, 38) OR NOT EXISTS (SELECT 1 FROM recurring_templates AS r WHERE r.id = NEW.recurring_template_id AND r.profile_id = NEW.profile_id)))BEGIN SELECT RAISE (ABORT, \'invalid recurring occurrence\');END',
    'transactions_recurring_update',
  );
  late final $DebtTableTable debtTable = $DebtTableTable(this);
  late final Trigger debtsAccountInsert = Trigger(
    'CREATE TRIGGER debts_account_insert BEFORE INSERT ON debts WHEN NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.account_id AND a.profile_id = NEW.profile_id AND a.deleted_at IS NULL AND a.kind = CASE NEW.direction WHEN \'owed_to_me\' THEN \'receivable\' ELSE \'loan\' END) BEGIN SELECT RAISE (ABORT, \'debt account must be a receivable (owed to me) or a loan (I owe) of the profile\');END',
    'debts_account_insert',
  );
  late final Trigger debtsAccountUpdate = Trigger(
    'CREATE TRIGGER debts_account_update BEFORE UPDATE OF account_id, direction, profile_id ON debts WHEN NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.account_id AND a.profile_id = NEW.profile_id AND a.kind = CASE NEW.direction WHEN \'owed_to_me\' THEN \'receivable\' ELSE \'loan\' END) BEGIN SELECT RAISE (ABORT, \'debt account must be a receivable (owed to me) or a loan (I owe) of the profile\');END',
    'debts_account_update',
  );
  late final Index reconciliationsOneOpen = Index(
    'reconciliations_one_open',
    'CREATE UNIQUE INDEX reconciliations_one_open ON reconciliations (account_id) WHERE status = \'in_progress\' AND deleted_at IS NULL',
  );
  late final Index ledgerEntriesReconciliation = Index(
    'ledger_entries_reconciliation',
    'CREATE INDEX ledger_entries_reconciliation ON ledger_entries (reconciliation_id) WHERE reconciliation_id IS NOT NULL',
  );
  late final Trigger reconciliationsAccountInsert = Trigger(
    'CREATE TRIGGER reconciliations_account_insert BEFORE INSERT ON reconciliations WHEN NOT EXISTS (SELECT 1 FROM accounts AS a WHERE a.id = NEW.account_id AND a.profile_id = NEW.profile_id AND a.deleted_at IS NULL) BEGIN SELECT RAISE (ABORT, \'reconciliation account must be a live account of the profile\');END',
    'reconciliations_account_insert',
  );
  late final Trigger reconciliationsAccountImmutable = Trigger(
    'CREATE TRIGGER reconciliations_account_immutable BEFORE UPDATE OF account_id, profile_id ON reconciliations WHEN NEW.account_id IS NOT OLD.account_id OR NEW.profile_id IS NOT OLD.profile_id BEGIN SELECT RAISE (ABORT, \'reconciliation account cannot change\');END',
    'reconciliations_account_immutable',
  );
  late final Trigger reconciliationsEntriesFirst = Trigger(
    'CREATE TRIGGER reconciliations_entries_first BEFORE UPDATE OF status, deleted_at, statement_on ON reconciliations WHEN(NEW.status <> \'completed\' OR NEW.deleted_at IS NOT NULL OR NEW.statement_on IS NOT OLD.statement_on)AND EXISTS (SELECT 1 FROM ledger_entries AS e WHERE e.reconciliation_id = NEW.id) BEGIN SELECT RAISE (ABORT, \'reconciliation has reconciled entries\');END',
    'reconciliations_entries_first',
  );
  late final Trigger ledgerEntriesReconciliationInsert = Trigger(
    'CREATE TRIGGER ledger_entries_reconciliation_insert BEFORE INSERT ON ledger_entries WHEN NEW.reconciliation_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM reconciliations AS r WHERE r.id = NEW.reconciliation_id AND r.account_id = NEW.account_id AND r.status = \'completed\' AND r.deleted_at IS NULL AND NEW.occurred_on <= r.statement_on) BEGIN SELECT RAISE (ABORT, \'reconciled entry must belong to a completed reconciliation of its account\');END',
    'ledger_entries_reconciliation_insert',
  );
  late final Trigger ledgerEntriesReconciliationUpdate = Trigger(
    'CREATE TRIGGER ledger_entries_reconciliation_update BEFORE UPDATE OF reconciliation_id, account_id ON ledger_entries WHEN NEW.reconciliation_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM reconciliations AS r WHERE r.id = NEW.reconciliation_id AND r.account_id = NEW.account_id AND r.status = \'completed\' AND r.deleted_at IS NULL AND NEW.occurred_on <= r.statement_on) BEGIN SELECT RAISE (ABORT, \'reconciled entry must belong to a completed reconciliation of its account\');END',
    'ledger_entries_reconciliation_update',
  );
  late final $ExchangeRateTableTable exchangeRateTable =
      $ExchangeRateTableTable(this);
  late final Index exchangeRatesPairDay = Index(
    'exchange_rates_pair_day',
    'CREATE UNIQUE INDEX exchange_rates_pair_day ON exchange_rates (profile_id, base_code, quote_code, as_of) WHERE deleted_at IS NULL',
  );
  late final $AttachmentTableTable attachmentTable = $AttachmentTableTable(
    this,
  );
  late final Trigger attachmentsTransactionInsert = Trigger(
    'CREATE TRIGGER attachments_transaction_insert BEFORE INSERT ON attachments WHEN NOT EXISTS (SELECT 1 FROM transactions AS t WHERE t.id = NEW.transaction_id AND t.profile_id = NEW.profile_id AND t.deleted_at IS NULL) BEGIN SELECT RAISE (ABORT, \'attachment must belong to a live transaction of the profile\');END',
    'attachments_transaction_insert',
  );
  late final Trigger attachmentsImmutable = Trigger(
    'CREATE TRIGGER attachments_immutable BEFORE UPDATE OF profile_id, transaction_id, mime_type, size_bytes, sha256 ON attachments WHEN NEW.profile_id IS NOT OLD.profile_id OR NEW.transaction_id IS NOT OLD.transaction_id OR NEW.mime_type IS NOT OLD.mime_type OR NEW.size_bytes IS NOT OLD.size_bytes OR NEW.sha256 IS NOT OLD.sha256 BEGIN SELECT RAISE (ABORT, \'attachment content cannot change\');END',
    'attachments_immutable',
  );
  late final $AttachmentContentTableTable attachmentContentTable =
      $AttachmentContentTableTable(this);
  late final Trigger attachmentContentsInsert = Trigger(
    'CREATE TRIGGER attachment_contents_insert BEFORE INSERT ON attachment_contents WHEN NOT EXISTS (SELECT 1 FROM attachments AS a WHERE a.id = NEW.attachment_id AND a.deleted_at IS NULL AND a.size_bytes = length(NEW.bytes) AND typeof(NEW.bytes) = \'blob\') BEGIN SELECT RAISE (ABORT, \'attachment bytes must match a live attachment\');END',
    'attachment_contents_insert',
  );
  late final Trigger attachmentContentsNoUpdate = Trigger(
    'CREATE TRIGGER attachment_contents_no_update BEFORE UPDATE ON attachment_contents BEGIN SELECT RAISE (ABORT, \'attachment bytes cannot change\');END',
    'attachment_contents_no_update',
  );
  late final $AppSettingTableTable appSettingTable = $AppSettingTableTable(
    this,
  );
  late final Index accountsProfileOrder = Index(
    'accounts_profile_order',
    'CREATE INDEX accounts_profile_order ON accounts (profile_id, is_archived, sort_order)',
  );
  late final Index categoriesProfileKind = Index(
    'categories_profile_kind',
    'CREATE INDEX categories_profile_kind ON categories (profile_id, kind, is_archived)',
  );
  late final Index transactionsProfileDate = Index(
    'transactions_profile_date',
    'CREATE INDEX transactions_profile_date ON transactions (profile_id, occurred_on)',
  );
  late final Index transactionsRefundOf = Index(
    'transactions_refund_of',
    'CREATE INDEX transactions_refund_of ON transactions (refund_of_id)',
  );
  late final Index transactionsRecurringOccurrence = Index(
    'transactions_recurring_occurrence',
    'CREATE UNIQUE INDEX transactions_recurring_occurrence ON transactions (recurring_occurrence_key)',
  );
  late final Index ledgerEntriesAccount = Index(
    'ledger_entries_account',
    'CREATE INDEX ledger_entries_account ON ledger_entries (account_id)',
  );
  late final Index ledgerEntriesCategory = Index(
    'ledger_entries_category',
    'CREATE INDEX ledger_entries_category ON ledger_entries (category_id)',
  );
  late final Index budgetsProfile = Index(
    'budgets_profile',
    'CREATE INDEX budgets_profile ON budgets (profile_id, is_archived)',
  );
  late final Index budgetLinesCategory = Index(
    'budget_lines_category',
    'CREATE INDEX budget_lines_category ON budget_lines (category_id)',
  );
  late final Index savingsGoalsProfile = Index(
    'savings_goals_profile',
    'CREATE INDEX savings_goals_profile ON savings_goals (profile_id, status)',
  );
  late final Index goalAllocationsGoal = Index(
    'goal_allocations_goal',
    'CREATE INDEX goal_allocations_goal ON goal_allocations (goal_id)',
  );
  late final Index recurringTemplatesProfile = Index(
    'recurring_templates_profile',
    'CREATE INDEX recurring_templates_profile ON recurring_templates (profile_id)',
  );
  late final Index debtsProfile = Index(
    'debts_profile',
    'CREATE INDEX debts_profile ON debts (profile_id)',
  );
  late final Index reconciliationsAccount = Index(
    'reconciliations_account',
    'CREATE INDEX reconciliations_account ON reconciliations (account_id)',
  );
  late final Index attachmentsTransaction = Index(
    'attachments_transaction',
    'CREATE INDEX attachments_transaction ON attachments (transaction_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    currencyTable,
    profileTable,
    accountTable,
    categoryTable,
    recurringTemplateTable,
    transactionTable,
    reconciliationTable,
    ledgerEntryTable,
    accountsCurrencyClassImmutable,
    ledgerEntriesCurrencyInsert,
    ledgerEntriesCurrencyUpdate,
    categoriesParentInsert,
    categoriesParentUpdate,
    categoriesKindImmutable,
    categoriesSystemNoDelete,
    categoriesSystemNoSoftDelete,
    ledgerEntriesCopyCheckInsert,
    ledgerEntriesCopyCheckUpdate,
    transactionsPropagateToEntries,
    ledgerEntriesLiveAccountBalance,
    ledgerEntriesLiveCategoryPeriod,
    budgetTable,
    budgetLineTable,
    budgetLinesCategoryInsert,
    budgetLinesCategoryUpdate,
    budgetLinesNoOverlapInsert,
    budgetLinesNoOverlapUpdate,
    budgetsCurrencyImmutable,
    goalTable,
    savingsGoalsLinkedAccountInsert,
    savingsGoalsLinkedAccountUpdate,
    goalAllocationTable,
    savingsGoalsModeCurrencyImmutable,
    goalAllocationsInsert,
    goalAllocationsUpdate,
    recurringTemplatesRefsInsert,
    recurringTemplatesRefsUpdate,
    transactionsRecurringInsert,
    transactionsRecurringUpdate,
    debtTable,
    debtsAccountInsert,
    debtsAccountUpdate,
    reconciliationsOneOpen,
    ledgerEntriesReconciliation,
    reconciliationsAccountInsert,
    reconciliationsAccountImmutable,
    reconciliationsEntriesFirst,
    ledgerEntriesReconciliationInsert,
    ledgerEntriesReconciliationUpdate,
    exchangeRateTable,
    exchangeRatesPairDay,
    attachmentTable,
    attachmentsTransactionInsert,
    attachmentsImmutable,
    attachmentContentTable,
    attachmentContentsInsert,
    attachmentContentsNoUpdate,
    appSettingTable,
    accountsProfileOrder,
    categoriesProfileKind,
    transactionsProfileDate,
    transactionsRefundOf,
    transactionsRecurringOccurrence,
    ledgerEntriesAccount,
    ledgerEntriesCategory,
    budgetsProfile,
    budgetLinesCategory,
    savingsGoalsProfile,
    goalAllocationsGoal,
    recurringTemplatesProfile,
    debtsProfile,
    reconciliationsAccount,
    attachmentsTransaction,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'transactions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ledger_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'accounts',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_entries',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_entries',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_entries',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_entries',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'transactions',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [TableUpdate('ledger_entries', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'budget_lines',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'budget_lines',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'budget_lines',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'budget_lines',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'budgets',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'savings_goals',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'savings_goals',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'savings_goals',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'goal_allocations',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'goal_allocations',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recurring_templates',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'recurring_templates',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'transactions',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'transactions',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'debts',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'debts',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reconciliations',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reconciliations',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reconciliations',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_entries',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_entries',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'attachments',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'attachments',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'attachment_contents',
        limitUpdateKind: UpdateKind.insert,
      ),
      result: [],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'attachment_contents',
        limitUpdateKind: UpdateKind.update,
      ),
      result: [],
    ),
  ]);
}

typedef $$CurrencyTableTableCreateCompanionBuilder =
    CurrencyTableCompanion Function({
      required String code,
      required int exponent,
      required String symbol,
      required String name,
      Value<int> rowid,
    });
typedef $$CurrencyTableTableUpdateCompanionBuilder =
    CurrencyTableCompanion Function({
      Value<String> code,
      Value<int> exponent,
      Value<String> symbol,
      Value<String> name,
      Value<int> rowid,
    });

final class $$CurrencyTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $CurrencyTableTable, CurrencyRow> {
  $$CurrencyTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$ProfileTableTable, List<ProfileRow>>
  _profileTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.profileTable,
    aliasName: 'currencies__code__profiles__base_currency',
  );

  $$ProfileTableTableProcessedTableManager get profileTableRefs {
    final manager = $$ProfileTableTableTableManager($_db, $_db.profileTable)
        .filter(
          (f) => f.baseCurrency.code.sqlEquals($_itemColumn<String>('code')!),
        );

    final cache = $_typedResult.readTableOrNull(_profileTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$AccountTableTable, List<AccountRow>>
  _accountTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.accountTable,
    aliasName: 'currencies__code__accounts__currency_code',
  );

  $$AccountTableTableProcessedTableManager get accountTableRefs {
    final manager = $$AccountTableTableTableManager($_db, $_db.accountTable)
        .filter(
          (f) => f.currencyCode.code.sqlEquals($_itemColumn<String>('code')!),
        );

    final cache = $_typedResult.readTableOrNull(_accountTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $RecurringTemplateTableTable,
    List<RecurringTemplateRow>
  >
  _recurringTemplateTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.recurringTemplateTable,
        aliasName: 'currencies__code__recurring_templates__currency_code',
      );

  $$RecurringTemplateTableTableProcessedTableManager
  get recurringTemplateTableRefs {
    final manager =
        $$RecurringTemplateTableTableTableManager(
          $_db,
          $_db.recurringTemplateTable,
        ).filter(
          (f) => f.currencyCode.code.sqlEquals($_itemColumn<String>('code')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _recurringTemplateTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LedgerEntryTableTable, List<LedgerEntryRow>>
  _ledgerEntryTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerEntryTable,
        aliasName: 'currencies__code__ledger_entries__currency_code',
      );

  $$LedgerEntryTableTableProcessedTableManager get ledgerEntryTableRefs {
    final manager =
        $$LedgerEntryTableTableTableManager($_db, $_db.ledgerEntryTable).filter(
          (f) => f.currencyCode.code.sqlEquals($_itemColumn<String>('code')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _ledgerEntryTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BudgetTableTable, List<BudgetRow>>
  _budgetTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.budgetTable,
    aliasName: 'currencies__code__budgets__currency_code',
  );

  $$BudgetTableTableProcessedTableManager get budgetTableRefs {
    final manager = $$BudgetTableTableTableManager($_db, $_db.budgetTable)
        .filter(
          (f) => f.currencyCode.code.sqlEquals($_itemColumn<String>('code')!),
        );

    final cache = $_typedResult.readTableOrNull(_budgetTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$GoalTableTable, List<GoalRow>>
  _goalTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.goalTable,
    aliasName: 'currencies__code__savings_goals__currency_code',
  );

  $$GoalTableTableProcessedTableManager get goalTableRefs {
    final manager = $$GoalTableTableTableManager($_db, $_db.goalTable).filter(
      (f) => f.currencyCode.code.sqlEquals($_itemColumn<String>('code')!),
    );

    final cache = $_typedResult.readTableOrNull(_goalTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CurrencyTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $CurrencyTableTable> {
  $$CurrencyTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get exponent => $composableBuilder(
    column: $table.exponent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get symbol => $composableBuilder(
    column: $table.symbol,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> profileTableRefs(
    Expression<bool> Function($$ProfileTableTableFilterComposer f) f,
  ) {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.baseCurrency,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> accountTableRefs(
    Expression<bool> Function($$AccountTableTableFilterComposer f) f,
  ) {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> recurringTemplateTableRefs(
    Expression<bool> Function($$RecurringTemplateTableTableFilterComposer f) f,
  ) {
    final $$RecurringTemplateTableTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.code,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.currencyCode,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableFilterComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> ledgerEntryTableRefs(
    Expression<bool> Function($$LedgerEntryTableTableFilterComposer f) f,
  ) {
    final $$LedgerEntryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableFilterComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> budgetTableRefs(
    Expression<bool> Function($$BudgetTableTableFilterComposer f) f,
  ) {
    final $$BudgetTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableFilterComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> goalTableRefs(
    Expression<bool> Function($$GoalTableTableFilterComposer f) f,
  ) {
    final $$GoalTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableFilterComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CurrencyTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $CurrencyTableTable> {
  $$CurrencyTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get exponent => $composableBuilder(
    column: $table.exponent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get symbol => $composableBuilder(
    column: $table.symbol,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CurrencyTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $CurrencyTableTable> {
  $$CurrencyTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<int> get exponent =>
      $composableBuilder(column: $table.exponent, builder: (column) => column);

  GeneratedColumn<String> get symbol =>
      $composableBuilder(column: $table.symbol, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  Expression<T> profileTableRefs<T extends Object>(
    Expression<T> Function($$ProfileTableTableAnnotationComposer a) f,
  ) {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.baseCurrency,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> accountTableRefs<T extends Object>(
    Expression<T> Function($$AccountTableTableAnnotationComposer a) f,
  ) {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> recurringTemplateTableRefs<T extends Object>(
    Expression<T> Function($$RecurringTemplateTableTableAnnotationComposer a) f,
  ) {
    final $$RecurringTemplateTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.code,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.currencyCode,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableAnnotationComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> ledgerEntryTableRefs<T extends Object>(
    Expression<T> Function($$LedgerEntryTableTableAnnotationComposer a) f,
  ) {
    final $$LedgerEntryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> budgetTableRefs<T extends Object>(
    Expression<T> Function($$BudgetTableTableAnnotationComposer a) f,
  ) {
    final $$BudgetTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableAnnotationComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> goalTableRefs<T extends Object>(
    Expression<T> Function($$GoalTableTableAnnotationComposer a) f,
  ) {
    final $$GoalTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.code,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.currencyCode,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableAnnotationComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CurrencyTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $CurrencyTableTable,
          CurrencyRow,
          $$CurrencyTableTableFilterComposer,
          $$CurrencyTableTableOrderingComposer,
          $$CurrencyTableTableAnnotationComposer,
          $$CurrencyTableTableCreateCompanionBuilder,
          $$CurrencyTableTableUpdateCompanionBuilder,
          (CurrencyRow, $$CurrencyTableTableReferences),
          CurrencyRow,
          PrefetchHooks Function({
            bool profileTableRefs,
            bool accountTableRefs,
            bool recurringTemplateTableRefs,
            bool ledgerEntryTableRefs,
            bool budgetTableRefs,
            bool goalTableRefs,
          })
        > {
  $$CurrencyTableTableTableManager(
    _$CentsyDatabase db,
    $CurrencyTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CurrencyTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CurrencyTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CurrencyTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<int> exponent = const Value.absent(),
                Value<String> symbol = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CurrencyTableCompanion(
                code: code,
                exponent: exponent,
                symbol: symbol,
                name: name,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required int exponent,
                required String symbol,
                required String name,
                Value<int> rowid = const Value.absent(),
              }) => CurrencyTableCompanion.insert(
                code: code,
                exponent: exponent,
                symbol: symbol,
                name: name,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CurrencyTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileTableRefs = false,
                accountTableRefs = false,
                recurringTemplateTableRefs = false,
                ledgerEntryTableRefs = false,
                budgetTableRefs = false,
                goalTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (profileTableRefs) db.profileTable,
                    if (accountTableRefs) db.accountTable,
                    if (recurringTemplateTableRefs) db.recurringTemplateTable,
                    if (ledgerEntryTableRefs) db.ledgerEntryTable,
                    if (budgetTableRefs) db.budgetTable,
                    if (goalTableRefs) db.goalTable,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (profileTableRefs)
                        await $_getPrefetchedData<
                          CurrencyRow,
                          $CurrencyTableTable,
                          ProfileRow
                        >(
                          currentTable: table,
                          referencedTable: $$CurrencyTableTableReferences
                              ._profileTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CurrencyTableTableReferences(
                                db,
                                table,
                                p0,
                              ).profileTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.baseCurrency == item.code,
                              ),
                          typedResults: items,
                        ),
                      if (accountTableRefs)
                        await $_getPrefetchedData<
                          CurrencyRow,
                          $CurrencyTableTable,
                          AccountRow
                        >(
                          currentTable: table,
                          referencedTable: $$CurrencyTableTableReferences
                              ._accountTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CurrencyTableTableReferences(
                                db,
                                table,
                                p0,
                              ).accountTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.currencyCode == item.code,
                              ),
                          typedResults: items,
                        ),
                      if (recurringTemplateTableRefs)
                        await $_getPrefetchedData<
                          CurrencyRow,
                          $CurrencyTableTable,
                          RecurringTemplateRow
                        >(
                          currentTable: table,
                          referencedTable: $$CurrencyTableTableReferences
                              ._recurringTemplateTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CurrencyTableTableReferences(
                                db,
                                table,
                                p0,
                              ).recurringTemplateTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.currencyCode == item.code,
                              ),
                          typedResults: items,
                        ),
                      if (ledgerEntryTableRefs)
                        await $_getPrefetchedData<
                          CurrencyRow,
                          $CurrencyTableTable,
                          LedgerEntryRow
                        >(
                          currentTable: table,
                          referencedTable: $$CurrencyTableTableReferences
                              ._ledgerEntryTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CurrencyTableTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerEntryTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.currencyCode == item.code,
                              ),
                          typedResults: items,
                        ),
                      if (budgetTableRefs)
                        await $_getPrefetchedData<
                          CurrencyRow,
                          $CurrencyTableTable,
                          BudgetRow
                        >(
                          currentTable: table,
                          referencedTable: $$CurrencyTableTableReferences
                              ._budgetTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CurrencyTableTableReferences(
                                db,
                                table,
                                p0,
                              ).budgetTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.currencyCode == item.code,
                              ),
                          typedResults: items,
                        ),
                      if (goalTableRefs)
                        await $_getPrefetchedData<
                          CurrencyRow,
                          $CurrencyTableTable,
                          GoalRow
                        >(
                          currentTable: table,
                          referencedTable: $$CurrencyTableTableReferences
                              ._goalTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CurrencyTableTableReferences(
                                db,
                                table,
                                p0,
                              ).goalTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.currencyCode == item.code,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CurrencyTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $CurrencyTableTable,
      CurrencyRow,
      $$CurrencyTableTableFilterComposer,
      $$CurrencyTableTableOrderingComposer,
      $$CurrencyTableTableAnnotationComposer,
      $$CurrencyTableTableCreateCompanionBuilder,
      $$CurrencyTableTableUpdateCompanionBuilder,
      (CurrencyRow, $$CurrencyTableTableReferences),
      CurrencyRow,
      PrefetchHooks Function({
        bool profileTableRefs,
        bool accountTableRefs,
        bool recurringTemplateTableRefs,
        bool ledgerEntryTableRefs,
        bool budgetTableRefs,
        bool goalTableRefs,
      })
    >;
typedef $$ProfileTableTableCreateCompanionBuilder =
    ProfileTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String?> displayName,
      required String baseCurrency,
      Value<String?> remoteUserId,
      Value<bool> cloudEnabled,
      Value<int> rowid,
    });
typedef $$ProfileTableTableUpdateCompanionBuilder =
    ProfileTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String?> displayName,
      Value<String> baseCurrency,
      Value<String?> remoteUserId,
      Value<bool> cloudEnabled,
      Value<int> rowid,
    });

final class $$ProfileTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $ProfileTableTable, ProfileRow> {
  $$ProfileTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CurrencyTableTable _baseCurrencyTable(_$CentsyDatabase db) =>
      db.currencyTable.createAlias('profiles__base_currency__currencies__code');

  $$CurrencyTableTableProcessedTableManager get baseCurrency {
    final $_column = $_itemColumn<String>('base_currency')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_baseCurrencyTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AccountTableTable, List<AccountRow>>
  _accountTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.accountTable,
    aliasName: 'profiles__id__accounts__profile_id',
  );

  $$AccountTableTableProcessedTableManager get accountTableRefs {
    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_accountTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CategoryTableTable, List<CategoryRow>>
  _categoryTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.categoryTable,
    aliasName: 'profiles__id__categories__profile_id',
  );

  $$CategoryTableTableProcessedTableManager get categoryTableRefs {
    final manager = $$CategoryTableTableTableManager(
      $_db,
      $_db.categoryTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_categoryTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $RecurringTemplateTableTable,
    List<RecurringTemplateRow>
  >
  _recurringTemplateTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.recurringTemplateTable,
        aliasName: 'profiles__id__recurring_templates__profile_id',
      );

  $$RecurringTemplateTableTableProcessedTableManager
  get recurringTemplateTableRefs {
    final manager = $$RecurringTemplateTableTableTableManager(
      $_db,
      $_db.recurringTemplateTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _recurringTemplateTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransactionTableTable, List<TransactionRow>>
  _transactionTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.transactionTable,
        aliasName: 'profiles__id__transactions__profile_id',
      );

  $$TransactionTableTableProcessedTableManager get transactionTableRefs {
    final manager = $$TransactionTableTableTableManager(
      $_db,
      $_db.transactionTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _transactionTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ReconciliationTableTable, List<ReconciliationRow>>
  _reconciliationTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.reconciliationTable,
        aliasName: 'profiles__id__reconciliations__profile_id',
      );

  $$ReconciliationTableTableProcessedTableManager get reconciliationTableRefs {
    final manager = $$ReconciliationTableTableTableManager(
      $_db,
      $_db.reconciliationTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _reconciliationTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BudgetTableTable, List<BudgetRow>>
  _budgetTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.budgetTable,
    aliasName: 'profiles__id__budgets__profile_id',
  );

  $$BudgetTableTableProcessedTableManager get budgetTableRefs {
    final manager = $$BudgetTableTableTableManager(
      $_db,
      $_db.budgetTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_budgetTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$GoalTableTable, List<GoalRow>>
  _goalTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.goalTable,
    aliasName: 'profiles__id__savings_goals__profile_id',
  );

  $$GoalTableTableProcessedTableManager get goalTableRefs {
    final manager = $$GoalTableTableTableManager(
      $_db,
      $_db.goalTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_goalTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DebtTableTable, List<DebtRow>>
  _debtTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.debtTable,
    aliasName: 'profiles__id__debts__profile_id',
  );

  $$DebtTableTableProcessedTableManager get debtTableRefs {
    final manager = $$DebtTableTableTableManager(
      $_db,
      $_db.debtTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_debtTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExchangeRateTableTable, List<ExchangeRateRow>>
  _exchangeRateTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.exchangeRateTable,
        aliasName: 'profiles__id__exchange_rates__profile_id',
      );

  $$ExchangeRateTableTableProcessedTableManager get exchangeRateTableRefs {
    final manager = $$ExchangeRateTableTableTableManager(
      $_db,
      $_db.exchangeRateTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _exchangeRateTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$AttachmentTableTable, List<AttachmentRow>>
  _attachmentTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.attachmentTable,
        aliasName: 'profiles__id__attachments__profile_id',
      );

  $$AttachmentTableTableProcessedTableManager get attachmentTableRefs {
    final manager = $$AttachmentTableTableTableManager(
      $_db,
      $_db.attachmentTable,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _attachmentTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ProfileTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $ProfileTableTable> {
  $$ProfileTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteUserId => $composableBuilder(
    column: $table.remoteUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get cloudEnabled => $composableBuilder(
    column: $table.cloudEnabled,
    builder: (column) => ColumnFilters(column),
  );

  $$CurrencyTableTableFilterComposer get baseCurrency {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baseCurrency,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> accountTableRefs(
    Expression<bool> Function($$AccountTableTableFilterComposer f) f,
  ) {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> categoryTableRefs(
    Expression<bool> Function($$CategoryTableTableFilterComposer f) f,
  ) {
    final $$CategoryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableFilterComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> recurringTemplateTableRefs(
    Expression<bool> Function($$RecurringTemplateTableTableFilterComposer f) f,
  ) {
    final $$RecurringTemplateTableTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableFilterComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> transactionTableRefs(
    Expression<bool> Function($$TransactionTableTableFilterComposer f) f,
  ) {
    final $$TransactionTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableFilterComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> reconciliationTableRefs(
    Expression<bool> Function($$ReconciliationTableTableFilterComposer f) f,
  ) {
    final $$ReconciliationTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reconciliationTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReconciliationTableTableFilterComposer(
            $db: $db,
            $table: $db.reconciliationTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> budgetTableRefs(
    Expression<bool> Function($$BudgetTableTableFilterComposer f) f,
  ) {
    final $$BudgetTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableFilterComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> goalTableRefs(
    Expression<bool> Function($$GoalTableTableFilterComposer f) f,
  ) {
    final $$GoalTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableFilterComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> debtTableRefs(
    Expression<bool> Function($$DebtTableTableFilterComposer f) f,
  ) {
    final $$DebtTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.debtTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DebtTableTableFilterComposer(
            $db: $db,
            $table: $db.debtTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> exchangeRateTableRefs(
    Expression<bool> Function($$ExchangeRateTableTableFilterComposer f) f,
  ) {
    final $$ExchangeRateTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exchangeRateTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExchangeRateTableTableFilterComposer(
            $db: $db,
            $table: $db.exchangeRateTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> attachmentTableRefs(
    Expression<bool> Function($$AttachmentTableTableFilterComposer f) f,
  ) {
    final $$AttachmentTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableFilterComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProfileTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $ProfileTableTable> {
  $$ProfileTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteUserId => $composableBuilder(
    column: $table.remoteUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get cloudEnabled => $composableBuilder(
    column: $table.cloudEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  $$CurrencyTableTableOrderingComposer get baseCurrency {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baseCurrency,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProfileTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $ProfileTableTable> {
  $$ProfileTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteUserId => $composableBuilder(
    column: $table.remoteUserId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get cloudEnabled => $composableBuilder(
    column: $table.cloudEnabled,
    builder: (column) => column,
  );

  $$CurrencyTableTableAnnotationComposer get baseCurrency {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baseCurrency,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> accountTableRefs<T extends Object>(
    Expression<T> Function($$AccountTableTableAnnotationComposer a) f,
  ) {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> categoryTableRefs<T extends Object>(
    Expression<T> Function($$CategoryTableTableAnnotationComposer a) f,
  ) {
    final $$CategoryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> recurringTemplateTableRefs<T extends Object>(
    Expression<T> Function($$RecurringTemplateTableTableAnnotationComposer a) f,
  ) {
    final $$RecurringTemplateTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableAnnotationComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> transactionTableRefs<T extends Object>(
    Expression<T> Function($$TransactionTableTableAnnotationComposer a) f,
  ) {
    final $$TransactionTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableAnnotationComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> reconciliationTableRefs<T extends Object>(
    Expression<T> Function($$ReconciliationTableTableAnnotationComposer a) f,
  ) {
    final $$ReconciliationTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.reconciliationTable,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReconciliationTableTableAnnotationComposer(
                $db: $db,
                $table: $db.reconciliationTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> budgetTableRefs<T extends Object>(
    Expression<T> Function($$BudgetTableTableAnnotationComposer a) f,
  ) {
    final $$BudgetTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableAnnotationComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> goalTableRefs<T extends Object>(
    Expression<T> Function($$GoalTableTableAnnotationComposer a) f,
  ) {
    final $$GoalTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableAnnotationComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> debtTableRefs<T extends Object>(
    Expression<T> Function($$DebtTableTableAnnotationComposer a) f,
  ) {
    final $$DebtTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.debtTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DebtTableTableAnnotationComposer(
            $db: $db,
            $table: $db.debtTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> exchangeRateTableRefs<T extends Object>(
    Expression<T> Function($$ExchangeRateTableTableAnnotationComposer a) f,
  ) {
    final $$ExchangeRateTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.exchangeRateTable,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ExchangeRateTableTableAnnotationComposer(
                $db: $db,
                $table: $db.exchangeRateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> attachmentTableRefs<T extends Object>(
    Expression<T> Function($$AttachmentTableTableAnnotationComposer a) f,
  ) {
    final $$AttachmentTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableAnnotationComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProfileTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $ProfileTableTable,
          ProfileRow,
          $$ProfileTableTableFilterComposer,
          $$ProfileTableTableOrderingComposer,
          $$ProfileTableTableAnnotationComposer,
          $$ProfileTableTableCreateCompanionBuilder,
          $$ProfileTableTableUpdateCompanionBuilder,
          (ProfileRow, $$ProfileTableTableReferences),
          ProfileRow,
          PrefetchHooks Function({
            bool baseCurrency,
            bool accountTableRefs,
            bool categoryTableRefs,
            bool recurringTemplateTableRefs,
            bool transactionTableRefs,
            bool reconciliationTableRefs,
            bool budgetTableRefs,
            bool goalTableRefs,
            bool debtTableRefs,
            bool exchangeRateTableRefs,
            bool attachmentTableRefs,
          })
        > {
  $$ProfileTableTableTableManager(_$CentsyDatabase db, $ProfileTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfileTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfileTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfileTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<String> baseCurrency = const Value.absent(),
                Value<String?> remoteUserId = const Value.absent(),
                Value<bool> cloudEnabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                displayName: displayName,
                baseCurrency: baseCurrency,
                remoteUserId: remoteUserId,
                cloudEnabled: cloudEnabled,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                required String baseCurrency,
                Value<String?> remoteUserId = const Value.absent(),
                Value<bool> cloudEnabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                displayName: displayName,
                baseCurrency: baseCurrency,
                remoteUserId: remoteUserId,
                cloudEnabled: cloudEnabled,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ProfileTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                baseCurrency = false,
                accountTableRefs = false,
                categoryTableRefs = false,
                recurringTemplateTableRefs = false,
                transactionTableRefs = false,
                reconciliationTableRefs = false,
                budgetTableRefs = false,
                goalTableRefs = false,
                debtTableRefs = false,
                exchangeRateTableRefs = false,
                attachmentTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (accountTableRefs) db.accountTable,
                    if (categoryTableRefs) db.categoryTable,
                    if (recurringTemplateTableRefs) db.recurringTemplateTable,
                    if (transactionTableRefs) db.transactionTable,
                    if (reconciliationTableRefs) db.reconciliationTable,
                    if (budgetTableRefs) db.budgetTable,
                    if (goalTableRefs) db.goalTable,
                    if (debtTableRefs) db.debtTable,
                    if (exchangeRateTableRefs) db.exchangeRateTable,
                    if (attachmentTableRefs) db.attachmentTable,
                  ],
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
                        if (baseCurrency) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.baseCurrency,
                                    referencedTable:
                                        $$ProfileTableTableReferences
                                            ._baseCurrencyTable(db),
                                    referencedColumn:
                                        $$ProfileTableTableReferences
                                            ._baseCurrencyTable(db)
                                            .code,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (accountTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          AccountRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._accountTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).accountTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (categoryTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          CategoryRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._categoryTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).categoryTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (recurringTemplateTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          RecurringTemplateRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._recurringTemplateTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).recurringTemplateTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (transactionTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          TransactionRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._transactionTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (reconciliationTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          ReconciliationRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._reconciliationTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).reconciliationTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (budgetTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          BudgetRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._budgetTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).budgetTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (goalTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          GoalRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._goalTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).goalTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (debtTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          DebtRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._debtTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).debtTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (exchangeRateTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          ExchangeRateRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._exchangeRateTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).exchangeRateTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (attachmentTableRefs)
                        await $_getPrefetchedData<
                          ProfileRow,
                          $ProfileTableTable,
                          AttachmentRow
                        >(
                          currentTable: table,
                          referencedTable: $$ProfileTableTableReferences
                              ._attachmentTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProfileTableTableReferences(
                                db,
                                table,
                                p0,
                              ).attachmentTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.profileId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ProfileTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $ProfileTableTable,
      ProfileRow,
      $$ProfileTableTableFilterComposer,
      $$ProfileTableTableOrderingComposer,
      $$ProfileTableTableAnnotationComposer,
      $$ProfileTableTableCreateCompanionBuilder,
      $$ProfileTableTableUpdateCompanionBuilder,
      (ProfileRow, $$ProfileTableTableReferences),
      ProfileRow,
      PrefetchHooks Function({
        bool baseCurrency,
        bool accountTableRefs,
        bool categoryTableRefs,
        bool recurringTemplateTableRefs,
        bool transactionTableRefs,
        bool reconciliationTableRefs,
        bool budgetTableRefs,
        bool goalTableRefs,
        bool debtTableRefs,
        bool exchangeRateTableRefs,
        bool attachmentTableRefs,
      })
    >;
typedef $$AccountTableTableCreateCompanionBuilder =
    AccountTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String name,
      required AccountKind kind,
      required AccountClass accountClass,
      required String currencyCode,
      Value<String?> institution,
      Value<String?> icon,
      Value<int?> color,
      Value<int> sortOrder,
      Value<String?> notes,
      Value<bool> includeInNetWorth,
      Value<bool> isSpendable,
      Value<bool> isArchived,
      Value<int?> creditLimitMinor,
      Value<int?> statementDay,
      Value<int?> dueDay,
      Value<int?> dueReminderDays,
      Value<int> rowid,
    });
typedef $$AccountTableTableUpdateCompanionBuilder =
    AccountTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> name,
      Value<AccountKind> kind,
      Value<AccountClass> accountClass,
      Value<String> currencyCode,
      Value<String?> institution,
      Value<String?> icon,
      Value<int?> color,
      Value<int> sortOrder,
      Value<String?> notes,
      Value<bool> includeInNetWorth,
      Value<bool> isSpendable,
      Value<bool> isArchived,
      Value<int?> creditLimitMinor,
      Value<int?> statementDay,
      Value<int?> dueDay,
      Value<int?> dueReminderDays,
      Value<int> rowid,
    });

final class $$AccountTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $AccountTableTable, AccountRow> {
  $$AccountTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('accounts__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _currencyCodeTable(_$CentsyDatabase db) =>
      db.currencyTable.createAlias('accounts__currency_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get currencyCode {
    final $_column = $_itemColumn<String>('currency_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_currencyCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ReconciliationTableTable, List<ReconciliationRow>>
  _reconciliationTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.reconciliationTable,
        aliasName: 'accounts__id__reconciliations__account_id',
      );

  $$ReconciliationTableTableProcessedTableManager get reconciliationTableRefs {
    final manager = $$ReconciliationTableTableTableManager(
      $_db,
      $_db.reconciliationTable,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _reconciliationTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LedgerEntryTableTable, List<LedgerEntryRow>>
  _ledgerEntryTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerEntryTable,
        aliasName: 'accounts__id__ledger_entries__account_id',
      );

  $$LedgerEntryTableTableProcessedTableManager get ledgerEntryTableRefs {
    final manager = $$LedgerEntryTableTableTableManager(
      $_db,
      $_db.ledgerEntryTable,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _ledgerEntryTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$GoalTableTable, List<GoalRow>>
  _goalTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.goalTable,
    aliasName: 'accounts__id__savings_goals__linked_account_id',
  );

  $$GoalTableTableProcessedTableManager get goalTableRefs {
    final manager = $$GoalTableTableTableManager($_db, $_db.goalTable).filter(
      (f) => f.linkedAccountId.id.sqlEquals($_itemColumn<String>('id')!),
    );

    final cache = $_typedResult.readTableOrNull(_goalTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DebtTableTable, List<DebtRow>>
  _debtTableRefsTable(_$CentsyDatabase db) => MultiTypedResultKey.fromTable(
    db.debtTable,
    aliasName: 'accounts__id__debts__account_id',
  );

  $$DebtTableTableProcessedTableManager get debtTableRefs {
    final manager = $$DebtTableTableTableManager(
      $_db,
      $_db.debtTable,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_debtTableRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AccountTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $AccountTableTable> {
  $$AccountTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<AccountKind, AccountKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<AccountClass, AccountClass, String>
  get accountClass => $composableBuilder(
    column: $table.accountClass,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get institution => $composableBuilder(
    column: $table.institution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get includeInNetWorth => $composableBuilder(
    column: $table.includeInNetWorth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSpendable => $composableBuilder(
    column: $table.isSpendable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get creditLimitMinor => $composableBuilder(
    column: $table.creditLimitMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get statementDay => $composableBuilder(
    column: $table.statementDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dueDay => $composableBuilder(
    column: $table.dueDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dueReminderDays => $composableBuilder(
    column: $table.dueReminderDays,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get currencyCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> reconciliationTableRefs(
    Expression<bool> Function($$ReconciliationTableTableFilterComposer f) f,
  ) {
    final $$ReconciliationTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reconciliationTable,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReconciliationTableTableFilterComposer(
            $db: $db,
            $table: $db.reconciliationTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> ledgerEntryTableRefs(
    Expression<bool> Function($$LedgerEntryTableTableFilterComposer f) f,
  ) {
    final $$LedgerEntryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableFilterComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> goalTableRefs(
    Expression<bool> Function($$GoalTableTableFilterComposer f) f,
  ) {
    final $$GoalTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.linkedAccountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableFilterComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> debtTableRefs(
    Expression<bool> Function($$DebtTableTableFilterComposer f) f,
  ) {
    final $$DebtTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.debtTable,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DebtTableTableFilterComposer(
            $db: $db,
            $table: $db.debtTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AccountTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $AccountTableTable> {
  $$AccountTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountClass => $composableBuilder(
    column: $table.accountClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get institution => $composableBuilder(
    column: $table.institution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get includeInNetWorth => $composableBuilder(
    column: $table.includeInNetWorth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSpendable => $composableBuilder(
    column: $table.isSpendable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get creditLimitMinor => $composableBuilder(
    column: $table.creditLimitMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get statementDay => $composableBuilder(
    column: $table.statementDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dueDay => $composableBuilder(
    column: $table.dueDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dueReminderDays => $composableBuilder(
    column: $table.dueReminderDays,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get currencyCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AccountTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $AccountTableTable> {
  $$AccountTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AccountKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AccountClass, String> get accountClass =>
      $composableBuilder(
        column: $table.accountClass,
        builder: (column) => column,
      );

  GeneratedColumn<String> get institution => $composableBuilder(
    column: $table.institution,
    builder: (column) => column,
  );

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<bool> get includeInNetWorth => $composableBuilder(
    column: $table.includeInNetWorth,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSpendable => $composableBuilder(
    column: $table.isSpendable,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get creditLimitMinor => $composableBuilder(
    column: $table.creditLimitMinor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get statementDay => $composableBuilder(
    column: $table.statementDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => column);

  GeneratedColumn<int> get dueReminderDays => $composableBuilder(
    column: $table.dueReminderDays,
    builder: (column) => column,
  );

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get currencyCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> reconciliationTableRefs<T extends Object>(
    Expression<T> Function($$ReconciliationTableTableAnnotationComposer a) f,
  ) {
    final $$ReconciliationTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.reconciliationTable,
          getReferencedColumn: (t) => t.accountId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReconciliationTableTableAnnotationComposer(
                $db: $db,
                $table: $db.reconciliationTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> ledgerEntryTableRefs<T extends Object>(
    Expression<T> Function($$LedgerEntryTableTableAnnotationComposer a) f,
  ) {
    final $$LedgerEntryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> goalTableRefs<T extends Object>(
    Expression<T> Function($$GoalTableTableAnnotationComposer a) f,
  ) {
    final $$GoalTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.linkedAccountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableAnnotationComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> debtTableRefs<T extends Object>(
    Expression<T> Function($$DebtTableTableAnnotationComposer a) f,
  ) {
    final $$DebtTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.debtTable,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DebtTableTableAnnotationComposer(
            $db: $db,
            $table: $db.debtTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AccountTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $AccountTableTable,
          AccountRow,
          $$AccountTableTableFilterComposer,
          $$AccountTableTableOrderingComposer,
          $$AccountTableTableAnnotationComposer,
          $$AccountTableTableCreateCompanionBuilder,
          $$AccountTableTableUpdateCompanionBuilder,
          (AccountRow, $$AccountTableTableReferences),
          AccountRow,
          PrefetchHooks Function({
            bool profileId,
            bool currencyCode,
            bool reconciliationTableRefs,
            bool ledgerEntryTableRefs,
            bool goalTableRefs,
            bool debtTableRefs,
          })
        > {
  $$AccountTableTableTableManager(_$CentsyDatabase db, $AccountTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<AccountKind> kind = const Value.absent(),
                Value<AccountClass> accountClass = const Value.absent(),
                Value<String> currencyCode = const Value.absent(),
                Value<String?> institution = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> includeInNetWorth = const Value.absent(),
                Value<bool> isSpendable = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int?> creditLimitMinor = const Value.absent(),
                Value<int?> statementDay = const Value.absent(),
                Value<int?> dueDay = const Value.absent(),
                Value<int?> dueReminderDays = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                kind: kind,
                accountClass: accountClass,
                currencyCode: currencyCode,
                institution: institution,
                icon: icon,
                color: color,
                sortOrder: sortOrder,
                notes: notes,
                includeInNetWorth: includeInNetWorth,
                isSpendable: isSpendable,
                isArchived: isArchived,
                creditLimitMinor: creditLimitMinor,
                statementDay: statementDay,
                dueDay: dueDay,
                dueReminderDays: dueReminderDays,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String name,
                required AccountKind kind,
                required AccountClass accountClass,
                required String currencyCode,
                Value<String?> institution = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<bool> includeInNetWorth = const Value.absent(),
                Value<bool> isSpendable = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int?> creditLimitMinor = const Value.absent(),
                Value<int?> statementDay = const Value.absent(),
                Value<int?> dueDay = const Value.absent(),
                Value<int?> dueReminderDays = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                kind: kind,
                accountClass: accountClass,
                currencyCode: currencyCode,
                institution: institution,
                icon: icon,
                color: color,
                sortOrder: sortOrder,
                notes: notes,
                includeInNetWorth: includeInNetWorth,
                isSpendable: isSpendable,
                isArchived: isArchived,
                creditLimitMinor: creditLimitMinor,
                statementDay: statementDay,
                dueDay: dueDay,
                dueReminderDays: dueReminderDays,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AccountTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                currencyCode = false,
                reconciliationTableRefs = false,
                ledgerEntryTableRefs = false,
                goalTableRefs = false,
                debtTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (reconciliationTableRefs) db.reconciliationTable,
                    if (ledgerEntryTableRefs) db.ledgerEntryTable,
                    if (goalTableRefs) db.goalTable,
                    if (debtTableRefs) db.debtTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$AccountTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$AccountTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (currencyCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.currencyCode,
                                    referencedTable:
                                        $$AccountTableTableReferences
                                            ._currencyCodeTable(db),
                                    referencedColumn:
                                        $$AccountTableTableReferences
                                            ._currencyCodeTable(db)
                                            .code,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (reconciliationTableRefs)
                        await $_getPrefetchedData<
                          AccountRow,
                          $AccountTableTable,
                          ReconciliationRow
                        >(
                          currentTable: table,
                          referencedTable: $$AccountTableTableReferences
                              ._reconciliationTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountTableTableReferences(
                                db,
                                table,
                                p0,
                              ).reconciliationTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.accountId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (ledgerEntryTableRefs)
                        await $_getPrefetchedData<
                          AccountRow,
                          $AccountTableTable,
                          LedgerEntryRow
                        >(
                          currentTable: table,
                          referencedTable: $$AccountTableTableReferences
                              ._ledgerEntryTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountTableTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerEntryTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.accountId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (goalTableRefs)
                        await $_getPrefetchedData<
                          AccountRow,
                          $AccountTableTable,
                          GoalRow
                        >(
                          currentTable: table,
                          referencedTable: $$AccountTableTableReferences
                              ._goalTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountTableTableReferences(
                                db,
                                table,
                                p0,
                              ).goalTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.linkedAccountId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (debtTableRefs)
                        await $_getPrefetchedData<
                          AccountRow,
                          $AccountTableTable,
                          DebtRow
                        >(
                          currentTable: table,
                          referencedTable: $$AccountTableTableReferences
                              ._debtTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountTableTableReferences(
                                db,
                                table,
                                p0,
                              ).debtTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.accountId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$AccountTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $AccountTableTable,
      AccountRow,
      $$AccountTableTableFilterComposer,
      $$AccountTableTableOrderingComposer,
      $$AccountTableTableAnnotationComposer,
      $$AccountTableTableCreateCompanionBuilder,
      $$AccountTableTableUpdateCompanionBuilder,
      (AccountRow, $$AccountTableTableReferences),
      AccountRow,
      PrefetchHooks Function({
        bool profileId,
        bool currencyCode,
        bool reconciliationTableRefs,
        bool ledgerEntryTableRefs,
        bool goalTableRefs,
        bool debtTableRefs,
      })
    >;
typedef $$CategoryTableTableCreateCompanionBuilder =
    CategoryTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      Value<String?> parentId,
      required String name,
      required CategoryKind kind,
      Value<SystemCategoryKey?> systemKey,
      Value<String?> icon,
      Value<int?> color,
      Value<bool> isArchived,
      Value<int> sortOrder,
      Value<int> rowid,
    });
typedef $$CategoryTableTableUpdateCompanionBuilder =
    CategoryTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String?> parentId,
      Value<String> name,
      Value<CategoryKind> kind,
      Value<SystemCategoryKey?> systemKey,
      Value<String?> icon,
      Value<int?> color,
      Value<bool> isArchived,
      Value<int> sortOrder,
      Value<int> rowid,
    });

final class $$CategoryTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $CategoryTableTable, CategoryRow> {
  $$CategoryTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('categories__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoryTableTable _parentIdTable(_$CentsyDatabase db) =>
      db.categoryTable.createAlias('categories__parent_id__categories__id');

  $$CategoryTableTableProcessedTableManager? get parentId {
    final $_column = $_itemColumn<String>('parent_id');
    if ($_column == null) return null;
    final manager = $$CategoryTableTableTableManager(
      $_db,
      $_db.categoryTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_parentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $RecurringTemplateTableTable,
    List<RecurringTemplateRow>
  >
  _recurringTemplateTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.recurringTemplateTable,
        aliasName: 'categories__id__recurring_templates__category_id',
      );

  $$RecurringTemplateTableTableProcessedTableManager
  get recurringTemplateTableRefs {
    final manager = $$RecurringTemplateTableTableTableManager(
      $_db,
      $_db.recurringTemplateTable,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _recurringTemplateTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LedgerEntryTableTable, List<LedgerEntryRow>>
  _ledgerEntryTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerEntryTable,
        aliasName: 'categories__id__ledger_entries__category_id',
      );

  $$LedgerEntryTableTableProcessedTableManager get ledgerEntryTableRefs {
    final manager = $$LedgerEntryTableTableTableManager(
      $_db,
      $_db.ledgerEntryTable,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _ledgerEntryTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BudgetLineTableTable, List<BudgetLineRow>>
  _budgetLineTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.budgetLineTable,
        aliasName: 'categories__id__budget_lines__category_id',
      );

  $$BudgetLineTableTableProcessedTableManager get budgetLineTableRefs {
    final manager = $$BudgetLineTableTableTableManager(
      $_db,
      $_db.budgetLineTable,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _budgetLineTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoryTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $CategoryTableTable> {
  $$CategoryTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<CategoryKind, CategoryKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<SystemCategoryKey?, SystemCategoryKey, String>
  get systemKey => $composableBuilder(
    column: $table.systemKey,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableFilterComposer get parentId {
    final $$CategoryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableFilterComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> recurringTemplateTableRefs(
    Expression<bool> Function($$RecurringTemplateTableTableFilterComposer f) f,
  ) {
    final $$RecurringTemplateTableTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.categoryId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableFilterComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> ledgerEntryTableRefs(
    Expression<bool> Function($$LedgerEntryTableTableFilterComposer f) f,
  ) {
    final $$LedgerEntryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableFilterComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> budgetLineTableRefs(
    Expression<bool> Function($$BudgetLineTableTableFilterComposer f) f,
  ) {
    final $$BudgetLineTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.budgetLineTable,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetLineTableTableFilterComposer(
            $db: $db,
            $table: $db.budgetLineTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoryTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $CategoryTableTable> {
  $$CategoryTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get systemKey => $composableBuilder(
    column: $table.systemKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableOrderingComposer get parentId {
    final $$CategoryTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableOrderingComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CategoryTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $CategoryTableTable> {
  $$CategoryTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<CategoryKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumnWithTypeConverter<SystemCategoryKey?, String> get systemKey =>
      $composableBuilder(column: $table.systemKey, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableAnnotationComposer get parentId {
    final $$CategoryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> recurringTemplateTableRefs<T extends Object>(
    Expression<T> Function($$RecurringTemplateTableTableAnnotationComposer a) f,
  ) {
    final $$RecurringTemplateTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.categoryId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableAnnotationComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> ledgerEntryTableRefs<T extends Object>(
    Expression<T> Function($$LedgerEntryTableTableAnnotationComposer a) f,
  ) {
    final $$LedgerEntryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> budgetLineTableRefs<T extends Object>(
    Expression<T> Function($$BudgetLineTableTableAnnotationComposer a) f,
  ) {
    final $$BudgetLineTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.budgetLineTable,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetLineTableTableAnnotationComposer(
            $db: $db,
            $table: $db.budgetLineTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoryTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $CategoryTableTable,
          CategoryRow,
          $$CategoryTableTableFilterComposer,
          $$CategoryTableTableOrderingComposer,
          $$CategoryTableTableAnnotationComposer,
          $$CategoryTableTableCreateCompanionBuilder,
          $$CategoryTableTableUpdateCompanionBuilder,
          (CategoryRow, $$CategoryTableTableReferences),
          CategoryRow,
          PrefetchHooks Function({
            bool profileId,
            bool parentId,
            bool recurringTemplateTableRefs,
            bool ledgerEntryTableRefs,
            bool budgetLineTableRefs,
          })
        > {
  $$CategoryTableTableTableManager(
    _$CentsyDatabase db,
    $CategoryTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<CategoryKind> kind = const Value.absent(),
                Value<SystemCategoryKey?> systemKey = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                parentId: parentId,
                name: name,
                kind: kind,
                systemKey: systemKey,
                icon: icon,
                color: color,
                isArchived: isArchived,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                Value<String?> parentId = const Value.absent(),
                required String name,
                required CategoryKind kind,
                Value<SystemCategoryKey?> systemKey = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                parentId: parentId,
                name: name,
                kind: kind,
                systemKey: systemKey,
                icon: icon,
                color: color,
                isArchived: isArchived,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CategoryTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                parentId = false,
                recurringTemplateTableRefs = false,
                ledgerEntryTableRefs = false,
                budgetLineTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (recurringTemplateTableRefs) db.recurringTemplateTable,
                    if (ledgerEntryTableRefs) db.ledgerEntryTable,
                    if (budgetLineTableRefs) db.budgetLineTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$CategoryTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$CategoryTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (parentId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.parentId,
                                    referencedTable:
                                        $$CategoryTableTableReferences
                                            ._parentIdTable(db),
                                    referencedColumn:
                                        $$CategoryTableTableReferences
                                            ._parentIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (recurringTemplateTableRefs)
                        await $_getPrefetchedData<
                          CategoryRow,
                          $CategoryTableTable,
                          RecurringTemplateRow
                        >(
                          currentTable: table,
                          referencedTable: $$CategoryTableTableReferences
                              ._recurringTemplateTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategoryTableTableReferences(
                                db,
                                table,
                                p0,
                              ).recurringTemplateTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.categoryId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (ledgerEntryTableRefs)
                        await $_getPrefetchedData<
                          CategoryRow,
                          $CategoryTableTable,
                          LedgerEntryRow
                        >(
                          currentTable: table,
                          referencedTable: $$CategoryTableTableReferences
                              ._ledgerEntryTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategoryTableTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerEntryTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.categoryId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (budgetLineTableRefs)
                        await $_getPrefetchedData<
                          CategoryRow,
                          $CategoryTableTable,
                          BudgetLineRow
                        >(
                          currentTable: table,
                          referencedTable: $$CategoryTableTableReferences
                              ._budgetLineTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategoryTableTableReferences(
                                db,
                                table,
                                p0,
                              ).budgetLineTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.categoryId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CategoryTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $CategoryTableTable,
      CategoryRow,
      $$CategoryTableTableFilterComposer,
      $$CategoryTableTableOrderingComposer,
      $$CategoryTableTableAnnotationComposer,
      $$CategoryTableTableCreateCompanionBuilder,
      $$CategoryTableTableUpdateCompanionBuilder,
      (CategoryRow, $$CategoryTableTableReferences),
      CategoryRow,
      PrefetchHooks Function({
        bool profileId,
        bool parentId,
        bool recurringTemplateTableRefs,
        bool ledgerEntryTableRefs,
        bool budgetLineTableRefs,
      })
    >;
typedef $$RecurringTemplateTableTableCreateCompanionBuilder =
    RecurringTemplateTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String name,
      required TransactionType type,
      required String accountId,
      Value<String?> toAccountId,
      Value<String?> categoryId,
      required int amountMinor,
      required String currencyCode,
      Value<String?> payee,
      Value<String?> memo,
      required String rule,
      required String startsOn,
      Value<String?> endsOn,
      Value<String?> nextDueOn,
      Value<bool> autoPost,
      Value<int?> remindDaysBefore,
      Value<bool> isPaused,
      Value<int> rowid,
    });
typedef $$RecurringTemplateTableTableUpdateCompanionBuilder =
    RecurringTemplateTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> name,
      Value<TransactionType> type,
      Value<String> accountId,
      Value<String?> toAccountId,
      Value<String?> categoryId,
      Value<int> amountMinor,
      Value<String> currencyCode,
      Value<String?> payee,
      Value<String?> memo,
      Value<String> rule,
      Value<String> startsOn,
      Value<String?> endsOn,
      Value<String?> nextDueOn,
      Value<bool> autoPost,
      Value<int?> remindDaysBefore,
      Value<bool> isPaused,
      Value<int> rowid,
    });

final class $$RecurringTemplateTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $RecurringTemplateTableTable,
          RecurringTemplateRow
        > {
  $$RecurringTemplateTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) => db
      .profileTable
      .createAlias('recurring_templates__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountTableTable _accountIdTable(_$CentsyDatabase db) => db
      .accountTable
      .createAlias('recurring_templates__account_id__accounts__id');

  $$AccountTableTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountTableTable _toAccountIdTable(_$CentsyDatabase db) => db
      .accountTable
      .createAlias('recurring_templates__to_account_id__accounts__id');

  $$AccountTableTableProcessedTableManager? get toAccountId {
    final $_column = $_itemColumn<String>('to_account_id');
    if ($_column == null) return null;
    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_toAccountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoryTableTable _categoryIdTable(_$CentsyDatabase db) => db
      .categoryTable
      .createAlias('recurring_templates__category_id__categories__id');

  $$CategoryTableTableProcessedTableManager? get categoryId {
    final $_column = $_itemColumn<String>('category_id');
    if ($_column == null) return null;
    final manager = $$CategoryTableTableTableManager(
      $_db,
      $_db.categoryTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _currencyCodeTable(_$CentsyDatabase db) => db
      .currencyTable
      .createAlias('recurring_templates__currency_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get currencyCode {
    final $_column = $_itemColumn<String>('currency_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_currencyCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$TransactionTableTable, List<TransactionRow>>
  _transactionTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.transactionTable,
        aliasName:
            'recurring_templates__id__transactions__recurring_template_id',
      );

  $$TransactionTableTableProcessedTableManager get transactionTableRefs {
    final manager =
        $$TransactionTableTableTableManager($_db, $_db.transactionTable).filter(
          (f) =>
              f.recurringTemplateId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _transactionTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RecurringTemplateTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $RecurringTemplateTableTable> {
  $$RecurringTemplateTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransactionType, TransactionType, String>
  get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payee => $composableBuilder(
    column: $table.payee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endsOn => $composableBuilder(
    column: $table.endsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextDueOn => $composableBuilder(
    column: $table.nextDueOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoPost => $composableBuilder(
    column: $table.autoPost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get remindDaysBefore => $composableBuilder(
    column: $table.remindDaysBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPaused => $composableBuilder(
    column: $table.isPaused,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableFilterComposer get accountId {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableFilterComposer get toAccountId {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.toAccountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableFilterComposer get categoryId {
    final $$CategoryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableFilterComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get currencyCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> transactionTableRefs(
    Expression<bool> Function($$TransactionTableTableFilterComposer f) f,
  ) {
    final $$TransactionTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.recurringTemplateId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableFilterComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecurringTemplateTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $RecurringTemplateTableTable> {
  $$RecurringTemplateTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payee => $composableBuilder(
    column: $table.payee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endsOn => $composableBuilder(
    column: $table.endsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextDueOn => $composableBuilder(
    column: $table.nextDueOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoPost => $composableBuilder(
    column: $table.autoPost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get remindDaysBefore => $composableBuilder(
    column: $table.remindDaysBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPaused => $composableBuilder(
    column: $table.isPaused,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableOrderingComposer get accountId {
    final $$AccountTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableOrderingComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableOrderingComposer get toAccountId {
    final $$AccountTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.toAccountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableOrderingComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableOrderingComposer get categoryId {
    final $$CategoryTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableOrderingComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get currencyCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecurringTemplateTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $RecurringTemplateTableTable> {
  $$RecurringTemplateTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TransactionType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payee =>
      $composableBuilder(column: $table.payee, builder: (column) => column);

  GeneratedColumn<String> get memo =>
      $composableBuilder(column: $table.memo, builder: (column) => column);

  GeneratedColumn<String> get rule =>
      $composableBuilder(column: $table.rule, builder: (column) => column);

  GeneratedColumn<String> get startsOn =>
      $composableBuilder(column: $table.startsOn, builder: (column) => column);

  GeneratedColumn<String> get endsOn =>
      $composableBuilder(column: $table.endsOn, builder: (column) => column);

  GeneratedColumn<String> get nextDueOn =>
      $composableBuilder(column: $table.nextDueOn, builder: (column) => column);

  GeneratedColumn<bool> get autoPost =>
      $composableBuilder(column: $table.autoPost, builder: (column) => column);

  GeneratedColumn<int> get remindDaysBefore => $composableBuilder(
    column: $table.remindDaysBefore,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isPaused =>
      $composableBuilder(column: $table.isPaused, builder: (column) => column);

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableAnnotationComposer get accountId {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableAnnotationComposer get toAccountId {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.toAccountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableAnnotationComposer get categoryId {
    final $$CategoryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get currencyCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> transactionTableRefs<T extends Object>(
    Expression<T> Function($$TransactionTableTableAnnotationComposer a) f,
  ) {
    final $$TransactionTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.recurringTemplateId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableAnnotationComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecurringTemplateTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $RecurringTemplateTableTable,
          RecurringTemplateRow,
          $$RecurringTemplateTableTableFilterComposer,
          $$RecurringTemplateTableTableOrderingComposer,
          $$RecurringTemplateTableTableAnnotationComposer,
          $$RecurringTemplateTableTableCreateCompanionBuilder,
          $$RecurringTemplateTableTableUpdateCompanionBuilder,
          (RecurringTemplateRow, $$RecurringTemplateTableTableReferences),
          RecurringTemplateRow,
          PrefetchHooks Function({
            bool profileId,
            bool accountId,
            bool toAccountId,
            bool categoryId,
            bool currencyCode,
            bool transactionTableRefs,
          })
        > {
  $$RecurringTemplateTableTableTableManager(
    _$CentsyDatabase db,
    $RecurringTemplateTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecurringTemplateTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$RecurringTemplateTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$RecurringTemplateTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<TransactionType> type = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String?> toAccountId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> currencyCode = const Value.absent(),
                Value<String?> payee = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<String> rule = const Value.absent(),
                Value<String> startsOn = const Value.absent(),
                Value<String?> endsOn = const Value.absent(),
                Value<String?> nextDueOn = const Value.absent(),
                Value<bool> autoPost = const Value.absent(),
                Value<int?> remindDaysBefore = const Value.absent(),
                Value<bool> isPaused = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecurringTemplateTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                type: type,
                accountId: accountId,
                toAccountId: toAccountId,
                categoryId: categoryId,
                amountMinor: amountMinor,
                currencyCode: currencyCode,
                payee: payee,
                memo: memo,
                rule: rule,
                startsOn: startsOn,
                endsOn: endsOn,
                nextDueOn: nextDueOn,
                autoPost: autoPost,
                remindDaysBefore: remindDaysBefore,
                isPaused: isPaused,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String name,
                required TransactionType type,
                required String accountId,
                Value<String?> toAccountId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                required int amountMinor,
                required String currencyCode,
                Value<String?> payee = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                required String rule,
                required String startsOn,
                Value<String?> endsOn = const Value.absent(),
                Value<String?> nextDueOn = const Value.absent(),
                Value<bool> autoPost = const Value.absent(),
                Value<int?> remindDaysBefore = const Value.absent(),
                Value<bool> isPaused = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecurringTemplateTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                type: type,
                accountId: accountId,
                toAccountId: toAccountId,
                categoryId: categoryId,
                amountMinor: amountMinor,
                currencyCode: currencyCode,
                payee: payee,
                memo: memo,
                rule: rule,
                startsOn: startsOn,
                endsOn: endsOn,
                nextDueOn: nextDueOn,
                autoPost: autoPost,
                remindDaysBefore: remindDaysBefore,
                isPaused: isPaused,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RecurringTemplateTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                accountId = false,
                toAccountId = false,
                categoryId = false,
                currencyCode = false,
                transactionTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (transactionTableRefs) db.transactionTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$RecurringTemplateTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$RecurringTemplateTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (accountId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.accountId,
                                    referencedTable:
                                        $$RecurringTemplateTableTableReferences
                                            ._accountIdTable(db),
                                    referencedColumn:
                                        $$RecurringTemplateTableTableReferences
                                            ._accountIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (toAccountId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.toAccountId,
                                    referencedTable:
                                        $$RecurringTemplateTableTableReferences
                                            ._toAccountIdTable(db),
                                    referencedColumn:
                                        $$RecurringTemplateTableTableReferences
                                            ._toAccountIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (categoryId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.categoryId,
                                    referencedTable:
                                        $$RecurringTemplateTableTableReferences
                                            ._categoryIdTable(db),
                                    referencedColumn:
                                        $$RecurringTemplateTableTableReferences
                                            ._categoryIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (currencyCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.currencyCode,
                                    referencedTable:
                                        $$RecurringTemplateTableTableReferences
                                            ._currencyCodeTable(db),
                                    referencedColumn:
                                        $$RecurringTemplateTableTableReferences
                                            ._currencyCodeTable(db)
                                            .code,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (transactionTableRefs)
                        await $_getPrefetchedData<
                          RecurringTemplateRow,
                          $RecurringTemplateTableTable,
                          TransactionRow
                        >(
                          currentTable: table,
                          referencedTable:
                              $$RecurringTemplateTableTableReferences
                                  ._transactionTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecurringTemplateTableTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.recurringTemplateId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RecurringTemplateTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $RecurringTemplateTableTable,
      RecurringTemplateRow,
      $$RecurringTemplateTableTableFilterComposer,
      $$RecurringTemplateTableTableOrderingComposer,
      $$RecurringTemplateTableTableAnnotationComposer,
      $$RecurringTemplateTableTableCreateCompanionBuilder,
      $$RecurringTemplateTableTableUpdateCompanionBuilder,
      (RecurringTemplateRow, $$RecurringTemplateTableTableReferences),
      RecurringTemplateRow,
      PrefetchHooks Function({
        bool profileId,
        bool accountId,
        bool toAccountId,
        bool categoryId,
        bool currencyCode,
        bool transactionTableRefs,
      })
    >;
typedef $$TransactionTableTableCreateCompanionBuilder =
    TransactionTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required TransactionType type,
      required String occurredOn,
      Value<String?> occurredTime,
      Value<String?> payee,
      Value<String?> memo,
      Value<TransactionStatus> status,
      Value<String?> refundOfId,
      Value<String?> recurringTemplateId,
      Value<String?> recurringOccurrenceKey,
      Value<int> rowid,
    });
typedef $$TransactionTableTableUpdateCompanionBuilder =
    TransactionTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<TransactionType> type,
      Value<String> occurredOn,
      Value<String?> occurredTime,
      Value<String?> payee,
      Value<String?> memo,
      Value<TransactionStatus> status,
      Value<String?> refundOfId,
      Value<String?> recurringTemplateId,
      Value<String?> recurringOccurrenceKey,
      Value<int> rowid,
    });

final class $$TransactionTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $TransactionTableTable,
          TransactionRow
        > {
  $$TransactionTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('transactions__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TransactionTableTable _refundOfIdTable(_$CentsyDatabase db) => db
      .transactionTable
      .createAlias('transactions__refund_of_id__transactions__id');

  $$TransactionTableTableProcessedTableManager? get refundOfId {
    final $_column = $_itemColumn<String>('refund_of_id');
    if ($_column == null) return null;
    final manager = $$TransactionTableTableTableManager(
      $_db,
      $_db.transactionTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_refundOfIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $RecurringTemplateTableTable _recurringTemplateIdTable(
    _$CentsyDatabase db,
  ) => db.recurringTemplateTable.createAlias(
    'transactions__recurring_template_id__recurring_templates__id',
  );

  $$RecurringTemplateTableTableProcessedTableManager? get recurringTemplateId {
    final $_column = $_itemColumn<String>('recurring_template_id');
    if ($_column == null) return null;
    final manager = $$RecurringTemplateTableTableTableManager(
      $_db,
      $_db.recurringTemplateTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recurringTemplateIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$LedgerEntryTableTable, List<LedgerEntryRow>>
  _ledgerEntryTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerEntryTable,
        aliasName: 'transactions__id__ledger_entries__transaction_id',
      );

  $$LedgerEntryTableTableProcessedTableManager get ledgerEntryTableRefs {
    final manager = $$LedgerEntryTableTableTableManager(
      $_db,
      $_db.ledgerEntryTable,
    ).filter((f) => f.transactionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _ledgerEntryTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$AttachmentTableTable, List<AttachmentRow>>
  _attachmentTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.attachmentTable,
        aliasName: 'transactions__id__attachments__transaction_id',
      );

  $$AttachmentTableTableProcessedTableManager get attachmentTableRefs {
    final manager = $$AttachmentTableTableTableManager(
      $_db,
      $_db.attachmentTable,
    ).filter((f) => f.transactionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _attachmentTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TransactionTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $TransactionTableTable> {
  $$TransactionTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransactionType, TransactionType, String>
  get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get occurredTime => $composableBuilder(
    column: $table.occurredTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payee => $composableBuilder(
    column: $table.payee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransactionStatus, TransactionStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get recurringOccurrenceKey => $composableBuilder(
    column: $table.recurringOccurrenceKey,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TransactionTableTableFilterComposer get refundOfId {
    final $$TransactionTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.refundOfId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableFilterComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecurringTemplateTableTableFilterComposer get recurringTemplateId {
    final $$RecurringTemplateTableTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recurringTemplateId,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableFilterComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<bool> ledgerEntryTableRefs(
    Expression<bool> Function($$LedgerEntryTableTableFilterComposer f) f,
  ) {
    final $$LedgerEntryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.transactionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableFilterComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> attachmentTableRefs(
    Expression<bool> Function($$AttachmentTableTableFilterComposer f) f,
  ) {
    final $$AttachmentTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.transactionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableFilterComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TransactionTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $TransactionTableTable> {
  $$TransactionTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurredTime => $composableBuilder(
    column: $table.occurredTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payee => $composableBuilder(
    column: $table.payee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recurringOccurrenceKey => $composableBuilder(
    column: $table.recurringOccurrenceKey,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TransactionTableTableOrderingComposer get refundOfId {
    final $$TransactionTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.refundOfId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableOrderingComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecurringTemplateTableTableOrderingComposer get recurringTemplateId {
    final $$RecurringTemplateTableTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recurringTemplateId,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableOrderingComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$TransactionTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $TransactionTableTable> {
  $$TransactionTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<TransactionType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get occurredTime => $composableBuilder(
    column: $table.occurredTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payee =>
      $composableBuilder(column: $table.payee, builder: (column) => column);

  GeneratedColumn<String> get memo =>
      $composableBuilder(column: $table.memo, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TransactionStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get recurringOccurrenceKey => $composableBuilder(
    column: $table.recurringOccurrenceKey,
    builder: (column) => column,
  );

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TransactionTableTableAnnotationComposer get refundOfId {
    final $$TransactionTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.refundOfId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableAnnotationComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecurringTemplateTableTableAnnotationComposer get recurringTemplateId {
    final $$RecurringTemplateTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.recurringTemplateId,
          referencedTable: $db.recurringTemplateTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RecurringTemplateTableTableAnnotationComposer(
                $db: $db,
                $table: $db.recurringTemplateTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  Expression<T> ledgerEntryTableRefs<T extends Object>(
    Expression<T> Function($$LedgerEntryTableTableAnnotationComposer a) f,
  ) {
    final $$LedgerEntryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.transactionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> attachmentTableRefs<T extends Object>(
    Expression<T> Function($$AttachmentTableTableAnnotationComposer a) f,
  ) {
    final $$AttachmentTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.transactionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableAnnotationComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TransactionTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $TransactionTableTable,
          TransactionRow,
          $$TransactionTableTableFilterComposer,
          $$TransactionTableTableOrderingComposer,
          $$TransactionTableTableAnnotationComposer,
          $$TransactionTableTableCreateCompanionBuilder,
          $$TransactionTableTableUpdateCompanionBuilder,
          (TransactionRow, $$TransactionTableTableReferences),
          TransactionRow,
          PrefetchHooks Function({
            bool profileId,
            bool refundOfId,
            bool recurringTemplateId,
            bool ledgerEntryTableRefs,
            bool attachmentTableRefs,
          })
        > {
  $$TransactionTableTableTableManager(
    _$CentsyDatabase db,
    $TransactionTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<TransactionType> type = const Value.absent(),
                Value<String> occurredOn = const Value.absent(),
                Value<String?> occurredTime = const Value.absent(),
                Value<String?> payee = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<TransactionStatus> status = const Value.absent(),
                Value<String?> refundOfId = const Value.absent(),
                Value<String?> recurringTemplateId = const Value.absent(),
                Value<String?> recurringOccurrenceKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                type: type,
                occurredOn: occurredOn,
                occurredTime: occurredTime,
                payee: payee,
                memo: memo,
                status: status,
                refundOfId: refundOfId,
                recurringTemplateId: recurringTemplateId,
                recurringOccurrenceKey: recurringOccurrenceKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required TransactionType type,
                required String occurredOn,
                Value<String?> occurredTime = const Value.absent(),
                Value<String?> payee = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<TransactionStatus> status = const Value.absent(),
                Value<String?> refundOfId = const Value.absent(),
                Value<String?> recurringTemplateId = const Value.absent(),
                Value<String?> recurringOccurrenceKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                type: type,
                occurredOn: occurredOn,
                occurredTime: occurredTime,
                payee: payee,
                memo: memo,
                status: status,
                refundOfId: refundOfId,
                recurringTemplateId: recurringTemplateId,
                recurringOccurrenceKey: recurringOccurrenceKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$TransactionTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                refundOfId = false,
                recurringTemplateId = false,
                ledgerEntryTableRefs = false,
                attachmentTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (ledgerEntryTableRefs) db.ledgerEntryTable,
                    if (attachmentTableRefs) db.attachmentTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$TransactionTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$TransactionTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (refundOfId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.refundOfId,
                                    referencedTable:
                                        $$TransactionTableTableReferences
                                            ._refundOfIdTable(db),
                                    referencedColumn:
                                        $$TransactionTableTableReferences
                                            ._refundOfIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (recurringTemplateId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.recurringTemplateId,
                                    referencedTable:
                                        $$TransactionTableTableReferences
                                            ._recurringTemplateIdTable(db),
                                    referencedColumn:
                                        $$TransactionTableTableReferences
                                            ._recurringTemplateIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (ledgerEntryTableRefs)
                        await $_getPrefetchedData<
                          TransactionRow,
                          $TransactionTableTable,
                          LedgerEntryRow
                        >(
                          currentTable: table,
                          referencedTable: $$TransactionTableTableReferences
                              ._ledgerEntryTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TransactionTableTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerEntryTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.transactionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (attachmentTableRefs)
                        await $_getPrefetchedData<
                          TransactionRow,
                          $TransactionTableTable,
                          AttachmentRow
                        >(
                          currentTable: table,
                          referencedTable: $$TransactionTableTableReferences
                              ._attachmentTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TransactionTableTableReferences(
                                db,
                                table,
                                p0,
                              ).attachmentTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.transactionId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$TransactionTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $TransactionTableTable,
      TransactionRow,
      $$TransactionTableTableFilterComposer,
      $$TransactionTableTableOrderingComposer,
      $$TransactionTableTableAnnotationComposer,
      $$TransactionTableTableCreateCompanionBuilder,
      $$TransactionTableTableUpdateCompanionBuilder,
      (TransactionRow, $$TransactionTableTableReferences),
      TransactionRow,
      PrefetchHooks Function({
        bool profileId,
        bool refundOfId,
        bool recurringTemplateId,
        bool ledgerEntryTableRefs,
        bool attachmentTableRefs,
      })
    >;
typedef $$ReconciliationTableTableCreateCompanionBuilder =
    ReconciliationTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String accountId,
      required String statementOn,
      required int statementBalanceMinor,
      required ReconciliationStatus status,
      Value<int?> completedAt,
      Value<int> rowid,
    });
typedef $$ReconciliationTableTableUpdateCompanionBuilder =
    ReconciliationTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> accountId,
      Value<String> statementOn,
      Value<int> statementBalanceMinor,
      Value<ReconciliationStatus> status,
      Value<int?> completedAt,
      Value<int> rowid,
    });

final class $$ReconciliationTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $ReconciliationTableTable,
          ReconciliationRow
        > {
  $$ReconciliationTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('reconciliations__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountTableTable _accountIdTable(_$CentsyDatabase db) =>
      db.accountTable.createAlias('reconciliations__account_id__accounts__id');

  $$AccountTableTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$LedgerEntryTableTable, List<LedgerEntryRow>>
  _ledgerEntryTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ledgerEntryTable,
        aliasName: 'reconciliations__id__ledger_entries__reconciliation_id',
      );

  $$LedgerEntryTableTableProcessedTableManager get ledgerEntryTableRefs {
    final manager =
        $$LedgerEntryTableTableTableManager($_db, $_db.ledgerEntryTable).filter(
          (f) => f.reconciliationId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _ledgerEntryTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ReconciliationTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $ReconciliationTableTable> {
  $$ReconciliationTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get statementOn => $composableBuilder(
    column: $table.statementOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get statementBalanceMinor => $composableBuilder(
    column: $table.statementBalanceMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    ReconciliationStatus,
    ReconciliationStatus,
    String
  >
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableFilterComposer get accountId {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> ledgerEntryTableRefs(
    Expression<bool> Function($$LedgerEntryTableTableFilterComposer f) f,
  ) {
    final $$LedgerEntryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.reconciliationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableFilterComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReconciliationTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $ReconciliationTableTable> {
  $$ReconciliationTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statementOn => $composableBuilder(
    column: $table.statementOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get statementBalanceMinor => $composableBuilder(
    column: $table.statementBalanceMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableOrderingComposer get accountId {
    final $$AccountTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableOrderingComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReconciliationTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $ReconciliationTableTable> {
  $$ReconciliationTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get statementOn => $composableBuilder(
    column: $table.statementOn,
    builder: (column) => column,
  );

  GeneratedColumn<int> get statementBalanceMinor => $composableBuilder(
    column: $table.statementBalanceMinor,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ReconciliationStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableAnnotationComposer get accountId {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> ledgerEntryTableRefs<T extends Object>(
    Expression<T> Function($$LedgerEntryTableTableAnnotationComposer a) f,
  ) {
    final $$LedgerEntryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerEntryTable,
      getReferencedColumn: (t) => t.reconciliationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerEntryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerEntryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReconciliationTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $ReconciliationTableTable,
          ReconciliationRow,
          $$ReconciliationTableTableFilterComposer,
          $$ReconciliationTableTableOrderingComposer,
          $$ReconciliationTableTableAnnotationComposer,
          $$ReconciliationTableTableCreateCompanionBuilder,
          $$ReconciliationTableTableUpdateCompanionBuilder,
          (ReconciliationRow, $$ReconciliationTableTableReferences),
          ReconciliationRow,
          PrefetchHooks Function({
            bool profileId,
            bool accountId,
            bool ledgerEntryTableRefs,
          })
        > {
  $$ReconciliationTableTableTableManager(
    _$CentsyDatabase db,
    $ReconciliationTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReconciliationTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReconciliationTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReconciliationTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String> statementOn = const Value.absent(),
                Value<int> statementBalanceMinor = const Value.absent(),
                Value<ReconciliationStatus> status = const Value.absent(),
                Value<int?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReconciliationTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                accountId: accountId,
                statementOn: statementOn,
                statementBalanceMinor: statementBalanceMinor,
                status: status,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String accountId,
                required String statementOn,
                required int statementBalanceMinor,
                required ReconciliationStatus status,
                Value<int?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReconciliationTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                accountId: accountId,
                statementOn: statementOn,
                statementBalanceMinor: statementBalanceMinor,
                status: status,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ReconciliationTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                accountId = false,
                ledgerEntryTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (ledgerEntryTableRefs) db.ledgerEntryTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$ReconciliationTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$ReconciliationTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (accountId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.accountId,
                                    referencedTable:
                                        $$ReconciliationTableTableReferences
                                            ._accountIdTable(db),
                                    referencedColumn:
                                        $$ReconciliationTableTableReferences
                                            ._accountIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (ledgerEntryTableRefs)
                        await $_getPrefetchedData<
                          ReconciliationRow,
                          $ReconciliationTableTable,
                          LedgerEntryRow
                        >(
                          currentTable: table,
                          referencedTable: $$ReconciliationTableTableReferences
                              ._ledgerEntryTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReconciliationTableTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerEntryTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.reconciliationId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ReconciliationTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $ReconciliationTableTable,
      ReconciliationRow,
      $$ReconciliationTableTableFilterComposer,
      $$ReconciliationTableTableOrderingComposer,
      $$ReconciliationTableTableAnnotationComposer,
      $$ReconciliationTableTableCreateCompanionBuilder,
      $$ReconciliationTableTableUpdateCompanionBuilder,
      (ReconciliationRow, $$ReconciliationTableTableReferences),
      ReconciliationRow,
      PrefetchHooks Function({
        bool profileId,
        bool accountId,
        bool ledgerEntryTableRefs,
      })
    >;
typedef $$LedgerEntryTableTableCreateCompanionBuilder =
    LedgerEntryTableCompanion Function({
      required String id,
      required String transactionId,
      required int lineNo,
      Value<String?> accountId,
      Value<String?> categoryId,
      required int amountMinor,
      required String currencyCode,
      Value<String?> memo,
      Value<ClearStatus> clearStatus,
      required String occurredOn,
      required bool isLive,
      Value<String?> reconciliationId,
      Value<int> rowid,
    });
typedef $$LedgerEntryTableTableUpdateCompanionBuilder =
    LedgerEntryTableCompanion Function({
      Value<String> id,
      Value<String> transactionId,
      Value<int> lineNo,
      Value<String?> accountId,
      Value<String?> categoryId,
      Value<int> amountMinor,
      Value<String> currencyCode,
      Value<String?> memo,
      Value<ClearStatus> clearStatus,
      Value<String> occurredOn,
      Value<bool> isLive,
      Value<String?> reconciliationId,
      Value<int> rowid,
    });

final class $$LedgerEntryTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $LedgerEntryTableTable,
          LedgerEntryRow
        > {
  $$LedgerEntryTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TransactionTableTable _transactionIdTable(_$CentsyDatabase db) => db
      .transactionTable
      .createAlias('ledger_entries__transaction_id__transactions__id');

  $$TransactionTableTableProcessedTableManager get transactionId {
    final $_column = $_itemColumn<String>('transaction_id')!;

    final manager = $$TransactionTableTableTableManager(
      $_db,
      $_db.transactionTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_transactionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountTableTable _accountIdTable(_$CentsyDatabase db) =>
      db.accountTable.createAlias('ledger_entries__account_id__accounts__id');

  $$AccountTableTableProcessedTableManager? get accountId {
    final $_column = $_itemColumn<String>('account_id');
    if ($_column == null) return null;
    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoryTableTable _categoryIdTable(_$CentsyDatabase db) => db
      .categoryTable
      .createAlias('ledger_entries__category_id__categories__id');

  $$CategoryTableTableProcessedTableManager? get categoryId {
    final $_column = $_itemColumn<String>('category_id');
    if ($_column == null) return null;
    final manager = $$CategoryTableTableTableManager(
      $_db,
      $_db.categoryTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _currencyCodeTable(_$CentsyDatabase db) => db
      .currencyTable
      .createAlias('ledger_entries__currency_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get currencyCode {
    final $_column = $_itemColumn<String>('currency_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_currencyCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ReconciliationTableTable _reconciliationIdTable(
    _$CentsyDatabase db,
  ) => db.reconciliationTable.createAlias(
    'ledger_entries__reconciliation_id__reconciliations__id',
  );

  $$ReconciliationTableTableProcessedTableManager? get reconciliationId {
    final $_column = $_itemColumn<String>('reconciliation_id');
    if ($_column == null) return null;
    final manager = $$ReconciliationTableTableTableManager(
      $_db,
      $_db.reconciliationTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_reconciliationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LedgerEntryTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $LedgerEntryTableTable> {
  $$LedgerEntryTableTableFilterComposer({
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

  ColumnFilters<int> get lineNo => $composableBuilder(
    column: $table.lineNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ClearStatus, ClearStatus, String>
  get clearStatus => $composableBuilder(
    column: $table.clearStatus,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isLive => $composableBuilder(
    column: $table.isLive,
    builder: (column) => ColumnFilters(column),
  );

  $$TransactionTableTableFilterComposer get transactionId {
    final $$TransactionTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transactionId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableFilterComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableFilterComposer get accountId {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableFilterComposer get categoryId {
    final $$CategoryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableFilterComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get currencyCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ReconciliationTableTableFilterComposer get reconciliationId {
    final $$ReconciliationTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.reconciliationId,
      referencedTable: $db.reconciliationTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReconciliationTableTableFilterComposer(
            $db: $db,
            $table: $db.reconciliationTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LedgerEntryTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $LedgerEntryTableTable> {
  $$LedgerEntryTableTableOrderingComposer({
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

  ColumnOrderings<int> get lineNo => $composableBuilder(
    column: $table.lineNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memo => $composableBuilder(
    column: $table.memo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clearStatus => $composableBuilder(
    column: $table.clearStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isLive => $composableBuilder(
    column: $table.isLive,
    builder: (column) => ColumnOrderings(column),
  );

  $$TransactionTableTableOrderingComposer get transactionId {
    final $$TransactionTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transactionId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableOrderingComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableOrderingComposer get accountId {
    final $$AccountTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableOrderingComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableOrderingComposer get categoryId {
    final $$CategoryTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableOrderingComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get currencyCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ReconciliationTableTableOrderingComposer get reconciliationId {
    final $$ReconciliationTableTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.reconciliationId,
          referencedTable: $db.reconciliationTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReconciliationTableTableOrderingComposer(
                $db: $db,
                $table: $db.reconciliationTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LedgerEntryTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $LedgerEntryTableTable> {
  $$LedgerEntryTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get lineNo =>
      $composableBuilder(column: $table.lineNo, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get memo =>
      $composableBuilder(column: $table.memo, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ClearStatus, String> get clearStatus =>
      $composableBuilder(
        column: $table.clearStatus,
        builder: (column) => column,
      );

  GeneratedColumn<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isLive =>
      $composableBuilder(column: $table.isLive, builder: (column) => column);

  $$TransactionTableTableAnnotationComposer get transactionId {
    final $$TransactionTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transactionId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableAnnotationComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableAnnotationComposer get accountId {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableAnnotationComposer get categoryId {
    final $$CategoryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get currencyCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ReconciliationTableTableAnnotationComposer get reconciliationId {
    final $$ReconciliationTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.reconciliationId,
          referencedTable: $db.reconciliationTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ReconciliationTableTableAnnotationComposer(
                $db: $db,
                $table: $db.reconciliationTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LedgerEntryTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $LedgerEntryTableTable,
          LedgerEntryRow,
          $$LedgerEntryTableTableFilterComposer,
          $$LedgerEntryTableTableOrderingComposer,
          $$LedgerEntryTableTableAnnotationComposer,
          $$LedgerEntryTableTableCreateCompanionBuilder,
          $$LedgerEntryTableTableUpdateCompanionBuilder,
          (LedgerEntryRow, $$LedgerEntryTableTableReferences),
          LedgerEntryRow,
          PrefetchHooks Function({
            bool transactionId,
            bool accountId,
            bool categoryId,
            bool currencyCode,
            bool reconciliationId,
          })
        > {
  $$LedgerEntryTableTableTableManager(
    _$CentsyDatabase db,
    $LedgerEntryTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LedgerEntryTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LedgerEntryTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LedgerEntryTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> transactionId = const Value.absent(),
                Value<int> lineNo = const Value.absent(),
                Value<String?> accountId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> currencyCode = const Value.absent(),
                Value<String?> memo = const Value.absent(),
                Value<ClearStatus> clearStatus = const Value.absent(),
                Value<String> occurredOn = const Value.absent(),
                Value<bool> isLive = const Value.absent(),
                Value<String?> reconciliationId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerEntryTableCompanion(
                id: id,
                transactionId: transactionId,
                lineNo: lineNo,
                accountId: accountId,
                categoryId: categoryId,
                amountMinor: amountMinor,
                currencyCode: currencyCode,
                memo: memo,
                clearStatus: clearStatus,
                occurredOn: occurredOn,
                isLive: isLive,
                reconciliationId: reconciliationId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String transactionId,
                required int lineNo,
                Value<String?> accountId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                required int amountMinor,
                required String currencyCode,
                Value<String?> memo = const Value.absent(),
                Value<ClearStatus> clearStatus = const Value.absent(),
                required String occurredOn,
                required bool isLive,
                Value<String?> reconciliationId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerEntryTableCompanion.insert(
                id: id,
                transactionId: transactionId,
                lineNo: lineNo,
                accountId: accountId,
                categoryId: categoryId,
                amountMinor: amountMinor,
                currencyCode: currencyCode,
                memo: memo,
                clearStatus: clearStatus,
                occurredOn: occurredOn,
                isLive: isLive,
                reconciliationId: reconciliationId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LedgerEntryTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                transactionId = false,
                accountId = false,
                categoryId = false,
                currencyCode = false,
                reconciliationId = false,
              }) {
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
                        if (transactionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.transactionId,
                                    referencedTable:
                                        $$LedgerEntryTableTableReferences
                                            ._transactionIdTable(db),
                                    referencedColumn:
                                        $$LedgerEntryTableTableReferences
                                            ._transactionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (accountId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.accountId,
                                    referencedTable:
                                        $$LedgerEntryTableTableReferences
                                            ._accountIdTable(db),
                                    referencedColumn:
                                        $$LedgerEntryTableTableReferences
                                            ._accountIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (categoryId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.categoryId,
                                    referencedTable:
                                        $$LedgerEntryTableTableReferences
                                            ._categoryIdTable(db),
                                    referencedColumn:
                                        $$LedgerEntryTableTableReferences
                                            ._categoryIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (currencyCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.currencyCode,
                                    referencedTable:
                                        $$LedgerEntryTableTableReferences
                                            ._currencyCodeTable(db),
                                    referencedColumn:
                                        $$LedgerEntryTableTableReferences
                                            ._currencyCodeTable(db)
                                            .code,
                                  )
                                  as T;
                        }
                        if (reconciliationId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.reconciliationId,
                                    referencedTable:
                                        $$LedgerEntryTableTableReferences
                                            ._reconciliationIdTable(db),
                                    referencedColumn:
                                        $$LedgerEntryTableTableReferences
                                            ._reconciliationIdTable(db)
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

typedef $$LedgerEntryTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $LedgerEntryTableTable,
      LedgerEntryRow,
      $$LedgerEntryTableTableFilterComposer,
      $$LedgerEntryTableTableOrderingComposer,
      $$LedgerEntryTableTableAnnotationComposer,
      $$LedgerEntryTableTableCreateCompanionBuilder,
      $$LedgerEntryTableTableUpdateCompanionBuilder,
      (LedgerEntryRow, $$LedgerEntryTableTableReferences),
      LedgerEntryRow,
      PrefetchHooks Function({
        bool transactionId,
        bool accountId,
        bool categoryId,
        bool currencyCode,
        bool reconciliationId,
      })
    >;
typedef $$BudgetTableTableCreateCompanionBuilder =
    BudgetTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String name,
      required BudgetPeriodType periodType,
      required String startsOn,
      required String currencyCode,
      Value<bool> rollover,
      Value<bool> isArchived,
      Value<int> rowid,
    });
typedef $$BudgetTableTableUpdateCompanionBuilder =
    BudgetTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> name,
      Value<BudgetPeriodType> periodType,
      Value<String> startsOn,
      Value<String> currencyCode,
      Value<bool> rollover,
      Value<bool> isArchived,
      Value<int> rowid,
    });

final class $$BudgetTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $BudgetTableTable, BudgetRow> {
  $$BudgetTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('budgets__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _currencyCodeTable(_$CentsyDatabase db) =>
      db.currencyTable.createAlias('budgets__currency_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get currencyCode {
    final $_column = $_itemColumn<String>('currency_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_currencyCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$BudgetLineTableTable, List<BudgetLineRow>>
  _budgetLineTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.budgetLineTable,
        aliasName: 'budgets__id__budget_lines__budget_id',
      );

  $$BudgetLineTableTableProcessedTableManager get budgetLineTableRefs {
    final manager = $$BudgetLineTableTableTableManager(
      $_db,
      $_db.budgetLineTable,
    ).filter((f) => f.budgetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _budgetLineTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BudgetTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $BudgetTableTable> {
  $$BudgetTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<BudgetPeriodType, BudgetPeriodType, String>
  get periodType => $composableBuilder(
    column: $table.periodType,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get rollover => $composableBuilder(
    column: $table.rollover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get currencyCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> budgetLineTableRefs(
    Expression<bool> Function($$BudgetLineTableTableFilterComposer f) f,
  ) {
    final $$BudgetLineTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.budgetLineTable,
      getReferencedColumn: (t) => t.budgetId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetLineTableTableFilterComposer(
            $db: $db,
            $table: $db.budgetLineTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BudgetTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $BudgetTableTable> {
  $$BudgetTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get periodType => $composableBuilder(
    column: $table.periodType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get rollover => $composableBuilder(
    column: $table.rollover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get currencyCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BudgetTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $BudgetTableTable> {
  $$BudgetTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<BudgetPeriodType, String> get periodType =>
      $composableBuilder(
        column: $table.periodType,
        builder: (column) => column,
      );

  GeneratedColumn<String> get startsOn =>
      $composableBuilder(column: $table.startsOn, builder: (column) => column);

  GeneratedColumn<bool> get rollover =>
      $composableBuilder(column: $table.rollover, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get currencyCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> budgetLineTableRefs<T extends Object>(
    Expression<T> Function($$BudgetLineTableTableAnnotationComposer a) f,
  ) {
    final $$BudgetLineTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.budgetLineTable,
      getReferencedColumn: (t) => t.budgetId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetLineTableTableAnnotationComposer(
            $db: $db,
            $table: $db.budgetLineTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BudgetTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $BudgetTableTable,
          BudgetRow,
          $$BudgetTableTableFilterComposer,
          $$BudgetTableTableOrderingComposer,
          $$BudgetTableTableAnnotationComposer,
          $$BudgetTableTableCreateCompanionBuilder,
          $$BudgetTableTableUpdateCompanionBuilder,
          (BudgetRow, $$BudgetTableTableReferences),
          BudgetRow,
          PrefetchHooks Function({
            bool profileId,
            bool currencyCode,
            bool budgetLineTableRefs,
          })
        > {
  $$BudgetTableTableTableManager(_$CentsyDatabase db, $BudgetTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BudgetTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BudgetTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BudgetTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<BudgetPeriodType> periodType = const Value.absent(),
                Value<String> startsOn = const Value.absent(),
                Value<String> currencyCode = const Value.absent(),
                Value<bool> rollover = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                periodType: periodType,
                startsOn: startsOn,
                currencyCode: currencyCode,
                rollover: rollover,
                isArchived: isArchived,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String name,
                required BudgetPeriodType periodType,
                required String startsOn,
                required String currencyCode,
                Value<bool> rollover = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                periodType: periodType,
                startsOn: startsOn,
                currencyCode: currencyCode,
                rollover: rollover,
                isArchived: isArchived,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$BudgetTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                currencyCode = false,
                budgetLineTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (budgetLineTableRefs) db.budgetLineTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$BudgetTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$BudgetTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (currencyCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.currencyCode,
                                    referencedTable:
                                        $$BudgetTableTableReferences
                                            ._currencyCodeTable(db),
                                    referencedColumn:
                                        $$BudgetTableTableReferences
                                            ._currencyCodeTable(db)
                                            .code,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (budgetLineTableRefs)
                        await $_getPrefetchedData<
                          BudgetRow,
                          $BudgetTableTable,
                          BudgetLineRow
                        >(
                          currentTable: table,
                          referencedTable: $$BudgetTableTableReferences
                              ._budgetLineTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BudgetTableTableReferences(
                                db,
                                table,
                                p0,
                              ).budgetLineTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.budgetId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$BudgetTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $BudgetTableTable,
      BudgetRow,
      $$BudgetTableTableFilterComposer,
      $$BudgetTableTableOrderingComposer,
      $$BudgetTableTableAnnotationComposer,
      $$BudgetTableTableCreateCompanionBuilder,
      $$BudgetTableTableUpdateCompanionBuilder,
      (BudgetRow, $$BudgetTableTableReferences),
      BudgetRow,
      PrefetchHooks Function({
        bool profileId,
        bool currencyCode,
        bool budgetLineTableRefs,
      })
    >;
typedef $$BudgetLineTableTableCreateCompanionBuilder =
    BudgetLineTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String budgetId,
      required String categoryId,
      required int limitMinor,
      Value<int> rowid,
    });
typedef $$BudgetLineTableTableUpdateCompanionBuilder =
    BudgetLineTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> budgetId,
      Value<String> categoryId,
      Value<int> limitMinor,
      Value<int> rowid,
    });

final class $$BudgetLineTableTableReferences
    extends
        BaseReferences<_$CentsyDatabase, $BudgetLineTableTable, BudgetLineRow> {
  $$BudgetLineTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $BudgetTableTable _budgetIdTable(_$CentsyDatabase db) =>
      db.budgetTable.createAlias('budget_lines__budget_id__budgets__id');

  $$BudgetTableTableProcessedTableManager get budgetId {
    final $_column = $_itemColumn<String>('budget_id')!;

    final manager = $$BudgetTableTableTableManager(
      $_db,
      $_db.budgetTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_budgetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoryTableTable _categoryIdTable(_$CentsyDatabase db) =>
      db.categoryTable.createAlias('budget_lines__category_id__categories__id');

  $$CategoryTableTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<String>('category_id')!;

    final manager = $$CategoryTableTableTableManager(
      $_db,
      $_db.categoryTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$BudgetLineTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $BudgetLineTableTable> {
  $$BudgetLineTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => ColumnFilters(column),
  );

  $$BudgetTableTableFilterComposer get budgetId {
    final $$BudgetTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.budgetId,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableFilterComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableFilterComposer get categoryId {
    final $$CategoryTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableFilterComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BudgetLineTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $BudgetLineTableTable> {
  $$BudgetLineTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => ColumnOrderings(column),
  );

  $$BudgetTableTableOrderingComposer get budgetId {
    final $$BudgetTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.budgetId,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableOrderingComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableOrderingComposer get categoryId {
    final $$CategoryTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableOrderingComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BudgetLineTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $BudgetLineTableTable> {
  $$BudgetLineTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => column,
  );

  $$BudgetTableTableAnnotationComposer get budgetId {
    final $$BudgetTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.budgetId,
      referencedTable: $db.budgetTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BudgetTableTableAnnotationComposer(
            $db: $db,
            $table: $db.budgetTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableTableAnnotationComposer get categoryId {
    final $$CategoryTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categoryTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BudgetLineTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $BudgetLineTableTable,
          BudgetLineRow,
          $$BudgetLineTableTableFilterComposer,
          $$BudgetLineTableTableOrderingComposer,
          $$BudgetLineTableTableAnnotationComposer,
          $$BudgetLineTableTableCreateCompanionBuilder,
          $$BudgetLineTableTableUpdateCompanionBuilder,
          (BudgetLineRow, $$BudgetLineTableTableReferences),
          BudgetLineRow,
          PrefetchHooks Function({bool budgetId, bool categoryId})
        > {
  $$BudgetLineTableTableTableManager(
    _$CentsyDatabase db,
    $BudgetLineTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BudgetLineTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BudgetLineTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BudgetLineTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> budgetId = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<int> limitMinor = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetLineTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                budgetId: budgetId,
                categoryId: categoryId,
                limitMinor: limitMinor,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String budgetId,
                required String categoryId,
                required int limitMinor,
                Value<int> rowid = const Value.absent(),
              }) => BudgetLineTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                budgetId: budgetId,
                categoryId: categoryId,
                limitMinor: limitMinor,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$BudgetLineTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({budgetId = false, categoryId = false}) {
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
                    if (budgetId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.budgetId,
                                referencedTable:
                                    $$BudgetLineTableTableReferences
                                        ._budgetIdTable(db),
                                referencedColumn:
                                    $$BudgetLineTableTableReferences
                                        ._budgetIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (categoryId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.categoryId,
                                referencedTable:
                                    $$BudgetLineTableTableReferences
                                        ._categoryIdTable(db),
                                referencedColumn:
                                    $$BudgetLineTableTableReferences
                                        ._categoryIdTable(db)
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

typedef $$BudgetLineTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $BudgetLineTableTable,
      BudgetLineRow,
      $$BudgetLineTableTableFilterComposer,
      $$BudgetLineTableTableOrderingComposer,
      $$BudgetLineTableTableAnnotationComposer,
      $$BudgetLineTableTableCreateCompanionBuilder,
      $$BudgetLineTableTableUpdateCompanionBuilder,
      (BudgetLineRow, $$BudgetLineTableTableReferences),
      BudgetLineRow,
      PrefetchHooks Function({bool budgetId, bool categoryId})
    >;
typedef $$GoalTableTableCreateCompanionBuilder =
    GoalTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String name,
      required int targetMinor,
      required String currencyCode,
      Value<String?> targetOn,
      required GoalMode mode,
      Value<String?> linkedAccountId,
      required GoalStatus status,
      Value<String?> icon,
      Value<int?> color,
      Value<int> rowid,
    });
typedef $$GoalTableTableUpdateCompanionBuilder =
    GoalTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> name,
      Value<int> targetMinor,
      Value<String> currencyCode,
      Value<String?> targetOn,
      Value<GoalMode> mode,
      Value<String?> linkedAccountId,
      Value<GoalStatus> status,
      Value<String?> icon,
      Value<int?> color,
      Value<int> rowid,
    });

final class $$GoalTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $GoalTableTable, GoalRow> {
  $$GoalTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('savings_goals__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _currencyCodeTable(_$CentsyDatabase db) => db
      .currencyTable
      .createAlias('savings_goals__currency_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get currencyCode {
    final $_column = $_itemColumn<String>('currency_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_currencyCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountTableTable _linkedAccountIdTable(_$CentsyDatabase db) => db
      .accountTable
      .createAlias('savings_goals__linked_account_id__accounts__id');

  $$AccountTableTableProcessedTableManager? get linkedAccountId {
    final $_column = $_itemColumn<String>('linked_account_id');
    if ($_column == null) return null;
    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_linkedAccountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$GoalAllocationTableTable, List<GoalAllocationRow>>
  _goalAllocationTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.goalAllocationTable,
        aliasName: 'savings_goals__id__goal_allocations__goal_id',
      );

  $$GoalAllocationTableTableProcessedTableManager get goalAllocationTableRefs {
    final manager = $$GoalAllocationTableTableTableManager(
      $_db,
      $_db.goalAllocationTable,
    ).filter((f) => f.goalId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _goalAllocationTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$GoalTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $GoalTableTable> {
  $$GoalTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetMinor => $composableBuilder(
    column: $table.targetMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetOn => $composableBuilder(
    column: $table.targetOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<GoalMode, GoalMode, String> get mode =>
      $composableBuilder(
        column: $table.mode,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<GoalStatus, GoalStatus, String> get status =>
      $composableBuilder(
        column: $table.status,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get currencyCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableFilterComposer get linkedAccountId {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedAccountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> goalAllocationTableRefs(
    Expression<bool> Function($$GoalAllocationTableTableFilterComposer f) f,
  ) {
    final $$GoalAllocationTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.goalAllocationTable,
      getReferencedColumn: (t) => t.goalId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalAllocationTableTableFilterComposer(
            $db: $db,
            $table: $db.goalAllocationTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$GoalTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $GoalTableTable> {
  $$GoalTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetMinor => $composableBuilder(
    column: $table.targetMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetOn => $composableBuilder(
    column: $table.targetOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get currencyCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableOrderingComposer get linkedAccountId {
    final $$AccountTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedAccountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableOrderingComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GoalTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $GoalTableTable> {
  $$GoalTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get targetMinor => $composableBuilder(
    column: $table.targetMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetOn =>
      $composableBuilder(column: $table.targetOn, builder: (column) => column);

  GeneratedColumnWithTypeConverter<GoalMode, String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumnWithTypeConverter<GoalStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get currencyCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.currencyCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableAnnotationComposer get linkedAccountId {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedAccountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> goalAllocationTableRefs<T extends Object>(
    Expression<T> Function($$GoalAllocationTableTableAnnotationComposer a) f,
  ) {
    final $$GoalAllocationTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.goalAllocationTable,
          getReferencedColumn: (t) => t.goalId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$GoalAllocationTableTableAnnotationComposer(
                $db: $db,
                $table: $db.goalAllocationTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$GoalTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $GoalTableTable,
          GoalRow,
          $$GoalTableTableFilterComposer,
          $$GoalTableTableOrderingComposer,
          $$GoalTableTableAnnotationComposer,
          $$GoalTableTableCreateCompanionBuilder,
          $$GoalTableTableUpdateCompanionBuilder,
          (GoalRow, $$GoalTableTableReferences),
          GoalRow,
          PrefetchHooks Function({
            bool profileId,
            bool currencyCode,
            bool linkedAccountId,
            bool goalAllocationTableRefs,
          })
        > {
  $$GoalTableTableTableManager(_$CentsyDatabase db, $GoalTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GoalTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GoalTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GoalTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> targetMinor = const Value.absent(),
                Value<String> currencyCode = const Value.absent(),
                Value<String?> targetOn = const Value.absent(),
                Value<GoalMode> mode = const Value.absent(),
                Value<String?> linkedAccountId = const Value.absent(),
                Value<GoalStatus> status = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GoalTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                targetMinor: targetMinor,
                currencyCode: currencyCode,
                targetOn: targetOn,
                mode: mode,
                linkedAccountId: linkedAccountId,
                status: status,
                icon: icon,
                color: color,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String name,
                required int targetMinor,
                required String currencyCode,
                Value<String?> targetOn = const Value.absent(),
                required GoalMode mode,
                Value<String?> linkedAccountId = const Value.absent(),
                required GoalStatus status,
                Value<String?> icon = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GoalTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                name: name,
                targetMinor: targetMinor,
                currencyCode: currencyCode,
                targetOn: targetOn,
                mode: mode,
                linkedAccountId: linkedAccountId,
                status: status,
                icon: icon,
                color: color,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$GoalTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                currencyCode = false,
                linkedAccountId = false,
                goalAllocationTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (goalAllocationTableRefs) db.goalAllocationTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable: $$GoalTableTableReferences
                                        ._profileIdTable(db),
                                    referencedColumn: $$GoalTableTableReferences
                                        ._profileIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }
                        if (currencyCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.currencyCode,
                                    referencedTable: $$GoalTableTableReferences
                                        ._currencyCodeTable(db),
                                    referencedColumn: $$GoalTableTableReferences
                                        ._currencyCodeTable(db)
                                        .code,
                                  )
                                  as T;
                        }
                        if (linkedAccountId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.linkedAccountId,
                                    referencedTable: $$GoalTableTableReferences
                                        ._linkedAccountIdTable(db),
                                    referencedColumn: $$GoalTableTableReferences
                                        ._linkedAccountIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (goalAllocationTableRefs)
                        await $_getPrefetchedData<
                          GoalRow,
                          $GoalTableTable,
                          GoalAllocationRow
                        >(
                          currentTable: table,
                          referencedTable: $$GoalTableTableReferences
                              ._goalAllocationTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$GoalTableTableReferences(
                                db,
                                table,
                                p0,
                              ).goalAllocationTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.goalId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$GoalTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $GoalTableTable,
      GoalRow,
      $$GoalTableTableFilterComposer,
      $$GoalTableTableOrderingComposer,
      $$GoalTableTableAnnotationComposer,
      $$GoalTableTableCreateCompanionBuilder,
      $$GoalTableTableUpdateCompanionBuilder,
      (GoalRow, $$GoalTableTableReferences),
      GoalRow,
      PrefetchHooks Function({
        bool profileId,
        bool currencyCode,
        bool linkedAccountId,
        bool goalAllocationTableRefs,
      })
    >;
typedef $$GoalAllocationTableTableCreateCompanionBuilder =
    GoalAllocationTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String goalId,
      required int amountMinor,
      required String occurredOn,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$GoalAllocationTableTableUpdateCompanionBuilder =
    GoalAllocationTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> goalId,
      Value<int> amountMinor,
      Value<String> occurredOn,
      Value<String?> note,
      Value<int> rowid,
    });

final class $$GoalAllocationTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $GoalAllocationTableTable,
          GoalAllocationRow
        > {
  $$GoalAllocationTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $GoalTableTable _goalIdTable(_$CentsyDatabase db) =>
      db.goalTable.createAlias('goal_allocations__goal_id__savings_goals__id');

  $$GoalTableTableProcessedTableManager get goalId {
    final $_column = $_itemColumn<String>('goal_id')!;

    final manager = $$GoalTableTableTableManager(
      $_db,
      $_db.goalTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_goalIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$GoalAllocationTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $GoalAllocationTableTable> {
  $$GoalAllocationTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  $$GoalTableTableFilterComposer get goalId {
    final $$GoalTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableFilterComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GoalAllocationTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $GoalAllocationTableTable> {
  $$GoalAllocationTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  $$GoalTableTableOrderingComposer get goalId {
    final $$GoalTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableOrderingComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GoalAllocationTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $GoalAllocationTableTable> {
  $$GoalAllocationTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  $$GoalTableTableAnnotationComposer get goalId {
    final $$GoalTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.goalTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GoalTableTableAnnotationComposer(
            $db: $db,
            $table: $db.goalTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GoalAllocationTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $GoalAllocationTableTable,
          GoalAllocationRow,
          $$GoalAllocationTableTableFilterComposer,
          $$GoalAllocationTableTableOrderingComposer,
          $$GoalAllocationTableTableAnnotationComposer,
          $$GoalAllocationTableTableCreateCompanionBuilder,
          $$GoalAllocationTableTableUpdateCompanionBuilder,
          (GoalAllocationRow, $$GoalAllocationTableTableReferences),
          GoalAllocationRow,
          PrefetchHooks Function({bool goalId})
        > {
  $$GoalAllocationTableTableTableManager(
    _$CentsyDatabase db,
    $GoalAllocationTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GoalAllocationTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GoalAllocationTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$GoalAllocationTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> goalId = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> occurredOn = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GoalAllocationTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                goalId: goalId,
                amountMinor: amountMinor,
                occurredOn: occurredOn,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String goalId,
                required int amountMinor,
                required String occurredOn,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GoalAllocationTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                goalId: goalId,
                amountMinor: amountMinor,
                occurredOn: occurredOn,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$GoalAllocationTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({goalId = false}) {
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
                    if (goalId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.goalId,
                                referencedTable:
                                    $$GoalAllocationTableTableReferences
                                        ._goalIdTable(db),
                                referencedColumn:
                                    $$GoalAllocationTableTableReferences
                                        ._goalIdTable(db)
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

typedef $$GoalAllocationTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $GoalAllocationTableTable,
      GoalAllocationRow,
      $$GoalAllocationTableTableFilterComposer,
      $$GoalAllocationTableTableOrderingComposer,
      $$GoalAllocationTableTableAnnotationComposer,
      $$GoalAllocationTableTableCreateCompanionBuilder,
      $$GoalAllocationTableTableUpdateCompanionBuilder,
      (GoalAllocationRow, $$GoalAllocationTableTableReferences),
      GoalAllocationRow,
      PrefetchHooks Function({bool goalId})
    >;
typedef $$DebtTableTableCreateCompanionBuilder =
    DebtTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String accountId,
      required DebtDirection direction,
      required String counterparty,
      Value<int?> interestRateBps,
      Value<String?> dueOn,
      Value<String?> notes,
      Value<int> rowid,
    });
typedef $$DebtTableTableUpdateCompanionBuilder =
    DebtTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> accountId,
      Value<DebtDirection> direction,
      Value<String> counterparty,
      Value<int?> interestRateBps,
      Value<String?> dueOn,
      Value<String?> notes,
      Value<int> rowid,
    });

final class $$DebtTableTableReferences
    extends BaseReferences<_$CentsyDatabase, $DebtTableTable, DebtRow> {
  $$DebtTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('debts__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountTableTable _accountIdTable(_$CentsyDatabase db) =>
      db.accountTable.createAlias('debts__account_id__accounts__id');

  $$AccountTableTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountTableTableTableManager(
      $_db,
      $_db.accountTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DebtTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $DebtTableTable> {
  $$DebtTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DebtDirection, DebtDirection, String>
  get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get interestRateBps => $composableBuilder(
    column: $table.interestRateBps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueOn => $composableBuilder(
    column: $table.dueOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableFilterComposer get accountId {
    final $$AccountTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableFilterComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DebtTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $DebtTableTable> {
  $$DebtTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get interestRateBps => $composableBuilder(
    column: $table.interestRateBps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueOn => $composableBuilder(
    column: $table.dueOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableOrderingComposer get accountId {
    final $$AccountTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableOrderingComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DebtTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $DebtTableTable> {
  $$DebtTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DebtDirection, String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => column,
  );

  GeneratedColumn<int> get interestRateBps => $composableBuilder(
    column: $table.interestRateBps,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dueOn =>
      $composableBuilder(column: $table.dueOn, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountTableTableAnnotationComposer get accountId {
    final $$AccountTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accountTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountTableTableAnnotationComposer(
            $db: $db,
            $table: $db.accountTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DebtTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $DebtTableTable,
          DebtRow,
          $$DebtTableTableFilterComposer,
          $$DebtTableTableOrderingComposer,
          $$DebtTableTableAnnotationComposer,
          $$DebtTableTableCreateCompanionBuilder,
          $$DebtTableTableUpdateCompanionBuilder,
          (DebtRow, $$DebtTableTableReferences),
          DebtRow,
          PrefetchHooks Function({bool profileId, bool accountId})
        > {
  $$DebtTableTableTableManager(_$CentsyDatabase db, $DebtTableTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DebtTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DebtTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DebtTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<DebtDirection> direction = const Value.absent(),
                Value<String> counterparty = const Value.absent(),
                Value<int?> interestRateBps = const Value.absent(),
                Value<String?> dueOn = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DebtTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                accountId: accountId,
                direction: direction,
                counterparty: counterparty,
                interestRateBps: interestRateBps,
                dueOn: dueOn,
                notes: notes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String accountId,
                required DebtDirection direction,
                required String counterparty,
                Value<int?> interestRateBps = const Value.absent(),
                Value<String?> dueOn = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DebtTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                accountId: accountId,
                direction: direction,
                counterparty: counterparty,
                interestRateBps: interestRateBps,
                dueOn: dueOn,
                notes: notes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DebtTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({profileId = false, accountId = false}) {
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
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable: $$DebtTableTableReferences
                                    ._profileIdTable(db),
                                referencedColumn: $$DebtTableTableReferences
                                    ._profileIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (accountId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.accountId,
                                referencedTable: $$DebtTableTableReferences
                                    ._accountIdTable(db),
                                referencedColumn: $$DebtTableTableReferences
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

typedef $$DebtTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $DebtTableTable,
      DebtRow,
      $$DebtTableTableFilterComposer,
      $$DebtTableTableOrderingComposer,
      $$DebtTableTableAnnotationComposer,
      $$DebtTableTableCreateCompanionBuilder,
      $$DebtTableTableUpdateCompanionBuilder,
      (DebtRow, $$DebtTableTableReferences),
      DebtRow,
      PrefetchHooks Function({bool profileId, bool accountId})
    >;
typedef $$ExchangeRateTableTableCreateCompanionBuilder =
    ExchangeRateTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String baseCode,
      required String quoteCode,
      required String rate,
      required String asOf,
      Value<String> source,
      Value<int> rowid,
    });
typedef $$ExchangeRateTableTableUpdateCompanionBuilder =
    ExchangeRateTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> baseCode,
      Value<String> quoteCode,
      Value<String> rate,
      Value<String> asOf,
      Value<String> source,
      Value<int> rowid,
    });

final class $$ExchangeRateTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $ExchangeRateTableTable,
          ExchangeRateRow
        > {
  $$ExchangeRateTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('exchange_rates__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _baseCodeTable(_$CentsyDatabase db) => db
      .currencyTable
      .createAlias('exchange_rates__base_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get baseCode {
    final $_column = $_itemColumn<String>('base_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_baseCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CurrencyTableTable _quoteCodeTable(_$CentsyDatabase db) => db
      .currencyTable
      .createAlias('exchange_rates__quote_code__currencies__code');

  $$CurrencyTableTableProcessedTableManager get quoteCode {
    final $_column = $_itemColumn<String>('quote_code')!;

    final manager = $$CurrencyTableTableTableManager(
      $_db,
      $_db.currencyTable,
    ).filter((f) => f.code.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_quoteCodeTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExchangeRateTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $ExchangeRateTableTable> {
  $$ExchangeRateTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rate => $composableBuilder(
    column: $table.rate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get asOf => $composableBuilder(
    column: $table.asOf,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get baseCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baseCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableFilterComposer get quoteCode {
    final $$CurrencyTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableFilterComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExchangeRateTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $ExchangeRateTableTable> {
  $$ExchangeRateTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rate => $composableBuilder(
    column: $table.rate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get asOf => $composableBuilder(
    column: $table.asOf,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get baseCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baseCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableOrderingComposer get quoteCode {
    final $$CurrencyTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableOrderingComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExchangeRateTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $ExchangeRateTableTable> {
  $$ExchangeRateTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rate =>
      $composableBuilder(column: $table.rate, builder: (column) => column);

  GeneratedColumn<String> get asOf =>
      $composableBuilder(column: $table.asOf, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get baseCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baseCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CurrencyTableTableAnnotationComposer get quoteCode {
    final $$CurrencyTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteCode,
      referencedTable: $db.currencyTable,
      getReferencedColumn: (t) => t.code,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CurrencyTableTableAnnotationComposer(
            $db: $db,
            $table: $db.currencyTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExchangeRateTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $ExchangeRateTableTable,
          ExchangeRateRow,
          $$ExchangeRateTableTableFilterComposer,
          $$ExchangeRateTableTableOrderingComposer,
          $$ExchangeRateTableTableAnnotationComposer,
          $$ExchangeRateTableTableCreateCompanionBuilder,
          $$ExchangeRateTableTableUpdateCompanionBuilder,
          (ExchangeRateRow, $$ExchangeRateTableTableReferences),
          ExchangeRateRow,
          PrefetchHooks Function({
            bool profileId,
            bool baseCode,
            bool quoteCode,
          })
        > {
  $$ExchangeRateTableTableTableManager(
    _$CentsyDatabase db,
    $ExchangeRateTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExchangeRateTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExchangeRateTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExchangeRateTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> baseCode = const Value.absent(),
                Value<String> quoteCode = const Value.absent(),
                Value<String> rate = const Value.absent(),
                Value<String> asOf = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExchangeRateTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                baseCode: baseCode,
                quoteCode: quoteCode,
                rate: rate,
                asOf: asOf,
                source: source,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String baseCode,
                required String quoteCode,
                required String rate,
                required String asOf,
                Value<String> source = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExchangeRateTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                baseCode: baseCode,
                quoteCode: quoteCode,
                rate: rate,
                asOf: asOf,
                source: source,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ExchangeRateTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({profileId = false, baseCode = false, quoteCode = false}) {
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$ExchangeRateTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$ExchangeRateTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (baseCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.baseCode,
                                    referencedTable:
                                        $$ExchangeRateTableTableReferences
                                            ._baseCodeTable(db),
                                    referencedColumn:
                                        $$ExchangeRateTableTableReferences
                                            ._baseCodeTable(db)
                                            .code,
                                  )
                                  as T;
                        }
                        if (quoteCode) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.quoteCode,
                                    referencedTable:
                                        $$ExchangeRateTableTableReferences
                                            ._quoteCodeTable(db),
                                    referencedColumn:
                                        $$ExchangeRateTableTableReferences
                                            ._quoteCodeTable(db)
                                            .code,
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

typedef $$ExchangeRateTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $ExchangeRateTableTable,
      ExchangeRateRow,
      $$ExchangeRateTableTableFilterComposer,
      $$ExchangeRateTableTableOrderingComposer,
      $$ExchangeRateTableTableAnnotationComposer,
      $$ExchangeRateTableTableCreateCompanionBuilder,
      $$ExchangeRateTableTableUpdateCompanionBuilder,
      (ExchangeRateRow, $$ExchangeRateTableTableReferences),
      ExchangeRateRow,
      PrefetchHooks Function({bool profileId, bool baseCode, bool quoteCode})
    >;
typedef $$AttachmentTableTableCreateCompanionBuilder =
    AttachmentTableCompanion Function({
      required String id,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      required String profileId,
      required String transactionId,
      required String fileName,
      required String mimeType,
      required int sizeBytes,
      required String sha256,
      Value<String?> remoteKey,
      Value<String> uploadState,
      Value<int> rowid,
    });
typedef $$AttachmentTableTableUpdateCompanionBuilder =
    AttachmentTableCompanion Function({
      Value<String> id,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> version,
      Value<int?> serverVersion,
      Value<String> profileId,
      Value<String> transactionId,
      Value<String> fileName,
      Value<String> mimeType,
      Value<int> sizeBytes,
      Value<String> sha256,
      Value<String?> remoteKey,
      Value<String> uploadState,
      Value<int> rowid,
    });

final class $$AttachmentTableTableReferences
    extends
        BaseReferences<_$CentsyDatabase, $AttachmentTableTable, AttachmentRow> {
  $$AttachmentTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProfileTableTable _profileIdTable(_$CentsyDatabase db) =>
      db.profileTable.createAlias('attachments__profile_id__profiles__id');

  $$ProfileTableTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<String>('profile_id')!;

    final manager = $$ProfileTableTableTableManager(
      $_db,
      $_db.profileTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TransactionTableTable _transactionIdTable(_$CentsyDatabase db) => db
      .transactionTable
      .createAlias('attachments__transaction_id__transactions__id');

  $$TransactionTableTableProcessedTableManager get transactionId {
    final $_column = $_itemColumn<String>('transaction_id')!;

    final manager = $$TransactionTableTableTableManager(
      $_db,
      $_db.transactionTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_transactionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $AttachmentContentTableTable,
    List<AttachmentContentRow>
  >
  _attachmentContentTableRefsTable(_$CentsyDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.attachmentContentTable,
        aliasName: 'attachments__id__attachment_contents__attachment_id',
      );

  $$AttachmentContentTableTableProcessedTableManager
  get attachmentContentTableRefs {
    final manager = $$AttachmentContentTableTableTableManager(
      $_db,
      $_db.attachmentContentTable,
    ).filter((f) => f.attachmentId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _attachmentContentTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AttachmentTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $AttachmentTableTable> {
  $$AttachmentTableTableFilterComposer({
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

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteKey => $composableBuilder(
    column: $table.remoteKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnFilters(column),
  );

  $$ProfileTableTableFilterComposer get profileId {
    final $$ProfileTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableFilterComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TransactionTableTableFilterComposer get transactionId {
    final $$TransactionTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transactionId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableFilterComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> attachmentContentTableRefs(
    Expression<bool> Function($$AttachmentContentTableTableFilterComposer f) f,
  ) {
    final $$AttachmentContentTableTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.attachmentContentTable,
          getReferencedColumn: (t) => t.attachmentId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AttachmentContentTableTableFilterComposer(
                $db: $db,
                $table: $db.attachmentContentTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$AttachmentTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $AttachmentTableTable> {
  $$AttachmentTableTableOrderingComposer({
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

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteKey => $composableBuilder(
    column: $table.remoteKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProfileTableTableOrderingComposer get profileId {
    final $$ProfileTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableOrderingComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TransactionTableTableOrderingComposer get transactionId {
    final $$TransactionTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transactionId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableOrderingComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $AttachmentTableTable> {
  $$AttachmentTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get remoteKey =>
      $composableBuilder(column: $table.remoteKey, builder: (column) => column);

  GeneratedColumn<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => column,
  );

  $$ProfileTableTableAnnotationComposer get profileId {
    final $$ProfileTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.profileTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileTableTableAnnotationComposer(
            $db: $db,
            $table: $db.profileTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TransactionTableTableAnnotationComposer get transactionId {
    final $$TransactionTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transactionId,
      referencedTable: $db.transactionTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionTableTableAnnotationComposer(
            $db: $db,
            $table: $db.transactionTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> attachmentContentTableRefs<T extends Object>(
    Expression<T> Function($$AttachmentContentTableTableAnnotationComposer a) f,
  ) {
    final $$AttachmentContentTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.attachmentContentTable,
          getReferencedColumn: (t) => t.attachmentId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AttachmentContentTableTableAnnotationComposer(
                $db: $db,
                $table: $db.attachmentContentTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$AttachmentTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $AttachmentTableTable,
          AttachmentRow,
          $$AttachmentTableTableFilterComposer,
          $$AttachmentTableTableOrderingComposer,
          $$AttachmentTableTableAnnotationComposer,
          $$AttachmentTableTableCreateCompanionBuilder,
          $$AttachmentTableTableUpdateCompanionBuilder,
          (AttachmentRow, $$AttachmentTableTableReferences),
          AttachmentRow,
          PrefetchHooks Function({
            bool profileId,
            bool transactionId,
            bool attachmentContentTableRefs,
          })
        > {
  $$AttachmentTableTableTableManager(
    _$CentsyDatabase db,
    $AttachmentTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttachmentTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttachmentTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttachmentTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> profileId = const Value.absent(),
                Value<String> transactionId = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String?> remoteKey = const Value.absent(),
                Value<String> uploadState = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentTableCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                transactionId: transactionId,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                sha256: sha256,
                remoteKey: remoteKey,
                uploadState: uploadState,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                required String profileId,
                required String transactionId,
                required String fileName,
                required String mimeType,
                required int sizeBytes,
                required String sha256,
                Value<String?> remoteKey = const Value.absent(),
                Value<String> uploadState = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentTableCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                version: version,
                serverVersion: serverVersion,
                profileId: profileId,
                transactionId: transactionId,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                sha256: sha256,
                remoteKey: remoteKey,
                uploadState: uploadState,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AttachmentTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileId = false,
                transactionId = false,
                attachmentContentTableRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (attachmentContentTableRefs) db.attachmentContentTable,
                  ],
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
                        if (profileId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.profileId,
                                    referencedTable:
                                        $$AttachmentTableTableReferences
                                            ._profileIdTable(db),
                                    referencedColumn:
                                        $$AttachmentTableTableReferences
                                            ._profileIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (transactionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.transactionId,
                                    referencedTable:
                                        $$AttachmentTableTableReferences
                                            ._transactionIdTable(db),
                                    referencedColumn:
                                        $$AttachmentTableTableReferences
                                            ._transactionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (attachmentContentTableRefs)
                        await $_getPrefetchedData<
                          AttachmentRow,
                          $AttachmentTableTable,
                          AttachmentContentRow
                        >(
                          currentTable: table,
                          referencedTable: $$AttachmentTableTableReferences
                              ._attachmentContentTableRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AttachmentTableTableReferences(
                                db,
                                table,
                                p0,
                              ).attachmentContentTableRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.attachmentId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$AttachmentTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $AttachmentTableTable,
      AttachmentRow,
      $$AttachmentTableTableFilterComposer,
      $$AttachmentTableTableOrderingComposer,
      $$AttachmentTableTableAnnotationComposer,
      $$AttachmentTableTableCreateCompanionBuilder,
      $$AttachmentTableTableUpdateCompanionBuilder,
      (AttachmentRow, $$AttachmentTableTableReferences),
      AttachmentRow,
      PrefetchHooks Function({
        bool profileId,
        bool transactionId,
        bool attachmentContentTableRefs,
      })
    >;
typedef $$AttachmentContentTableTableCreateCompanionBuilder =
    AttachmentContentTableCompanion Function({
      required String attachmentId,
      required Uint8List bytes,
      Value<int> rowid,
    });
typedef $$AttachmentContentTableTableUpdateCompanionBuilder =
    AttachmentContentTableCompanion Function({
      Value<String> attachmentId,
      Value<Uint8List> bytes,
      Value<int> rowid,
    });

final class $$AttachmentContentTableTableReferences
    extends
        BaseReferences<
          _$CentsyDatabase,
          $AttachmentContentTableTable,
          AttachmentContentRow
        > {
  $$AttachmentContentTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $AttachmentTableTable _attachmentIdTable(_$CentsyDatabase db) => db
      .attachmentTable
      .createAlias('attachment_contents__attachment_id__attachments__id');

  $$AttachmentTableTableProcessedTableManager get attachmentId {
    final $_column = $_itemColumn<String>('attachment_id')!;

    final manager = $$AttachmentTableTableTableManager(
      $_db,
      $_db.attachmentTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_attachmentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AttachmentContentTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $AttachmentContentTableTable> {
  $$AttachmentContentTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  $$AttachmentTableTableFilterComposer get attachmentId {
    final $$AttachmentTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.attachmentId,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableFilterComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentContentTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $AttachmentContentTableTable> {
  $$AttachmentContentTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<Uint8List> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  $$AttachmentTableTableOrderingComposer get attachmentId {
    final $$AttachmentTableTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.attachmentId,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableOrderingComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentContentTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $AttachmentContentTableTable> {
  $$AttachmentContentTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<Uint8List> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  $$AttachmentTableTableAnnotationComposer get attachmentId {
    final $$AttachmentTableTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.attachmentId,
      referencedTable: $db.attachmentTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentTableTableAnnotationComposer(
            $db: $db,
            $table: $db.attachmentTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentContentTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $AttachmentContentTableTable,
          AttachmentContentRow,
          $$AttachmentContentTableTableFilterComposer,
          $$AttachmentContentTableTableOrderingComposer,
          $$AttachmentContentTableTableAnnotationComposer,
          $$AttachmentContentTableTableCreateCompanionBuilder,
          $$AttachmentContentTableTableUpdateCompanionBuilder,
          (AttachmentContentRow, $$AttachmentContentTableTableReferences),
          AttachmentContentRow,
          PrefetchHooks Function({bool attachmentId})
        > {
  $$AttachmentContentTableTableTableManager(
    _$CentsyDatabase db,
    $AttachmentContentTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttachmentContentTableTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$AttachmentContentTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AttachmentContentTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> attachmentId = const Value.absent(),
                Value<Uint8List> bytes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentContentTableCompanion(
                attachmentId: attachmentId,
                bytes: bytes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String attachmentId,
                required Uint8List bytes,
                Value<int> rowid = const Value.absent(),
              }) => AttachmentContentTableCompanion.insert(
                attachmentId: attachmentId,
                bytes: bytes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AttachmentContentTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({attachmentId = false}) {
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
                    if (attachmentId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.attachmentId,
                                referencedTable:
                                    $$AttachmentContentTableTableReferences
                                        ._attachmentIdTable(db),
                                referencedColumn:
                                    $$AttachmentContentTableTableReferences
                                        ._attachmentIdTable(db)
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

typedef $$AttachmentContentTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $AttachmentContentTableTable,
      AttachmentContentRow,
      $$AttachmentContentTableTableFilterComposer,
      $$AttachmentContentTableTableOrderingComposer,
      $$AttachmentContentTableTableAnnotationComposer,
      $$AttachmentContentTableTableCreateCompanionBuilder,
      $$AttachmentContentTableTableUpdateCompanionBuilder,
      (AttachmentContentRow, $$AttachmentContentTableTableReferences),
      AttachmentContentRow,
      PrefetchHooks Function({bool attachmentId})
    >;
typedef $$AppSettingTableTableCreateCompanionBuilder =
    AppSettingTableCompanion Function({
      required String key,
      required String scope,
      required String value,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$AppSettingTableTableUpdateCompanionBuilder =
    AppSettingTableCompanion Function({
      Value<String> key,
      Value<String> scope,
      Value<String> value,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$AppSettingTableTableFilterComposer
    extends Composer<_$CentsyDatabase, $AppSettingTableTable> {
  $$AppSettingTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingTableTableOrderingComposer
    extends Composer<_$CentsyDatabase, $AppSettingTableTable> {
  $$AppSettingTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingTableTableAnnotationComposer
    extends Composer<_$CentsyDatabase, $AppSettingTableTable> {
  $$AppSettingTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AppSettingTableTableTableManager
    extends
        RootTableManager<
          _$CentsyDatabase,
          $AppSettingTableTable,
          AppSettingRow,
          $$AppSettingTableTableFilterComposer,
          $$AppSettingTableTableOrderingComposer,
          $$AppSettingTableTableAnnotationComposer,
          $$AppSettingTableTableCreateCompanionBuilder,
          $$AppSettingTableTableUpdateCompanionBuilder,
          (
            AppSettingRow,
            BaseReferences<
              _$CentsyDatabase,
              $AppSettingTableTable,
              AppSettingRow
            >,
          ),
          AppSettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingTableTableTableManager(
    _$CentsyDatabase db,
    $AppSettingTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingTableCompanion(
                key: key,
                scope: scope,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String scope,
                required String value,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingTableCompanion.insert(
                key: key,
                scope: scope,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingTableTableProcessedTableManager =
    ProcessedTableManager<
      _$CentsyDatabase,
      $AppSettingTableTable,
      AppSettingRow,
      $$AppSettingTableTableFilterComposer,
      $$AppSettingTableTableOrderingComposer,
      $$AppSettingTableTableAnnotationComposer,
      $$AppSettingTableTableCreateCompanionBuilder,
      $$AppSettingTableTableUpdateCompanionBuilder,
      (
        AppSettingRow,
        BaseReferences<_$CentsyDatabase, $AppSettingTableTable, AppSettingRow>,
      ),
      AppSettingRow,
      PrefetchHooks Function()
    >;

class $CentsyDatabaseManager {
  final _$CentsyDatabase _db;
  $CentsyDatabaseManager(this._db);
  $$CurrencyTableTableTableManager get currencyTable =>
      $$CurrencyTableTableTableManager(_db, _db.currencyTable);
  $$ProfileTableTableTableManager get profileTable =>
      $$ProfileTableTableTableManager(_db, _db.profileTable);
  $$AccountTableTableTableManager get accountTable =>
      $$AccountTableTableTableManager(_db, _db.accountTable);
  $$CategoryTableTableTableManager get categoryTable =>
      $$CategoryTableTableTableManager(_db, _db.categoryTable);
  $$RecurringTemplateTableTableTableManager get recurringTemplateTable =>
      $$RecurringTemplateTableTableTableManager(
        _db,
        _db.recurringTemplateTable,
      );
  $$TransactionTableTableTableManager get transactionTable =>
      $$TransactionTableTableTableManager(_db, _db.transactionTable);
  $$ReconciliationTableTableTableManager get reconciliationTable =>
      $$ReconciliationTableTableTableManager(_db, _db.reconciliationTable);
  $$LedgerEntryTableTableTableManager get ledgerEntryTable =>
      $$LedgerEntryTableTableTableManager(_db, _db.ledgerEntryTable);
  $$BudgetTableTableTableManager get budgetTable =>
      $$BudgetTableTableTableManager(_db, _db.budgetTable);
  $$BudgetLineTableTableTableManager get budgetLineTable =>
      $$BudgetLineTableTableTableManager(_db, _db.budgetLineTable);
  $$GoalTableTableTableManager get goalTable =>
      $$GoalTableTableTableManager(_db, _db.goalTable);
  $$GoalAllocationTableTableTableManager get goalAllocationTable =>
      $$GoalAllocationTableTableTableManager(_db, _db.goalAllocationTable);
  $$DebtTableTableTableManager get debtTable =>
      $$DebtTableTableTableManager(_db, _db.debtTable);
  $$ExchangeRateTableTableTableManager get exchangeRateTable =>
      $$ExchangeRateTableTableTableManager(_db, _db.exchangeRateTable);
  $$AttachmentTableTableTableManager get attachmentTable =>
      $$AttachmentTableTableTableManager(_db, _db.attachmentTable);
  $$AttachmentContentTableTableTableManager get attachmentContentTable =>
      $$AttachmentContentTableTableTableManager(
        _db,
        _db.attachmentContentTable,
      );
  $$AppSettingTableTableTableManager get appSettingTable =>
      $$AppSettingTableTableTableManager(_db, _db.appSettingTable);
}
