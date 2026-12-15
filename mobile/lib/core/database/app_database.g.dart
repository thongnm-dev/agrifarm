// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $FarmsTable extends Farms with TableInfo<$FarmsTable, Farm> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FarmsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  @override
  List<GeneratedColumn> get $columns => [id, name, role, serverVersion];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'farms';
  @override
  VerificationContext validateIntegrity(
    Insertable<Farm> instance, {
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
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Farm map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Farm(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
    );
  }

  @override
  $FarmsTable createAlias(String alias) {
    return $FarmsTable(attachedDatabase, alias);
  }
}

class Farm extends DataClass implements Insertable<Farm> {
  final String id;
  final String name;
  final String role;
  final int? serverVersion;
  const Farm({
    required this.id,
    required this.name,
    required this.role,
    this.serverVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['role'] = Variable<String>(role);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    return map;
  }

  FarmsCompanion toCompanion(bool nullToAbsent) {
    return FarmsCompanion(
      id: Value(id),
      name: Value(name),
      role: Value(role),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
    );
  }

  factory Farm.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Farm(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      role: serializer.fromJson<String>(json['role']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'role': serializer.toJson<String>(role),
      'serverVersion': serializer.toJson<int?>(serverVersion),
    };
  }

  Farm copyWith({
    String? id,
    String? name,
    String? role,
    Value<int?> serverVersion = const Value.absent(),
  }) => Farm(
    id: id ?? this.id,
    name: name ?? this.name,
    role: role ?? this.role,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
  );
  Farm copyWithCompanion(FarmsCompanion data) {
    return Farm(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      role: data.role.present ? data.role.value : this.role,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Farm(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('role: $role, ')
          ..write('serverVersion: $serverVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, role, serverVersion);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Farm &&
          other.id == this.id &&
          other.name == this.name &&
          other.role == this.role &&
          other.serverVersion == this.serverVersion);
}

class FarmsCompanion extends UpdateCompanion<Farm> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> role;
  final Value<int?> serverVersion;
  final Value<int> rowid;
  const FarmsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.role = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FarmsCompanion.insert({
    required String id,
    required String name,
    required String role,
    this.serverVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       role = Value(role);
  static Insertable<Farm> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? role,
    Expression<int>? serverVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (role != null) 'role': role,
      if (serverVersion != null) 'server_version': serverVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FarmsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? role,
    Value<int?>? serverVersion,
    Value<int>? rowid,
  }) {
    return FarmsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      serverVersion: serverVersion ?? this.serverVersion,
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
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FarmsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('role: $role, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OrchardsTable extends Orchards with TableInfo<$OrchardsTable, Orchard> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OrchardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _farmIdMeta = const VerificationMeta('farmId');
  @override
  late final GeneratedColumn<String> farmId = GeneratedColumn<String>(
    'farm_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _syncStateMeta = const VerificationMeta(
    'syncState',
  );
  @override
  late final GeneratedColumn<String> syncState = GeneratedColumn<String>(
    'sync_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING'),
  );
  static const VerificationMeta _localUpdatedAtMeta = const VerificationMeta(
    'localUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> localUpdatedAt =
      GeneratedColumn<DateTime>(
        'local_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
        defaultValue: currentDateAndTime,
      );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _plantingAreaCodeMeta = const VerificationMeta(
    'plantingAreaCode',
  );
  @override
  late final GeneratedColumn<String> plantingAreaCode = GeneratedColumn<String>(
    'planting_area_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _areaHaMeta = const VerificationMeta('areaHa');
  @override
  late final GeneratedColumn<String> areaHa = GeneratedColumn<String>(
    'area_ha',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _plantedOnMeta = const VerificationMeta(
    'plantedOn',
  );
  @override
  late final GeneratedColumn<String> plantedOn = GeneratedColumn<String>(
    'planted_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('ACTIVE'),
  );
  static const VerificationMeta _displayStatusMeta = const VerificationMeta(
    'displayStatus',
  );
  @override
  late final GeneratedColumn<String> displayStatus = GeneratedColumn<String>(
    'display_status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _blockCountMeta = const VerificationMeta(
    'blockCount',
  );
  @override
  late final GeneratedColumn<int> blockCount = GeneratedColumn<int>(
    'block_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _treeCountMeta = const VerificationMeta(
    'treeCount',
  );
  @override
  late final GeneratedColumn<int> treeCount = GeneratedColumn<int>(
    'tree_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bearingCountMeta = const VerificationMeta(
    'bearingCount',
  );
  @override
  late final GeneratedColumn<int> bearingCount = GeneratedColumn<int>(
    'bearing_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    code,
    name,
    plantingAreaCode,
    areaHa,
    plantedOn,
    address,
    notes,
    status,
    displayStatus,
    blockCount,
    treeCount,
    bearingCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'orchards';
  @override
  VerificationContext validateIntegrity(
    Insertable<Orchard> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('farm_id')) {
      context.handle(
        _farmIdMeta,
        farmId.isAcceptableOrUnknown(data['farm_id']!, _farmIdMeta),
      );
    } else if (isInserting) {
      context.missing(_farmIdMeta);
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
    if (data.containsKey('sync_state')) {
      context.handle(
        _syncStateMeta,
        syncState.isAcceptableOrUnknown(data['sync_state']!, _syncStateMeta),
      );
    }
    if (data.containsKey('local_updated_at')) {
      context.handle(
        _localUpdatedAtMeta,
        localUpdatedAt.isAcceptableOrUnknown(
          data['local_updated_at']!,
          _localUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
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
    if (data.containsKey('planting_area_code')) {
      context.handle(
        _plantingAreaCodeMeta,
        plantingAreaCode.isAcceptableOrUnknown(
          data['planting_area_code']!,
          _plantingAreaCodeMeta,
        ),
      );
    }
    if (data.containsKey('area_ha')) {
      context.handle(
        _areaHaMeta,
        areaHa.isAcceptableOrUnknown(data['area_ha']!, _areaHaMeta),
      );
    }
    if (data.containsKey('planted_on')) {
      context.handle(
        _plantedOnMeta,
        plantedOn.isAcceptableOrUnknown(data['planted_on']!, _plantedOnMeta),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('display_status')) {
      context.handle(
        _displayStatusMeta,
        displayStatus.isAcceptableOrUnknown(
          data['display_status']!,
          _displayStatusMeta,
        ),
      );
    }
    if (data.containsKey('block_count')) {
      context.handle(
        _blockCountMeta,
        blockCount.isAcceptableOrUnknown(data['block_count']!, _blockCountMeta),
      );
    }
    if (data.containsKey('tree_count')) {
      context.handle(
        _treeCountMeta,
        treeCount.isAcceptableOrUnknown(data['tree_count']!, _treeCountMeta),
      );
    }
    if (data.containsKey('bearing_count')) {
      context.handle(
        _bearingCountMeta,
        bearingCount.isAcceptableOrUnknown(
          data['bearing_count']!,
          _bearingCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Orchard map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Orchard(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      farmId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}farm_id'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      syncState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_state'],
      )!,
      localUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}local_updated_at'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      plantingAreaCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}planting_area_code'],
      ),
      areaHa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_ha'],
      ),
      plantedOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}planted_on'],
      ),
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      displayStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_status'],
      ),
      blockCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}block_count'],
      )!,
      treeCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tree_count'],
      )!,
      bearingCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bearing_count'],
      )!,
    );
  }

  @override
  $OrchardsTable createAlias(String alias) {
    return $OrchardsTable(attachedDatabase, alias);
  }
}

class Orchard extends DataClass implements Insertable<Orchard> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;
  final String? code;
  final String name;
  final String? plantingAreaCode;

  /// Số thập phân lưu dạng chuỗi để không mất độ chính xác.
  final String? areaHa;
  final String? plantedOn;
  final String? address;
  final String? notes;
  final String status;

  /// Trạng thái hiển thị do server tính; null khi chưa đồng bộ.
  final String? displayStatus;
  final int blockCount;
  final int treeCount;
  final int bearingCount;
  const Orchard({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    this.code,
    required this.name,
    this.plantingAreaCode,
    this.areaHa,
    this.plantedOn,
    this.address,
    this.notes,
    required this.status,
    this.displayStatus,
    required this.blockCount,
    required this.treeCount,
    required this.bearingCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['farm_id'] = Variable<String>(farmId);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['sync_state'] = Variable<String>(syncState);
    map['local_updated_at'] = Variable<DateTime>(localUpdatedAt);
    if (!nullToAbsent || code != null) {
      map['code'] = Variable<String>(code);
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || plantingAreaCode != null) {
      map['planting_area_code'] = Variable<String>(plantingAreaCode);
    }
    if (!nullToAbsent || areaHa != null) {
      map['area_ha'] = Variable<String>(areaHa);
    }
    if (!nullToAbsent || plantedOn != null) {
      map['planted_on'] = Variable<String>(plantedOn);
    }
    if (!nullToAbsent || address != null) {
      map['address'] = Variable<String>(address);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || displayStatus != null) {
      map['display_status'] = Variable<String>(displayStatus);
    }
    map['block_count'] = Variable<int>(blockCount);
    map['tree_count'] = Variable<int>(treeCount);
    map['bearing_count'] = Variable<int>(bearingCount);
    return map;
  }

  OrchardsCompanion toCompanion(bool nullToAbsent) {
    return OrchardsCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      code: code == null && nullToAbsent ? const Value.absent() : Value(code),
      name: Value(name),
      plantingAreaCode: plantingAreaCode == null && nullToAbsent
          ? const Value.absent()
          : Value(plantingAreaCode),
      areaHa: areaHa == null && nullToAbsent
          ? const Value.absent()
          : Value(areaHa),
      plantedOn: plantedOn == null && nullToAbsent
          ? const Value.absent()
          : Value(plantedOn),
      address: address == null && nullToAbsent
          ? const Value.absent()
          : Value(address),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      status: Value(status),
      displayStatus: displayStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(displayStatus),
      blockCount: Value(blockCount),
      treeCount: Value(treeCount),
      bearingCount: Value(bearingCount),
    );
  }

  factory Orchard.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Orchard(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      code: serializer.fromJson<String?>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      plantingAreaCode: serializer.fromJson<String?>(json['plantingAreaCode']),
      areaHa: serializer.fromJson<String?>(json['areaHa']),
      plantedOn: serializer.fromJson<String?>(json['plantedOn']),
      address: serializer.fromJson<String?>(json['address']),
      notes: serializer.fromJson<String?>(json['notes']),
      status: serializer.fromJson<String>(json['status']),
      displayStatus: serializer.fromJson<String?>(json['displayStatus']),
      blockCount: serializer.fromJson<int>(json['blockCount']),
      treeCount: serializer.fromJson<int>(json['treeCount']),
      bearingCount: serializer.fromJson<int>(json['bearingCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'farmId': serializer.toJson<String>(farmId),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'syncState': serializer.toJson<String>(syncState),
      'localUpdatedAt': serializer.toJson<DateTime>(localUpdatedAt),
      'code': serializer.toJson<String?>(code),
      'name': serializer.toJson<String>(name),
      'plantingAreaCode': serializer.toJson<String?>(plantingAreaCode),
      'areaHa': serializer.toJson<String?>(areaHa),
      'plantedOn': serializer.toJson<String?>(plantedOn),
      'address': serializer.toJson<String?>(address),
      'notes': serializer.toJson<String?>(notes),
      'status': serializer.toJson<String>(status),
      'displayStatus': serializer.toJson<String?>(displayStatus),
      'blockCount': serializer.toJson<int>(blockCount),
      'treeCount': serializer.toJson<int>(treeCount),
      'bearingCount': serializer.toJson<int>(bearingCount),
    };
  }

  Orchard copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    Value<String?> code = const Value.absent(),
    String? name,
    Value<String?> plantingAreaCode = const Value.absent(),
    Value<String?> areaHa = const Value.absent(),
    Value<String?> plantedOn = const Value.absent(),
    Value<String?> address = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    String? status,
    Value<String?> displayStatus = const Value.absent(),
    int? blockCount,
    int? treeCount,
    int? bearingCount,
  }) => Orchard(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    code: code.present ? code.value : this.code,
    name: name ?? this.name,
    plantingAreaCode: plantingAreaCode.present
        ? plantingAreaCode.value
        : this.plantingAreaCode,
    areaHa: areaHa.present ? areaHa.value : this.areaHa,
    plantedOn: plantedOn.present ? plantedOn.value : this.plantedOn,
    address: address.present ? address.value : this.address,
    notes: notes.present ? notes.value : this.notes,
    status: status ?? this.status,
    displayStatus: displayStatus.present
        ? displayStatus.value
        : this.displayStatus,
    blockCount: blockCount ?? this.blockCount,
    treeCount: treeCount ?? this.treeCount,
    bearingCount: bearingCount ?? this.bearingCount,
  );
  Orchard copyWithCompanion(OrchardsCompanion data) {
    return Orchard(
      id: data.id.present ? data.id.value : this.id,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      localUpdatedAt: data.localUpdatedAt.present
          ? data.localUpdatedAt.value
          : this.localUpdatedAt,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      plantingAreaCode: data.plantingAreaCode.present
          ? data.plantingAreaCode.value
          : this.plantingAreaCode,
      areaHa: data.areaHa.present ? data.areaHa.value : this.areaHa,
      plantedOn: data.plantedOn.present ? data.plantedOn.value : this.plantedOn,
      address: data.address.present ? data.address.value : this.address,
      notes: data.notes.present ? data.notes.value : this.notes,
      status: data.status.present ? data.status.value : this.status,
      displayStatus: data.displayStatus.present
          ? data.displayStatus.value
          : this.displayStatus,
      blockCount: data.blockCount.present
          ? data.blockCount.value
          : this.blockCount,
      treeCount: data.treeCount.present ? data.treeCount.value : this.treeCount,
      bearingCount: data.bearingCount.present
          ? data.bearingCount.value
          : this.bearingCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Orchard(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('plantingAreaCode: $plantingAreaCode, ')
          ..write('areaHa: $areaHa, ')
          ..write('plantedOn: $plantedOn, ')
          ..write('address: $address, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('displayStatus: $displayStatus, ')
          ..write('blockCount: $blockCount, ')
          ..write('treeCount: $treeCount, ')
          ..write('bearingCount: $bearingCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    code,
    name,
    plantingAreaCode,
    areaHa,
    plantedOn,
    address,
    notes,
    status,
    displayStatus,
    blockCount,
    treeCount,
    bearingCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Orchard &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.code == this.code &&
          other.name == this.name &&
          other.plantingAreaCode == this.plantingAreaCode &&
          other.areaHa == this.areaHa &&
          other.plantedOn == this.plantedOn &&
          other.address == this.address &&
          other.notes == this.notes &&
          other.status == this.status &&
          other.displayStatus == this.displayStatus &&
          other.blockCount == this.blockCount &&
          other.treeCount == this.treeCount &&
          other.bearingCount == this.bearingCount);
}

class OrchardsCompanion extends UpdateCompanion<Orchard> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String?> code;
  final Value<String> name;
  final Value<String?> plantingAreaCode;
  final Value<String?> areaHa;
  final Value<String?> plantedOn;
  final Value<String?> address;
  final Value<String?> notes;
  final Value<String> status;
  final Value<String?> displayStatus;
  final Value<int> blockCount;
  final Value<int> treeCount;
  final Value<int> bearingCount;
  final Value<int> rowid;
  const OrchardsCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.plantingAreaCode = const Value.absent(),
    this.areaHa = const Value.absent(),
    this.plantedOn = const Value.absent(),
    this.address = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.displayStatus = const Value.absent(),
    this.blockCount = const Value.absent(),
    this.treeCount = const Value.absent(),
    this.bearingCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OrchardsCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.code = const Value.absent(),
    required String name,
    this.plantingAreaCode = const Value.absent(),
    this.areaHa = const Value.absent(),
    this.plantedOn = const Value.absent(),
    this.address = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.displayStatus = const Value.absent(),
    this.blockCount = const Value.absent(),
    this.treeCount = const Value.absent(),
    this.bearingCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       name = Value(name);
  static Insertable<Orchard> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? plantingAreaCode,
    Expression<String>? areaHa,
    Expression<String>? plantedOn,
    Expression<String>? address,
    Expression<String>? notes,
    Expression<String>? status,
    Expression<String>? displayStatus,
    Expression<int>? blockCount,
    Expression<int>? treeCount,
    Expression<int>? bearingCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (serverVersion != null) 'server_version': serverVersion,
      if (syncState != null) 'sync_state': syncState,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (plantingAreaCode != null) 'planting_area_code': plantingAreaCode,
      if (areaHa != null) 'area_ha': areaHa,
      if (plantedOn != null) 'planted_on': plantedOn,
      if (address != null) 'address': address,
      if (notes != null) 'notes': notes,
      if (status != null) 'status': status,
      if (displayStatus != null) 'display_status': displayStatus,
      if (blockCount != null) 'block_count': blockCount,
      if (treeCount != null) 'tree_count': treeCount,
      if (bearingCount != null) 'bearing_count': bearingCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OrchardsCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String?>? code,
    Value<String>? name,
    Value<String?>? plantingAreaCode,
    Value<String?>? areaHa,
    Value<String?>? plantedOn,
    Value<String?>? address,
    Value<String?>? notes,
    Value<String>? status,
    Value<String?>? displayStatus,
    Value<int>? blockCount,
    Value<int>? treeCount,
    Value<int>? bearingCount,
    Value<int>? rowid,
  }) {
    return OrchardsCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      code: code ?? this.code,
      name: name ?? this.name,
      plantingAreaCode: plantingAreaCode ?? this.plantingAreaCode,
      areaHa: areaHa ?? this.areaHa,
      plantedOn: plantedOn ?? this.plantedOn,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      displayStatus: displayStatus ?? this.displayStatus,
      blockCount: blockCount ?? this.blockCount,
      treeCount: treeCount ?? this.treeCount,
      bearingCount: bearingCount ?? this.bearingCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (farmId.present) {
      map['farm_id'] = Variable<String>(farmId.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (syncState.present) {
      map['sync_state'] = Variable<String>(syncState.value);
    }
    if (localUpdatedAt.present) {
      map['local_updated_at'] = Variable<DateTime>(localUpdatedAt.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (plantingAreaCode.present) {
      map['planting_area_code'] = Variable<String>(plantingAreaCode.value);
    }
    if (areaHa.present) {
      map['area_ha'] = Variable<String>(areaHa.value);
    }
    if (plantedOn.present) {
      map['planted_on'] = Variable<String>(plantedOn.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (displayStatus.present) {
      map['display_status'] = Variable<String>(displayStatus.value);
    }
    if (blockCount.present) {
      map['block_count'] = Variable<int>(blockCount.value);
    }
    if (treeCount.present) {
      map['tree_count'] = Variable<int>(treeCount.value);
    }
    if (bearingCount.present) {
      map['bearing_count'] = Variable<int>(bearingCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OrchardsCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('plantingAreaCode: $plantingAreaCode, ')
          ..write('areaHa: $areaHa, ')
          ..write('plantedOn: $plantedOn, ')
          ..write('address: $address, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('displayStatus: $displayStatus, ')
          ..write('blockCount: $blockCount, ')
          ..write('treeCount: $treeCount, ')
          ..write('bearingCount: $bearingCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OrchardBlocksTable extends OrchardBlocks
    with TableInfo<$OrchardBlocksTable, OrchardBlock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OrchardBlocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _farmIdMeta = const VerificationMeta('farmId');
  @override
  late final GeneratedColumn<String> farmId = GeneratedColumn<String>(
    'farm_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _syncStateMeta = const VerificationMeta(
    'syncState',
  );
  @override
  late final GeneratedColumn<String> syncState = GeneratedColumn<String>(
    'sync_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING'),
  );
  static const VerificationMeta _localUpdatedAtMeta = const VerificationMeta(
    'localUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> localUpdatedAt =
      GeneratedColumn<DateTime>(
        'local_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
        defaultValue: currentDateAndTime,
      );
  static const VerificationMeta _orchardIdMeta = const VerificationMeta(
    'orchardId',
  );
  @override
  late final GeneratedColumn<String> orchardId = GeneratedColumn<String>(
    'orchard_id',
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
  static const VerificationMeta _varietyNameMeta = const VerificationMeta(
    'varietyName',
  );
  @override
  late final GeneratedColumn<String> varietyName = GeneratedColumn<String>(
    'variety_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _areaHaMeta = const VerificationMeta('areaHa');
  @override
  late final GeneratedColumn<String> areaHa = GeneratedColumn<String>(
    'area_ha',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _plantedYearMeta = const VerificationMeta(
    'plantedYear',
  );
  @override
  late final GeneratedColumn<int> plantedYear = GeneratedColumn<int>(
    'planted_year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _treeCountMeta = const VerificationMeta(
    'treeCount',
  );
  @override
  late final GeneratedColumn<int> treeCount = GeneratedColumn<int>(
    'tree_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bearingCountMeta = const VerificationMeta(
    'bearingCount',
  );
  @override
  late final GeneratedColumn<int> bearingCount = GeneratedColumn<int>(
    'bearing_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    orchardId,
    name,
    varietyName,
    areaHa,
    plantedYear,
    treeCount,
    bearingCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'orchard_blocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<OrchardBlock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('farm_id')) {
      context.handle(
        _farmIdMeta,
        farmId.isAcceptableOrUnknown(data['farm_id']!, _farmIdMeta),
      );
    } else if (isInserting) {
      context.missing(_farmIdMeta);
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
    if (data.containsKey('sync_state')) {
      context.handle(
        _syncStateMeta,
        syncState.isAcceptableOrUnknown(data['sync_state']!, _syncStateMeta),
      );
    }
    if (data.containsKey('local_updated_at')) {
      context.handle(
        _localUpdatedAtMeta,
        localUpdatedAt.isAcceptableOrUnknown(
          data['local_updated_at']!,
          _localUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('orchard_id')) {
      context.handle(
        _orchardIdMeta,
        orchardId.isAcceptableOrUnknown(data['orchard_id']!, _orchardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_orchardIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('variety_name')) {
      context.handle(
        _varietyNameMeta,
        varietyName.isAcceptableOrUnknown(
          data['variety_name']!,
          _varietyNameMeta,
        ),
      );
    }
    if (data.containsKey('area_ha')) {
      context.handle(
        _areaHaMeta,
        areaHa.isAcceptableOrUnknown(data['area_ha']!, _areaHaMeta),
      );
    }
    if (data.containsKey('planted_year')) {
      context.handle(
        _plantedYearMeta,
        plantedYear.isAcceptableOrUnknown(
          data['planted_year']!,
          _plantedYearMeta,
        ),
      );
    }
    if (data.containsKey('tree_count')) {
      context.handle(
        _treeCountMeta,
        treeCount.isAcceptableOrUnknown(data['tree_count']!, _treeCountMeta),
      );
    }
    if (data.containsKey('bearing_count')) {
      context.handle(
        _bearingCountMeta,
        bearingCount.isAcceptableOrUnknown(
          data['bearing_count']!,
          _bearingCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OrchardBlock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OrchardBlock(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      farmId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}farm_id'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      syncState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_state'],
      )!,
      localUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}local_updated_at'],
      )!,
      orchardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}orchard_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      varietyName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variety_name'],
      ),
      areaHa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area_ha'],
      ),
      plantedYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}planted_year'],
      ),
      treeCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tree_count'],
      )!,
      bearingCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bearing_count'],
      )!,
    );
  }

  @override
  $OrchardBlocksTable createAlias(String alias) {
    return $OrchardBlocksTable(attachedDatabase, alias);
  }
}

class OrchardBlock extends DataClass implements Insertable<OrchardBlock> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;
  final String orchardId;
  final String name;
  final String? varietyName;
  final String? areaHa;
  final int? plantedYear;
  final int treeCount;
  final int bearingCount;
  const OrchardBlock({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    required this.orchardId,
    required this.name,
    this.varietyName,
    this.areaHa,
    this.plantedYear,
    required this.treeCount,
    required this.bearingCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['farm_id'] = Variable<String>(farmId);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['sync_state'] = Variable<String>(syncState);
    map['local_updated_at'] = Variable<DateTime>(localUpdatedAt);
    map['orchard_id'] = Variable<String>(orchardId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || varietyName != null) {
      map['variety_name'] = Variable<String>(varietyName);
    }
    if (!nullToAbsent || areaHa != null) {
      map['area_ha'] = Variable<String>(areaHa);
    }
    if (!nullToAbsent || plantedYear != null) {
      map['planted_year'] = Variable<int>(plantedYear);
    }
    map['tree_count'] = Variable<int>(treeCount);
    map['bearing_count'] = Variable<int>(bearingCount);
    return map;
  }

  OrchardBlocksCompanion toCompanion(bool nullToAbsent) {
    return OrchardBlocksCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      orchardId: Value(orchardId),
      name: Value(name),
      varietyName: varietyName == null && nullToAbsent
          ? const Value.absent()
          : Value(varietyName),
      areaHa: areaHa == null && nullToAbsent
          ? const Value.absent()
          : Value(areaHa),
      plantedYear: plantedYear == null && nullToAbsent
          ? const Value.absent()
          : Value(plantedYear),
      treeCount: Value(treeCount),
      bearingCount: Value(bearingCount),
    );
  }

  factory OrchardBlock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OrchardBlock(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      orchardId: serializer.fromJson<String>(json['orchardId']),
      name: serializer.fromJson<String>(json['name']),
      varietyName: serializer.fromJson<String?>(json['varietyName']),
      areaHa: serializer.fromJson<String?>(json['areaHa']),
      plantedYear: serializer.fromJson<int?>(json['plantedYear']),
      treeCount: serializer.fromJson<int>(json['treeCount']),
      bearingCount: serializer.fromJson<int>(json['bearingCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'farmId': serializer.toJson<String>(farmId),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'syncState': serializer.toJson<String>(syncState),
      'localUpdatedAt': serializer.toJson<DateTime>(localUpdatedAt),
      'orchardId': serializer.toJson<String>(orchardId),
      'name': serializer.toJson<String>(name),
      'varietyName': serializer.toJson<String?>(varietyName),
      'areaHa': serializer.toJson<String?>(areaHa),
      'plantedYear': serializer.toJson<int?>(plantedYear),
      'treeCount': serializer.toJson<int>(treeCount),
      'bearingCount': serializer.toJson<int>(bearingCount),
    };
  }

  OrchardBlock copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    String? orchardId,
    String? name,
    Value<String?> varietyName = const Value.absent(),
    Value<String?> areaHa = const Value.absent(),
    Value<int?> plantedYear = const Value.absent(),
    int? treeCount,
    int? bearingCount,
  }) => OrchardBlock(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    orchardId: orchardId ?? this.orchardId,
    name: name ?? this.name,
    varietyName: varietyName.present ? varietyName.value : this.varietyName,
    areaHa: areaHa.present ? areaHa.value : this.areaHa,
    plantedYear: plantedYear.present ? plantedYear.value : this.plantedYear,
    treeCount: treeCount ?? this.treeCount,
    bearingCount: bearingCount ?? this.bearingCount,
  );
  OrchardBlock copyWithCompanion(OrchardBlocksCompanion data) {
    return OrchardBlock(
      id: data.id.present ? data.id.value : this.id,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      localUpdatedAt: data.localUpdatedAt.present
          ? data.localUpdatedAt.value
          : this.localUpdatedAt,
      orchardId: data.orchardId.present ? data.orchardId.value : this.orchardId,
      name: data.name.present ? data.name.value : this.name,
      varietyName: data.varietyName.present
          ? data.varietyName.value
          : this.varietyName,
      areaHa: data.areaHa.present ? data.areaHa.value : this.areaHa,
      plantedYear: data.plantedYear.present
          ? data.plantedYear.value
          : this.plantedYear,
      treeCount: data.treeCount.present ? data.treeCount.value : this.treeCount,
      bearingCount: data.bearingCount.present
          ? data.bearingCount.value
          : this.bearingCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OrchardBlock(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('orchardId: $orchardId, ')
          ..write('name: $name, ')
          ..write('varietyName: $varietyName, ')
          ..write('areaHa: $areaHa, ')
          ..write('plantedYear: $plantedYear, ')
          ..write('treeCount: $treeCount, ')
          ..write('bearingCount: $bearingCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    orchardId,
    name,
    varietyName,
    areaHa,
    plantedYear,
    treeCount,
    bearingCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OrchardBlock &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.orchardId == this.orchardId &&
          other.name == this.name &&
          other.varietyName == this.varietyName &&
          other.areaHa == this.areaHa &&
          other.plantedYear == this.plantedYear &&
          other.treeCount == this.treeCount &&
          other.bearingCount == this.bearingCount);
}

class OrchardBlocksCompanion extends UpdateCompanion<OrchardBlock> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String> orchardId;
  final Value<String> name;
  final Value<String?> varietyName;
  final Value<String?> areaHa;
  final Value<int?> plantedYear;
  final Value<int> treeCount;
  final Value<int> bearingCount;
  final Value<int> rowid;
  const OrchardBlocksCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.orchardId = const Value.absent(),
    this.name = const Value.absent(),
    this.varietyName = const Value.absent(),
    this.areaHa = const Value.absent(),
    this.plantedYear = const Value.absent(),
    this.treeCount = const Value.absent(),
    this.bearingCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OrchardBlocksCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    required String orchardId,
    required String name,
    this.varietyName = const Value.absent(),
    this.areaHa = const Value.absent(),
    this.plantedYear = const Value.absent(),
    this.treeCount = const Value.absent(),
    this.bearingCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       orchardId = Value(orchardId),
       name = Value(name);
  static Insertable<OrchardBlock> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? orchardId,
    Expression<String>? name,
    Expression<String>? varietyName,
    Expression<String>? areaHa,
    Expression<int>? plantedYear,
    Expression<int>? treeCount,
    Expression<int>? bearingCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (serverVersion != null) 'server_version': serverVersion,
      if (syncState != null) 'sync_state': syncState,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (orchardId != null) 'orchard_id': orchardId,
      if (name != null) 'name': name,
      if (varietyName != null) 'variety_name': varietyName,
      if (areaHa != null) 'area_ha': areaHa,
      if (plantedYear != null) 'planted_year': plantedYear,
      if (treeCount != null) 'tree_count': treeCount,
      if (bearingCount != null) 'bearing_count': bearingCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OrchardBlocksCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String>? orchardId,
    Value<String>? name,
    Value<String?>? varietyName,
    Value<String?>? areaHa,
    Value<int?>? plantedYear,
    Value<int>? treeCount,
    Value<int>? bearingCount,
    Value<int>? rowid,
  }) {
    return OrchardBlocksCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      orchardId: orchardId ?? this.orchardId,
      name: name ?? this.name,
      varietyName: varietyName ?? this.varietyName,
      areaHa: areaHa ?? this.areaHa,
      plantedYear: plantedYear ?? this.plantedYear,
      treeCount: treeCount ?? this.treeCount,
      bearingCount: bearingCount ?? this.bearingCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (farmId.present) {
      map['farm_id'] = Variable<String>(farmId.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (syncState.present) {
      map['sync_state'] = Variable<String>(syncState.value);
    }
    if (localUpdatedAt.present) {
      map['local_updated_at'] = Variable<DateTime>(localUpdatedAt.value);
    }
    if (orchardId.present) {
      map['orchard_id'] = Variable<String>(orchardId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (varietyName.present) {
      map['variety_name'] = Variable<String>(varietyName.value);
    }
    if (areaHa.present) {
      map['area_ha'] = Variable<String>(areaHa.value);
    }
    if (plantedYear.present) {
      map['planted_year'] = Variable<int>(plantedYear.value);
    }
    if (treeCount.present) {
      map['tree_count'] = Variable<int>(treeCount.value);
    }
    if (bearingCount.present) {
      map['bearing_count'] = Variable<int>(bearingCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OrchardBlocksCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('orchardId: $orchardId, ')
          ..write('name: $name, ')
          ..write('varietyName: $varietyName, ')
          ..write('areaHa: $areaHa, ')
          ..write('plantedYear: $plantedYear, ')
          ..write('treeCount: $treeCount, ')
          ..write('bearingCount: $bearingCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox
    with TableInfo<$SyncOutboxTable, SyncOutboxData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _farmIdMeta = const VerificationMeta('farmId');
  @override
  late final GeneratedColumn<String> farmId = GeneratedColumn<String>(
    'farm_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idempotencyKeyMeta = const VerificationMeta(
    'idempotencyKey',
  );
  @override
  late final GeneratedColumn<String> idempotencyKey = GeneratedColumn<String>(
    'idempotency_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    seq,
    farmId,
    entityType,
    entityId,
    operation,
    payload,
    idempotencyKey,
    attempts,
    lastError,
    state,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('farm_id')) {
      context.handle(
        _farmIdMeta,
        farmId.isAcceptableOrUnknown(data['farm_id']!, _farmIdMeta),
      );
    } else if (isInserting) {
      context.missing(_farmIdMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('idempotency_key')) {
      context.handle(
        _idempotencyKeyMeta,
        idempotencyKey.isAcceptableOrUnknown(
          data['idempotency_key']!,
          _idempotencyKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_idempotencyKeyMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  SyncOutboxData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxData(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      farmId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}farm_id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      idempotencyKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}idempotency_key'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class SyncOutboxData extends DataClass implements Insertable<SyncOutboxData> {
  final int seq;
  final String farmId;
  final String entityType;
  final String entityId;
  final String operation;
  final String payload;
  final String idempotencyKey;
  final int attempts;
  final String? lastError;
  final String state;
  final DateTime createdAt;
  const SyncOutboxData({
    required this.seq,
    required this.farmId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.idempotencyKey,
    required this.attempts,
    this.lastError,
    required this.state,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['farm_id'] = Variable<String>(farmId);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['operation'] = Variable<String>(operation);
    map['payload'] = Variable<String>(payload);
    map['idempotency_key'] = Variable<String>(idempotencyKey);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['state'] = Variable<String>(state);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      seq: Value(seq),
      farmId: Value(farmId),
      entityType: Value(entityType),
      entityId: Value(entityId),
      operation: Value(operation),
      payload: Value(payload),
      idempotencyKey: Value(idempotencyKey),
      attempts: Value(attempts),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      state: Value(state),
      createdAt: Value(createdAt),
    );
  }

  factory SyncOutboxData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxData(
      seq: serializer.fromJson<int>(json['seq']),
      farmId: serializer.fromJson<String>(json['farmId']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      operation: serializer.fromJson<String>(json['operation']),
      payload: serializer.fromJson<String>(json['payload']),
      idempotencyKey: serializer.fromJson<String>(json['idempotencyKey']),
      attempts: serializer.fromJson<int>(json['attempts']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      state: serializer.fromJson<String>(json['state']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'farmId': serializer.toJson<String>(farmId),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'operation': serializer.toJson<String>(operation),
      'payload': serializer.toJson<String>(payload),
      'idempotencyKey': serializer.toJson<String>(idempotencyKey),
      'attempts': serializer.toJson<int>(attempts),
      'lastError': serializer.toJson<String?>(lastError),
      'state': serializer.toJson<String>(state),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SyncOutboxData copyWith({
    int? seq,
    String? farmId,
    String? entityType,
    String? entityId,
    String? operation,
    String? payload,
    String? idempotencyKey,
    int? attempts,
    Value<String?> lastError = const Value.absent(),
    String? state,
    DateTime? createdAt,
  }) => SyncOutboxData(
    seq: seq ?? this.seq,
    farmId: farmId ?? this.farmId,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    operation: operation ?? this.operation,
    payload: payload ?? this.payload,
    idempotencyKey: idempotencyKey ?? this.idempotencyKey,
    attempts: attempts ?? this.attempts,
    lastError: lastError.present ? lastError.value : this.lastError,
    state: state ?? this.state,
    createdAt: createdAt ?? this.createdAt,
  );
  SyncOutboxData copyWithCompanion(SyncOutboxCompanion data) {
    return SyncOutboxData(
      seq: data.seq.present ? data.seq.value : this.seq,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      operation: data.operation.present ? data.operation.value : this.operation,
      payload: data.payload.present ? data.payload.value : this.payload,
      idempotencyKey: data.idempotencyKey.present
          ? data.idempotencyKey.value
          : this.idempotencyKey,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      state: data.state.present ? data.state.value : this.state,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxData(')
          ..write('seq: $seq, ')
          ..write('farmId: $farmId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('attempts: $attempts, ')
          ..write('lastError: $lastError, ')
          ..write('state: $state, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    seq,
    farmId,
    entityType,
    entityId,
    operation,
    payload,
    idempotencyKey,
    attempts,
    lastError,
    state,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxData &&
          other.seq == this.seq &&
          other.farmId == this.farmId &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.operation == this.operation &&
          other.payload == this.payload &&
          other.idempotencyKey == this.idempotencyKey &&
          other.attempts == this.attempts &&
          other.lastError == this.lastError &&
          other.state == this.state &&
          other.createdAt == this.createdAt);
}

class SyncOutboxCompanion extends UpdateCompanion<SyncOutboxData> {
  final Value<int> seq;
  final Value<String> farmId;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> operation;
  final Value<String> payload;
  final Value<String> idempotencyKey;
  final Value<int> attempts;
  final Value<String?> lastError;
  final Value<String> state;
  final Value<DateTime> createdAt;
  const SyncOutboxCompanion({
    this.seq = const Value.absent(),
    this.farmId = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.operation = const Value.absent(),
    this.payload = const Value.absent(),
    this.idempotencyKey = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastError = const Value.absent(),
    this.state = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    this.seq = const Value.absent(),
    required String farmId,
    required String entityType,
    required String entityId,
    required String operation,
    required String payload,
    required String idempotencyKey,
    this.attempts = const Value.absent(),
    this.lastError = const Value.absent(),
    this.state = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : farmId = Value(farmId),
       entityType = Value(entityType),
       entityId = Value(entityId),
       operation = Value(operation),
       payload = Value(payload),
       idempotencyKey = Value(idempotencyKey);
  static Insertable<SyncOutboxData> custom({
    Expression<int>? seq,
    Expression<String>? farmId,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? operation,
    Expression<String>? payload,
    Expression<String>? idempotencyKey,
    Expression<int>? attempts,
    Expression<String>? lastError,
    Expression<String>? state,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (farmId != null) 'farm_id': farmId,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (operation != null) 'operation': operation,
      if (payload != null) 'payload': payload,
      if (idempotencyKey != null) 'idempotency_key': idempotencyKey,
      if (attempts != null) 'attempts': attempts,
      if (lastError != null) 'last_error': lastError,
      if (state != null) 'state': state,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<int>? seq,
    Value<String>? farmId,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? operation,
    Value<String>? payload,
    Value<String>? idempotencyKey,
    Value<int>? attempts,
    Value<String?>? lastError,
    Value<String>? state,
    Value<DateTime>? createdAt,
  }) {
    return SyncOutboxCompanion(
      seq: seq ?? this.seq,
      farmId: farmId ?? this.farmId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      operation: operation ?? this.operation,
      payload: payload ?? this.payload,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      attempts: attempts ?? this.attempts,
      lastError: lastError ?? this.lastError,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (farmId.present) {
      map['farm_id'] = Variable<String>(farmId.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (idempotencyKey.present) {
      map['idempotency_key'] = Variable<String>(idempotencyKey.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('seq: $seq, ')
          ..write('farmId: $farmId, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('idempotencyKey: $idempotencyKey, ')
          ..write('attempts: $attempts, ')
          ..write('lastError: $lastError, ')
          ..write('state: $state, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $FarmsTable farms = $FarmsTable(this);
  late final $OrchardsTable orchards = $OrchardsTable(this);
  late final $OrchardBlocksTable orchardBlocks = $OrchardBlocksTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    farms,
    orchards,
    orchardBlocks,
    syncOutbox,
  ];
}

typedef $$FarmsTableCreateCompanionBuilder = FarmsCompanion Function({
  required String id,
  required String name,
  required String role,
  Value<int?> serverVersion,
  Value<int> rowid,
});
typedef $$FarmsTableUpdateCompanionBuilder = FarmsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> role,
  Value<int?> serverVersion,
  Value<int> rowid,
});

class $$FarmsTableFilterComposer extends Composer<_$AppDatabase, $FarmsTable> {
  $$FarmsTableFilterComposer({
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

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FarmsTableOrderingComposer
    extends Composer<_$AppDatabase, $FarmsTable> {
  $$FarmsTableOrderingComposer({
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

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FarmsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FarmsTable> {
  $$FarmsTableAnnotationComposer({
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

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );
}

class $$FarmsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FarmsTable,
          Farm,
          $$FarmsTableFilterComposer,
          $$FarmsTableOrderingComposer,
          $$FarmsTableAnnotationComposer,
          $$FarmsTableCreateCompanionBuilder,
          $$FarmsTableUpdateCompanionBuilder,
          (Farm, BaseReferences<_$AppDatabase, $FarmsTable, Farm>),
          Farm,
          PrefetchHooks Function()
        > {
  $$FarmsTableTableManager(_$AppDatabase db, $FarmsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FarmsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FarmsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FarmsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FarmsCompanion(
                id: id,
                name: name,
                role: role,
                serverVersion: serverVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String role,
                Value<int?> serverVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FarmsCompanion.insert(
                id: id,
                name: name,
                role: role,
                serverVersion: serverVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FarmsTable, Farm>(table),
                  BaseReferences<_$AppDatabase, $FarmsTable, Farm>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FarmsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FarmsTable,
      Farm,
      $$FarmsTableFilterComposer,
      $$FarmsTableOrderingComposer,
      $$FarmsTableAnnotationComposer,
      $$FarmsTableCreateCompanionBuilder,
      $$FarmsTableUpdateCompanionBuilder,
      (Farm, BaseReferences<_$AppDatabase, $FarmsTable, Farm>),
      Farm,
      PrefetchHooks Function()
    >;
typedef $$OrchardsTableCreateCompanionBuilder = OrchardsCompanion Function({
  required String id,
  required String farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String?> code,
  required String name,
  Value<String?> plantingAreaCode,
  Value<String?> areaHa,
  Value<String?> plantedOn,
  Value<String?> address,
  Value<String?> notes,
  Value<String> status,
  Value<String?> displayStatus,
  Value<int> blockCount,
  Value<int> treeCount,
  Value<int> bearingCount,
  Value<int> rowid,
});
typedef $$OrchardsTableUpdateCompanionBuilder = OrchardsCompanion Function({
  Value<String> id,
  Value<String> farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String?> code,
  Value<String> name,
  Value<String?> plantingAreaCode,
  Value<String?> areaHa,
  Value<String?> plantedOn,
  Value<String?> address,
  Value<String?> notes,
  Value<String> status,
  Value<String?> displayStatus,
  Value<int> blockCount,
  Value<int> treeCount,
  Value<int> bearingCount,
  Value<int> rowid,
});

class $$OrchardsTableFilterComposer
    extends Composer<_$AppDatabase, $OrchardsTable> {
  $$OrchardsTableFilterComposer({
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

  ColumnFilters<String> get farmId => $composableBuilder(
    column: $table.farmId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get plantingAreaCode => $composableBuilder(
    column: $table.plantingAreaCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get areaHa => $composableBuilder(
    column: $table.areaHa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get plantedOn => $composableBuilder(
    column: $table.plantedOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayStatus => $composableBuilder(
    column: $table.displayStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get blockCount => $composableBuilder(
    column: $table.blockCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get treeCount => $composableBuilder(
    column: $table.treeCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bearingCount => $composableBuilder(
    column: $table.bearingCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OrchardsTableOrderingComposer
    extends Composer<_$AppDatabase, $OrchardsTable> {
  $$OrchardsTableOrderingComposer({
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

  ColumnOrderings<String> get farmId => $composableBuilder(
    column: $table.farmId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get plantingAreaCode => $composableBuilder(
    column: $table.plantingAreaCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get areaHa => $composableBuilder(
    column: $table.areaHa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get plantedOn => $composableBuilder(
    column: $table.plantedOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayStatus => $composableBuilder(
    column: $table.displayStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get blockCount => $composableBuilder(
    column: $table.blockCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get treeCount => $composableBuilder(
    column: $table.treeCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bearingCount => $composableBuilder(
    column: $table.bearingCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OrchardsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OrchardsTable> {
  $$OrchardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get farmId =>
      $composableBuilder(column: $table.farmId, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncState =>
      $composableBuilder(column: $table.syncState, builder: (column) => column);

  GeneratedColumn<DateTime> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get plantingAreaCode => $composableBuilder(
    column: $table.plantingAreaCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get areaHa =>
      $composableBuilder(column: $table.areaHa, builder: (column) => column);

  GeneratedColumn<String> get plantedOn =>
      $composableBuilder(column: $table.plantedOn, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get displayStatus => $composableBuilder(
    column: $table.displayStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get blockCount => $composableBuilder(
    column: $table.blockCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get treeCount =>
      $composableBuilder(column: $table.treeCount, builder: (column) => column);

  GeneratedColumn<int> get bearingCount => $composableBuilder(
    column: $table.bearingCount,
    builder: (column) => column,
  );
}

class $$OrchardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OrchardsTable,
          Orchard,
          $$OrchardsTableFilterComposer,
          $$OrchardsTableOrderingComposer,
          $$OrchardsTableAnnotationComposer,
          $$OrchardsTableCreateCompanionBuilder,
          $$OrchardsTableUpdateCompanionBuilder,
          (Orchard, BaseReferences<_$AppDatabase, $OrchardsTable, Orchard>),
          Orchard,
          PrefetchHooks Function()
        > {
  $$OrchardsTableTableManager(_$AppDatabase db, $OrchardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OrchardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OrchardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OrchardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String?> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> plantingAreaCode = const Value.absent(),
                Value<String?> areaHa = const Value.absent(),
                Value<String?> plantedOn = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> displayStatus = const Value.absent(),
                Value<int> blockCount = const Value.absent(),
                Value<int> treeCount = const Value.absent(),
                Value<int> bearingCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OrchardsCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                code: code,
                name: name,
                plantingAreaCode: plantingAreaCode,
                areaHa: areaHa,
                plantedOn: plantedOn,
                address: address,
                notes: notes,
                status: status,
                displayStatus: displayStatus,
                blockCount: blockCount,
                treeCount: treeCount,
                bearingCount: bearingCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String?> code = const Value.absent(),
                required String name,
                Value<String?> plantingAreaCode = const Value.absent(),
                Value<String?> areaHa = const Value.absent(),
                Value<String?> plantedOn = const Value.absent(),
                Value<String?> address = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> displayStatus = const Value.absent(),
                Value<int> blockCount = const Value.absent(),
                Value<int> treeCount = const Value.absent(),
                Value<int> bearingCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OrchardsCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                code: code,
                name: name,
                plantingAreaCode: plantingAreaCode,
                areaHa: areaHa,
                plantedOn: plantedOn,
                address: address,
                notes: notes,
                status: status,
                displayStatus: displayStatus,
                blockCount: blockCount,
                treeCount: treeCount,
                bearingCount: bearingCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OrchardsTable, Orchard>(table),
                  BaseReferences<_$AppDatabase, $OrchardsTable, Orchard>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OrchardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OrchardsTable,
      Orchard,
      $$OrchardsTableFilterComposer,
      $$OrchardsTableOrderingComposer,
      $$OrchardsTableAnnotationComposer,
      $$OrchardsTableCreateCompanionBuilder,
      $$OrchardsTableUpdateCompanionBuilder,
      (Orchard, BaseReferences<_$AppDatabase, $OrchardsTable, Orchard>),
      Orchard,
      PrefetchHooks Function()
    >;
typedef $$OrchardBlocksTableCreateCompanionBuilder =
    OrchardBlocksCompanion Function({
      required String id,
      required String farmId,
      Value<int?> serverVersion,
      Value<String> syncState,
      Value<DateTime> localUpdatedAt,
      required String orchardId,
      required String name,
      Value<String?> varietyName,
      Value<String?> areaHa,
      Value<int?> plantedYear,
      Value<int> treeCount,
      Value<int> bearingCount,
      Value<int> rowid,
    });
typedef $$OrchardBlocksTableUpdateCompanionBuilder =
    OrchardBlocksCompanion Function({
      Value<String> id,
      Value<String> farmId,
      Value<int?> serverVersion,
      Value<String> syncState,
      Value<DateTime> localUpdatedAt,
      Value<String> orchardId,
      Value<String> name,
      Value<String?> varietyName,
      Value<String?> areaHa,
      Value<int?> plantedYear,
      Value<int> treeCount,
      Value<int> bearingCount,
      Value<int> rowid,
    });

class $$OrchardBlocksTableFilterComposer
    extends Composer<_$AppDatabase, $OrchardBlocksTable> {
  $$OrchardBlocksTableFilterComposer({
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

  ColumnFilters<String> get farmId => $composableBuilder(
    column: $table.farmId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get orchardId => $composableBuilder(
    column: $table.orchardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get varietyName => $composableBuilder(
    column: $table.varietyName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get areaHa => $composableBuilder(
    column: $table.areaHa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get plantedYear => $composableBuilder(
    column: $table.plantedYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get treeCount => $composableBuilder(
    column: $table.treeCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bearingCount => $composableBuilder(
    column: $table.bearingCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OrchardBlocksTableOrderingComposer
    extends Composer<_$AppDatabase, $OrchardBlocksTable> {
  $$OrchardBlocksTableOrderingComposer({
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

  ColumnOrderings<String> get farmId => $composableBuilder(
    column: $table.farmId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get orchardId => $composableBuilder(
    column: $table.orchardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get varietyName => $composableBuilder(
    column: $table.varietyName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get areaHa => $composableBuilder(
    column: $table.areaHa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get plantedYear => $composableBuilder(
    column: $table.plantedYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get treeCount => $composableBuilder(
    column: $table.treeCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bearingCount => $composableBuilder(
    column: $table.bearingCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OrchardBlocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $OrchardBlocksTable> {
  $$OrchardBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get farmId =>
      $composableBuilder(column: $table.farmId, builder: (column) => column);

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get syncState =>
      $composableBuilder(column: $table.syncState, builder: (column) => column);

  GeneratedColumn<DateTime> get localUpdatedAt => $composableBuilder(
    column: $table.localUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get orchardId =>
      $composableBuilder(column: $table.orchardId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get varietyName => $composableBuilder(
    column: $table.varietyName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get areaHa =>
      $composableBuilder(column: $table.areaHa, builder: (column) => column);

  GeneratedColumn<int> get plantedYear => $composableBuilder(
    column: $table.plantedYear,
    builder: (column) => column,
  );

  GeneratedColumn<int> get treeCount =>
      $composableBuilder(column: $table.treeCount, builder: (column) => column);

  GeneratedColumn<int> get bearingCount => $composableBuilder(
    column: $table.bearingCount,
    builder: (column) => column,
  );
}

class $$OrchardBlocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OrchardBlocksTable,
          OrchardBlock,
          $$OrchardBlocksTableFilterComposer,
          $$OrchardBlocksTableOrderingComposer,
          $$OrchardBlocksTableAnnotationComposer,
          $$OrchardBlocksTableCreateCompanionBuilder,
          $$OrchardBlocksTableUpdateCompanionBuilder,
          (
            OrchardBlock,
            BaseReferences<_$AppDatabase, $OrchardBlocksTable, OrchardBlock>,
          ),
          OrchardBlock,
          PrefetchHooks Function()
        > {
  $$OrchardBlocksTableTableManager(_$AppDatabase db, $OrchardBlocksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OrchardBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OrchardBlocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OrchardBlocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String> orchardId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> varietyName = const Value.absent(),
                Value<String?> areaHa = const Value.absent(),
                Value<int?> plantedYear = const Value.absent(),
                Value<int> treeCount = const Value.absent(),
                Value<int> bearingCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OrchardBlocksCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                orchardId: orchardId,
                name: name,
                varietyName: varietyName,
                areaHa: areaHa,
                plantedYear: plantedYear,
                treeCount: treeCount,
                bearingCount: bearingCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                required String orchardId,
                required String name,
                Value<String?> varietyName = const Value.absent(),
                Value<String?> areaHa = const Value.absent(),
                Value<int?> plantedYear = const Value.absent(),
                Value<int> treeCount = const Value.absent(),
                Value<int> bearingCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OrchardBlocksCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                orchardId: orchardId,
                name: name,
                varietyName: varietyName,
                areaHa: areaHa,
                plantedYear: plantedYear,
                treeCount: treeCount,
                bearingCount: bearingCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OrchardBlocksTable, OrchardBlock>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $OrchardBlocksTable,
                    OrchardBlock
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OrchardBlocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OrchardBlocksTable,
      OrchardBlock,
      $$OrchardBlocksTableFilterComposer,
      $$OrchardBlocksTableOrderingComposer,
      $$OrchardBlocksTableAnnotationComposer,
      $$OrchardBlocksTableCreateCompanionBuilder,
      $$OrchardBlocksTableUpdateCompanionBuilder,
      (
        OrchardBlock,
        BaseReferences<_$AppDatabase, $OrchardBlocksTable, OrchardBlock>,
      ),
      OrchardBlock,
      PrefetchHooks Function()
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder = SyncOutboxCompanion Function({
  Value<int> seq,
  required String farmId,
  required String entityType,
  required String entityId,
  required String operation,
  required String payload,
  required String idempotencyKey,
  Value<int> attempts,
  Value<String?> lastError,
  Value<String> state,
  Value<DateTime> createdAt,
});
typedef $$SyncOutboxTableUpdateCompanionBuilder = SyncOutboxCompanion Function({
  Value<int> seq,
  Value<String> farmId,
  Value<String> entityType,
  Value<String> entityId,
  Value<String> operation,
  Value<String> payload,
  Value<String> idempotencyKey,
  Value<int> attempts,
  Value<String?> lastError,
  Value<String> state,
  Value<DateTime> createdAt,
});

class $$SyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get farmId => $composableBuilder(
    column: $table.farmId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get farmId => $composableBuilder(
    column: $table.farmId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get farmId =>
      $composableBuilder(column: $table.farmId, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<String> get idempotencyKey => $composableBuilder(
    column: $table.idempotencyKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          SyncOutboxData,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (
            SyncOutboxData,
            BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxData>,
          ),
          SyncOutboxData,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<String> idempotencyKey = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => SyncOutboxCompanion(
                seq: seq,
                farmId: farmId,
                entityType: entityType,
                entityId: entityId,
                operation: operation,
                payload: payload,
                idempotencyKey: idempotencyKey,
                attempts: attempts,
                lastError: lastError,
                state: state,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required String farmId,
                required String entityType,
                required String entityId,
                required String operation,
                required String payload,
                required String idempotencyKey,
                Value<int> attempts = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                seq: seq,
                farmId: farmId,
                entityType: entityType,
                entityId: entityId,
                operation: operation,
                payload: payload,
                idempotencyKey: idempotencyKey,
                attempts: attempts,
                lastError: lastError,
                state: state,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, SyncOutboxData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncOutboxTable,
                    SyncOutboxData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      SyncOutboxData,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (
        SyncOutboxData,
        BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxData>,
      ),
      SyncOutboxData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$FarmsTableTableManager get farms =>
      $$FarmsTableTableManager(_db, _db.farms);
  $$OrchardsTableTableManager get orchards =>
      $$OrchardsTableTableManager(_db, _db.orchards);
  $$OrchardBlocksTableTableManager get orchardBlocks =>
      $$OrchardBlocksTableTableManager(_db, _db.orchardBlocks);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
}
