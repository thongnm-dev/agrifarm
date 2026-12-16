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
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<String> latitude = GeneratedColumn<String>(
    'latitude',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<String> longitude = GeneratedColumn<String>(
    'longitude',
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
    latitude,
    longitude,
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
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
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
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latitude'],
      ),
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}longitude'],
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

  /// Tọa độ GPS (độ thập phân, chuỗi) dùng để lấy dự báo thời tiết theo vườn (ADR-013).
  final String? latitude;
  final String? longitude;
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
    this.latitude,
    this.longitude,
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
    if (!nullToAbsent || latitude != null) {
      map['latitude'] = Variable<String>(latitude);
    }
    if (!nullToAbsent || longitude != null) {
      map['longitude'] = Variable<String>(longitude);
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
      latitude: latitude == null && nullToAbsent
          ? const Value.absent()
          : Value(latitude),
      longitude: longitude == null && nullToAbsent
          ? const Value.absent()
          : Value(longitude),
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
      latitude: serializer.fromJson<String?>(json['latitude']),
      longitude: serializer.fromJson<String?>(json['longitude']),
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
      'latitude': serializer.toJson<String?>(latitude),
      'longitude': serializer.toJson<String?>(longitude),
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
    Value<String?> latitude = const Value.absent(),
    Value<String?> longitude = const Value.absent(),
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
    latitude: latitude.present ? latitude.value : this.latitude,
    longitude: longitude.present ? longitude.value : this.longitude,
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
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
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
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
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
    latitude,
    longitude,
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
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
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
  final Value<String?> latitude;
  final Value<String?> longitude;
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
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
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
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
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
    Expression<String>? latitude,
    Expression<String>? longitude,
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
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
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
    Value<String?>? latitude,
    Value<String?>? longitude,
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
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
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
    if (latitude.present) {
      map['latitude'] = Variable<String>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<String>(longitude.value);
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
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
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

class $CatalogItemsTable extends CatalogItems
    with TableInfo<$CatalogItemsTable, CatalogItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CatalogItemsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    farmId,
    kind,
    code,
    name,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'catalog_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<CatalogItem> instance, {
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
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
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
  CatalogItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CatalogItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      farmId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}farm_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $CatalogItemsTable createAlias(String alias) {
    return $CatalogItemsTable(attachedDatabase, alias);
  }
}

class CatalogItem extends DataClass implements Insertable<CatalogItem> {
  final String id;
  final String farmId;

  /// activity_type | growth_stage | product_category | harvest_grade
  final String kind;
  final String? code;
  final String name;
  final int sortOrder;
  const CatalogItem({
    required this.id,
    required this.farmId,
    required this.kind,
    this.code,
    required this.name,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['farm_id'] = Variable<String>(farmId);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || code != null) {
      map['code'] = Variable<String>(code);
    }
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  CatalogItemsCompanion toCompanion(bool nullToAbsent) {
    return CatalogItemsCompanion(
      id: Value(id),
      farmId: Value(farmId),
      kind: Value(kind),
      code: code == null && nullToAbsent ? const Value.absent() : Value(code),
      name: Value(name),
      sortOrder: Value(sortOrder),
    );
  }

  factory CatalogItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CatalogItem(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      kind: serializer.fromJson<String>(json['kind']),
      code: serializer.fromJson<String?>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'farmId': serializer.toJson<String>(farmId),
      'kind': serializer.toJson<String>(kind),
      'code': serializer.toJson<String?>(code),
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  CatalogItem copyWith({
    String? id,
    String? farmId,
    String? kind,
    Value<String?> code = const Value.absent(),
    String? name,
    int? sortOrder,
  }) => CatalogItem(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    kind: kind ?? this.kind,
    code: code.present ? code.value : this.code,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  CatalogItem copyWithCompanion(CatalogItemsCompanion data) {
    return CatalogItem(
      id: data.id.present ? data.id.value : this.id,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      kind: data.kind.present ? data.kind.value : this.kind,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CatalogItem(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('kind: $kind, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, farmId, kind, code, name, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CatalogItem &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.kind == this.kind &&
          other.code == this.code &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder);
}

class CatalogItemsCompanion extends UpdateCompanion<CatalogItem> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<String> kind;
  final Value<String?> code;
  final Value<String> name;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const CatalogItemsCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.kind = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CatalogItemsCompanion.insert({
    required String id,
    required String farmId,
    required String kind,
    this.code = const Value.absent(),
    required String name,
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       kind = Value(kind),
       name = Value(name);
  static Insertable<CatalogItem> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<String>? kind,
    Expression<String>? code,
    Expression<String>? name,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (kind != null) 'kind': kind,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CatalogItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<String>? kind,
    Value<String?>? code,
    Value<String>? name,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return CatalogItemsCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      kind: kind ?? this.kind,
      code: code ?? this.code,
      name: name ?? this.name,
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
    if (farmId.present) {
      map['farm_id'] = Variable<String>(farmId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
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
    return (StringBuffer('CatalogItemsCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('kind: $kind, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UnitsTable extends Units with TableInfo<$UnitsTable, Unit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UnitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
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
  static const VerificationMeta _dimensionMeta = const VerificationMeta(
    'dimension',
  );
  @override
  late final GeneratedColumn<String> dimension = GeneratedColumn<String>(
    'dimension',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toCanonicalMeta = const VerificationMeta(
    'toCanonical',
  );
  @override
  late final GeneratedColumn<String> toCanonical = GeneratedColumn<String>(
    'to_canonical',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    code,
    name,
    dimension,
    toCanonical,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'units';
  @override
  VerificationContext validateIntegrity(
    Insertable<Unit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('dimension')) {
      context.handle(
        _dimensionMeta,
        dimension.isAcceptableOrUnknown(data['dimension']!, _dimensionMeta),
      );
    } else if (isInserting) {
      context.missing(_dimensionMeta);
    }
    if (data.containsKey('to_canonical')) {
      context.handle(
        _toCanonicalMeta,
        toCanonical.isAcceptableOrUnknown(
          data['to_canonical']!,
          _toCanonicalMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Unit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Unit(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      dimension: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dimension'],
      )!,
      toCanonical: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_canonical'],
      ),
    );
  }

  @override
  $UnitsTable createAlias(String alias) {
    return $UnitsTable(attachedDatabase, alias);
  }
}

class Unit extends DataClass implements Insertable<Unit> {
  final String id;
  final String code;
  final String name;
  final String dimension;
  final String? toCanonical;
  const Unit({
    required this.id,
    required this.code,
    required this.name,
    required this.dimension,
    this.toCanonical,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['code'] = Variable<String>(code);
    map['name'] = Variable<String>(name);
    map['dimension'] = Variable<String>(dimension);
    if (!nullToAbsent || toCanonical != null) {
      map['to_canonical'] = Variable<String>(toCanonical);
    }
    return map;
  }

  UnitsCompanion toCompanion(bool nullToAbsent) {
    return UnitsCompanion(
      id: Value(id),
      code: Value(code),
      name: Value(name),
      dimension: Value(dimension),
      toCanonical: toCanonical == null && nullToAbsent
          ? const Value.absent()
          : Value(toCanonical),
    );
  }

  factory Unit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Unit(
      id: serializer.fromJson<String>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      dimension: serializer.fromJson<String>(json['dimension']),
      toCanonical: serializer.fromJson<String?>(json['toCanonical']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String>(name),
      'dimension': serializer.toJson<String>(dimension),
      'toCanonical': serializer.toJson<String?>(toCanonical),
    };
  }

  Unit copyWith({
    String? id,
    String? code,
    String? name,
    String? dimension,
    Value<String?> toCanonical = const Value.absent(),
  }) => Unit(
    id: id ?? this.id,
    code: code ?? this.code,
    name: name ?? this.name,
    dimension: dimension ?? this.dimension,
    toCanonical: toCanonical.present ? toCanonical.value : this.toCanonical,
  );
  Unit copyWithCompanion(UnitsCompanion data) {
    return Unit(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      dimension: data.dimension.present ? data.dimension.value : this.dimension,
      toCanonical: data.toCanonical.present
          ? data.toCanonical.value
          : this.toCanonical,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Unit(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('dimension: $dimension, ')
          ..write('toCanonical: $toCanonical')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, name, dimension, toCanonical);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Unit &&
          other.id == this.id &&
          other.code == this.code &&
          other.name == this.name &&
          other.dimension == this.dimension &&
          other.toCanonical == this.toCanonical);
}

class UnitsCompanion extends UpdateCompanion<Unit> {
  final Value<String> id;
  final Value<String> code;
  final Value<String> name;
  final Value<String> dimension;
  final Value<String?> toCanonical;
  final Value<int> rowid;
  const UnitsCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.dimension = const Value.absent(),
    this.toCanonical = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UnitsCompanion.insert({
    required String id,
    required String code,
    required String name,
    required String dimension,
    this.toCanonical = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       code = Value(code),
       name = Value(name),
       dimension = Value(dimension);
  static Insertable<Unit> custom({
    Expression<String>? id,
    Expression<String>? code,
    Expression<String>? name,
    Expression<String>? dimension,
    Expression<String>? toCanonical,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (dimension != null) 'dimension': dimension,
      if (toCanonical != null) 'to_canonical': toCanonical,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UnitsCompanion copyWith({
    Value<String>? id,
    Value<String>? code,
    Value<String>? name,
    Value<String>? dimension,
    Value<String?>? toCanonical,
    Value<int>? rowid,
  }) {
    return UnitsCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      dimension: dimension ?? this.dimension,
      toCanonical: toCanonical ?? this.toCanonical,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (dimension.present) {
      map['dimension'] = Variable<String>(dimension.value);
    }
    if (toCanonical.present) {
      map['to_canonical'] = Variable<String>(toCanonical.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UnitsCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('dimension: $dimension, ')
          ..write('toCanonical: $toCanonical, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProductsTable extends Products with TableInfo<$ProductsTable, Product> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProductsTable(this.attachedDatabase, [this._alias]);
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
  );
  static const VerificationMeta _categoryCodeMeta = const VerificationMeta(
    'categoryCode',
  );
  @override
  late final GeneratedColumn<String> categoryCode = GeneratedColumn<String>(
    'category_code',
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
  static const VerificationMeta _baseUnitIdMeta = const VerificationMeta(
    'baseUnitId',
  );
  @override
  late final GeneratedColumn<String> baseUnitId = GeneratedColumn<String>(
    'base_unit_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _baseUnitCodeMeta = const VerificationMeta(
    'baseUnitCode',
  );
  @override
  late final GeneratedColumn<String> baseUnitCode = GeneratedColumn<String>(
    'base_unit_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stockQtyMeta = const VerificationMeta(
    'stockQty',
  );
  @override
  late final GeneratedColumn<String> stockQty = GeneratedColumn<String>(
    'stock_qty',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('0'),
  );
  static const VerificationMeta _avgCostMeta = const VerificationMeta(
    'avgCost',
  );
  @override
  late final GeneratedColumn<String> avgCost = GeneratedColumn<String>(
    'avg_cost',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('0'),
  );
  static const VerificationMeta _conversionsJsonMeta = const VerificationMeta(
    'conversionsJson',
  );
  @override
  late final GeneratedColumn<String> conversionsJson = GeneratedColumn<String>(
    'conversions_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _formulationMeta = const VerificationMeta(
    'formulation',
  );
  @override
  late final GeneratedColumn<String> formulation = GeneratedColumn<String>(
    'formulation',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeIngredientMeta = const VerificationMeta(
    'activeIngredient',
  );
  @override
  late final GeneratedColumn<String> activeIngredient = GeneratedColumn<String>(
    'active_ingredient',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _phiDaysMeta = const VerificationMeta(
    'phiDays',
  );
  @override
  late final GeneratedColumn<int> phiDays = GeneratedColumn<int>(
    'phi_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    categoryId,
    categoryCode,
    name,
    baseUnitId,
    baseUnitCode,
    stockQty,
    avgCost,
    conversionsJson,
    formulation,
    activeIngredient,
    phiDays,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'products';
  @override
  VerificationContext validateIntegrity(
    Insertable<Product> instance, {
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
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('category_code')) {
      context.handle(
        _categoryCodeMeta,
        categoryCode.isAcceptableOrUnknown(
          data['category_code']!,
          _categoryCodeMeta,
        ),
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
    if (data.containsKey('base_unit_id')) {
      context.handle(
        _baseUnitIdMeta,
        baseUnitId.isAcceptableOrUnknown(
          data['base_unit_id']!,
          _baseUnitIdMeta,
        ),
      );
    }
    if (data.containsKey('base_unit_code')) {
      context.handle(
        _baseUnitCodeMeta,
        baseUnitCode.isAcceptableOrUnknown(
          data['base_unit_code']!,
          _baseUnitCodeMeta,
        ),
      );
    }
    if (data.containsKey('stock_qty')) {
      context.handle(
        _stockQtyMeta,
        stockQty.isAcceptableOrUnknown(data['stock_qty']!, _stockQtyMeta),
      );
    }
    if (data.containsKey('avg_cost')) {
      context.handle(
        _avgCostMeta,
        avgCost.isAcceptableOrUnknown(data['avg_cost']!, _avgCostMeta),
      );
    }
    if (data.containsKey('conversions_json')) {
      context.handle(
        _conversionsJsonMeta,
        conversionsJson.isAcceptableOrUnknown(
          data['conversions_json']!,
          _conversionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('formulation')) {
      context.handle(
        _formulationMeta,
        formulation.isAcceptableOrUnknown(
          data['formulation']!,
          _formulationMeta,
        ),
      );
    }
    if (data.containsKey('active_ingredient')) {
      context.handle(
        _activeIngredientMeta,
        activeIngredient.isAcceptableOrUnknown(
          data['active_ingredient']!,
          _activeIngredientMeta,
        ),
      );
    }
    if (data.containsKey('phi_days')) {
      context.handle(
        _phiDaysMeta,
        phiDays.isAcceptableOrUnknown(data['phi_days']!, _phiDaysMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Product map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Product(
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
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      categoryCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_code'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      baseUnitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_unit_id'],
      ),
      baseUnitCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_unit_code'],
      ),
      stockQty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stock_qty'],
      )!,
      avgCost: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avg_cost'],
      )!,
      conversionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversions_json'],
      )!,
      formulation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}formulation'],
      ),
      activeIngredient: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_ingredient'],
      ),
      phiDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}phi_days'],
      ),
    );
  }

  @override
  $ProductsTable createAlias(String alias) {
    return $ProductsTable(attachedDatabase, alias);
  }
}

class Product extends DataClass implements Insertable<Product> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;
  final String categoryId;
  final String? categoryCode;
  final String name;
  final String? baseUnitId;
  final String? baseUnitCode;

  /// Tồn và giá bình quân theo lần đồng bộ gần nhất (chuỗi thập phân).
  final String stockQty;
  final String avgCost;

  /// JSON: [{"unit_id","unit_code","factor_to_base"}]
  final String conversionsJson;
  final String? formulation;
  final String? activeIngredient;
  final int? phiDays;
  const Product({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    required this.categoryId,
    this.categoryCode,
    required this.name,
    this.baseUnitId,
    this.baseUnitCode,
    required this.stockQty,
    required this.avgCost,
    required this.conversionsJson,
    this.formulation,
    this.activeIngredient,
    this.phiDays,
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
    map['category_id'] = Variable<String>(categoryId);
    if (!nullToAbsent || categoryCode != null) {
      map['category_code'] = Variable<String>(categoryCode);
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || baseUnitId != null) {
      map['base_unit_id'] = Variable<String>(baseUnitId);
    }
    if (!nullToAbsent || baseUnitCode != null) {
      map['base_unit_code'] = Variable<String>(baseUnitCode);
    }
    map['stock_qty'] = Variable<String>(stockQty);
    map['avg_cost'] = Variable<String>(avgCost);
    map['conversions_json'] = Variable<String>(conversionsJson);
    if (!nullToAbsent || formulation != null) {
      map['formulation'] = Variable<String>(formulation);
    }
    if (!nullToAbsent || activeIngredient != null) {
      map['active_ingredient'] = Variable<String>(activeIngredient);
    }
    if (!nullToAbsent || phiDays != null) {
      map['phi_days'] = Variable<int>(phiDays);
    }
    return map;
  }

  ProductsCompanion toCompanion(bool nullToAbsent) {
    return ProductsCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      categoryId: Value(categoryId),
      categoryCode: categoryCode == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryCode),
      name: Value(name),
      baseUnitId: baseUnitId == null && nullToAbsent
          ? const Value.absent()
          : Value(baseUnitId),
      baseUnitCode: baseUnitCode == null && nullToAbsent
          ? const Value.absent()
          : Value(baseUnitCode),
      stockQty: Value(stockQty),
      avgCost: Value(avgCost),
      conversionsJson: Value(conversionsJson),
      formulation: formulation == null && nullToAbsent
          ? const Value.absent()
          : Value(formulation),
      activeIngredient: activeIngredient == null && nullToAbsent
          ? const Value.absent()
          : Value(activeIngredient),
      phiDays: phiDays == null && nullToAbsent
          ? const Value.absent()
          : Value(phiDays),
    );
  }

  factory Product.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Product(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      categoryCode: serializer.fromJson<String?>(json['categoryCode']),
      name: serializer.fromJson<String>(json['name']),
      baseUnitId: serializer.fromJson<String?>(json['baseUnitId']),
      baseUnitCode: serializer.fromJson<String?>(json['baseUnitCode']),
      stockQty: serializer.fromJson<String>(json['stockQty']),
      avgCost: serializer.fromJson<String>(json['avgCost']),
      conversionsJson: serializer.fromJson<String>(json['conversionsJson']),
      formulation: serializer.fromJson<String?>(json['formulation']),
      activeIngredient: serializer.fromJson<String?>(json['activeIngredient']),
      phiDays: serializer.fromJson<int?>(json['phiDays']),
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
      'categoryId': serializer.toJson<String>(categoryId),
      'categoryCode': serializer.toJson<String?>(categoryCode),
      'name': serializer.toJson<String>(name),
      'baseUnitId': serializer.toJson<String?>(baseUnitId),
      'baseUnitCode': serializer.toJson<String?>(baseUnitCode),
      'stockQty': serializer.toJson<String>(stockQty),
      'avgCost': serializer.toJson<String>(avgCost),
      'conversionsJson': serializer.toJson<String>(conversionsJson),
      'formulation': serializer.toJson<String?>(formulation),
      'activeIngredient': serializer.toJson<String?>(activeIngredient),
      'phiDays': serializer.toJson<int?>(phiDays),
    };
  }

  Product copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    String? categoryId,
    Value<String?> categoryCode = const Value.absent(),
    String? name,
    Value<String?> baseUnitId = const Value.absent(),
    Value<String?> baseUnitCode = const Value.absent(),
    String? stockQty,
    String? avgCost,
    String? conversionsJson,
    Value<String?> formulation = const Value.absent(),
    Value<String?> activeIngredient = const Value.absent(),
    Value<int?> phiDays = const Value.absent(),
  }) => Product(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    categoryId: categoryId ?? this.categoryId,
    categoryCode: categoryCode.present ? categoryCode.value : this.categoryCode,
    name: name ?? this.name,
    baseUnitId: baseUnitId.present ? baseUnitId.value : this.baseUnitId,
    baseUnitCode: baseUnitCode.present ? baseUnitCode.value : this.baseUnitCode,
    stockQty: stockQty ?? this.stockQty,
    avgCost: avgCost ?? this.avgCost,
    conversionsJson: conversionsJson ?? this.conversionsJson,
    formulation: formulation.present ? formulation.value : this.formulation,
    activeIngredient: activeIngredient.present
        ? activeIngredient.value
        : this.activeIngredient,
    phiDays: phiDays.present ? phiDays.value : this.phiDays,
  );
  Product copyWithCompanion(ProductsCompanion data) {
    return Product(
      id: data.id.present ? data.id.value : this.id,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      localUpdatedAt: data.localUpdatedAt.present
          ? data.localUpdatedAt.value
          : this.localUpdatedAt,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      categoryCode: data.categoryCode.present
          ? data.categoryCode.value
          : this.categoryCode,
      name: data.name.present ? data.name.value : this.name,
      baseUnitId: data.baseUnitId.present
          ? data.baseUnitId.value
          : this.baseUnitId,
      baseUnitCode: data.baseUnitCode.present
          ? data.baseUnitCode.value
          : this.baseUnitCode,
      stockQty: data.stockQty.present ? data.stockQty.value : this.stockQty,
      avgCost: data.avgCost.present ? data.avgCost.value : this.avgCost,
      conversionsJson: data.conversionsJson.present
          ? data.conversionsJson.value
          : this.conversionsJson,
      formulation: data.formulation.present
          ? data.formulation.value
          : this.formulation,
      activeIngredient: data.activeIngredient.present
          ? data.activeIngredient.value
          : this.activeIngredient,
      phiDays: data.phiDays.present ? data.phiDays.value : this.phiDays,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Product(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('categoryId: $categoryId, ')
          ..write('categoryCode: $categoryCode, ')
          ..write('name: $name, ')
          ..write('baseUnitId: $baseUnitId, ')
          ..write('baseUnitCode: $baseUnitCode, ')
          ..write('stockQty: $stockQty, ')
          ..write('avgCost: $avgCost, ')
          ..write('conversionsJson: $conversionsJson, ')
          ..write('formulation: $formulation, ')
          ..write('activeIngredient: $activeIngredient, ')
          ..write('phiDays: $phiDays')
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
    categoryId,
    categoryCode,
    name,
    baseUnitId,
    baseUnitCode,
    stockQty,
    avgCost,
    conversionsJson,
    formulation,
    activeIngredient,
    phiDays,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Product &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.categoryId == this.categoryId &&
          other.categoryCode == this.categoryCode &&
          other.name == this.name &&
          other.baseUnitId == this.baseUnitId &&
          other.baseUnitCode == this.baseUnitCode &&
          other.stockQty == this.stockQty &&
          other.avgCost == this.avgCost &&
          other.conversionsJson == this.conversionsJson &&
          other.formulation == this.formulation &&
          other.activeIngredient == this.activeIngredient &&
          other.phiDays == this.phiDays);
}

class ProductsCompanion extends UpdateCompanion<Product> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String> categoryId;
  final Value<String?> categoryCode;
  final Value<String> name;
  final Value<String?> baseUnitId;
  final Value<String?> baseUnitCode;
  final Value<String> stockQty;
  final Value<String> avgCost;
  final Value<String> conversionsJson;
  final Value<String?> formulation;
  final Value<String?> activeIngredient;
  final Value<int?> phiDays;
  final Value<int> rowid;
  const ProductsCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.categoryCode = const Value.absent(),
    this.name = const Value.absent(),
    this.baseUnitId = const Value.absent(),
    this.baseUnitCode = const Value.absent(),
    this.stockQty = const Value.absent(),
    this.avgCost = const Value.absent(),
    this.conversionsJson = const Value.absent(),
    this.formulation = const Value.absent(),
    this.activeIngredient = const Value.absent(),
    this.phiDays = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProductsCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    required String categoryId,
    this.categoryCode = const Value.absent(),
    required String name,
    this.baseUnitId = const Value.absent(),
    this.baseUnitCode = const Value.absent(),
    this.stockQty = const Value.absent(),
    this.avgCost = const Value.absent(),
    this.conversionsJson = const Value.absent(),
    this.formulation = const Value.absent(),
    this.activeIngredient = const Value.absent(),
    this.phiDays = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       categoryId = Value(categoryId),
       name = Value(name);
  static Insertable<Product> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? categoryId,
    Expression<String>? categoryCode,
    Expression<String>? name,
    Expression<String>? baseUnitId,
    Expression<String>? baseUnitCode,
    Expression<String>? stockQty,
    Expression<String>? avgCost,
    Expression<String>? conversionsJson,
    Expression<String>? formulation,
    Expression<String>? activeIngredient,
    Expression<int>? phiDays,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (serverVersion != null) 'server_version': serverVersion,
      if (syncState != null) 'sync_state': syncState,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (categoryId != null) 'category_id': categoryId,
      if (categoryCode != null) 'category_code': categoryCode,
      if (name != null) 'name': name,
      if (baseUnitId != null) 'base_unit_id': baseUnitId,
      if (baseUnitCode != null) 'base_unit_code': baseUnitCode,
      if (stockQty != null) 'stock_qty': stockQty,
      if (avgCost != null) 'avg_cost': avgCost,
      if (conversionsJson != null) 'conversions_json': conversionsJson,
      if (formulation != null) 'formulation': formulation,
      if (activeIngredient != null) 'active_ingredient': activeIngredient,
      if (phiDays != null) 'phi_days': phiDays,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProductsCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String>? categoryId,
    Value<String?>? categoryCode,
    Value<String>? name,
    Value<String?>? baseUnitId,
    Value<String?>? baseUnitCode,
    Value<String>? stockQty,
    Value<String>? avgCost,
    Value<String>? conversionsJson,
    Value<String?>? formulation,
    Value<String?>? activeIngredient,
    Value<int?>? phiDays,
    Value<int>? rowid,
  }) {
    return ProductsCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      categoryId: categoryId ?? this.categoryId,
      categoryCode: categoryCode ?? this.categoryCode,
      name: name ?? this.name,
      baseUnitId: baseUnitId ?? this.baseUnitId,
      baseUnitCode: baseUnitCode ?? this.baseUnitCode,
      stockQty: stockQty ?? this.stockQty,
      avgCost: avgCost ?? this.avgCost,
      conversionsJson: conversionsJson ?? this.conversionsJson,
      formulation: formulation ?? this.formulation,
      activeIngredient: activeIngredient ?? this.activeIngredient,
      phiDays: phiDays ?? this.phiDays,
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
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (categoryCode.present) {
      map['category_code'] = Variable<String>(categoryCode.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (baseUnitId.present) {
      map['base_unit_id'] = Variable<String>(baseUnitId.value);
    }
    if (baseUnitCode.present) {
      map['base_unit_code'] = Variable<String>(baseUnitCode.value);
    }
    if (stockQty.present) {
      map['stock_qty'] = Variable<String>(stockQty.value);
    }
    if (avgCost.present) {
      map['avg_cost'] = Variable<String>(avgCost.value);
    }
    if (conversionsJson.present) {
      map['conversions_json'] = Variable<String>(conversionsJson.value);
    }
    if (formulation.present) {
      map['formulation'] = Variable<String>(formulation.value);
    }
    if (activeIngredient.present) {
      map['active_ingredient'] = Variable<String>(activeIngredient.value);
    }
    if (phiDays.present) {
      map['phi_days'] = Variable<int>(phiDays.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProductsCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('categoryId: $categoryId, ')
          ..write('categoryCode: $categoryCode, ')
          ..write('name: $name, ')
          ..write('baseUnitId: $baseUnitId, ')
          ..write('baseUnitCode: $baseUnitCode, ')
          ..write('stockQty: $stockQty, ')
          ..write('avgCost: $avgCost, ')
          ..write('conversionsJson: $conversionsJson, ')
          ..write('formulation: $formulation, ')
          ..write('activeIngredient: $activeIngredient, ')
          ..write('phiDays: $phiDays, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CropCyclesTable extends CropCycles
    with TableInfo<$CropCyclesTable, CropCycle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CropCyclesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _startDateMeta = const VerificationMeta(
    'startDate',
  );
  @override
  late final GeneratedColumn<String> startDate = GeneratedColumn<String>(
    'start_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  @override
  late final GeneratedColumn<String> endDate = GeneratedColumn<String>(
    'end_date',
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
    defaultValue: const Constant('OPEN'),
  );
  static const VerificationMeta _currentStageCodeMeta = const VerificationMeta(
    'currentStageCode',
  );
  @override
  late final GeneratedColumn<String> currentStageCode = GeneratedColumn<String>(
    'current_stage_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentStageNameMeta = const VerificationMeta(
    'currentStageName',
  );
  @override
  late final GeneratedColumn<String> currentStageName = GeneratedColumn<String>(
    'current_stage_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentStageExpectedEndMeta =
      const VerificationMeta('currentStageExpectedEnd');
  @override
  late final GeneratedColumn<String> currentStageExpectedEnd =
      GeneratedColumn<String>(
        'current_stage_expected_end',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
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
    startDate,
    endDate,
    status,
    currentStageCode,
    currentStageName,
    currentStageExpectedEnd,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'crop_cycles';
  @override
  VerificationContext validateIntegrity(
    Insertable<CropCycle> instance, {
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
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('end_date')) {
      context.handle(
        _endDateMeta,
        endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('current_stage_code')) {
      context.handle(
        _currentStageCodeMeta,
        currentStageCode.isAcceptableOrUnknown(
          data['current_stage_code']!,
          _currentStageCodeMeta,
        ),
      );
    }
    if (data.containsKey('current_stage_name')) {
      context.handle(
        _currentStageNameMeta,
        currentStageName.isAcceptableOrUnknown(
          data['current_stage_name']!,
          _currentStageNameMeta,
        ),
      );
    }
    if (data.containsKey('current_stage_expected_end')) {
      context.handle(
        _currentStageExpectedEndMeta,
        currentStageExpectedEnd.isAcceptableOrUnknown(
          data['current_stage_expected_end']!,
          _currentStageExpectedEndMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CropCycle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CropCycle(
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
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_date'],
      )!,
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_date'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      currentStageCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_stage_code'],
      ),
      currentStageName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_stage_name'],
      ),
      currentStageExpectedEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_stage_expected_end'],
      ),
    );
  }

  @override
  $CropCyclesTable createAlias(String alias) {
    return $CropCyclesTable(attachedDatabase, alias);
  }
}

class CropCycle extends DataClass implements Insertable<CropCycle> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;
  final String orchardId;
  final String name;
  final String startDate;
  final String? endDate;
  final String status;
  final String? currentStageCode;
  final String? currentStageName;
  final String? currentStageExpectedEnd;
  const CropCycle({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    required this.orchardId,
    required this.name,
    required this.startDate,
    this.endDate,
    required this.status,
    this.currentStageCode,
    this.currentStageName,
    this.currentStageExpectedEnd,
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
    map['start_date'] = Variable<String>(startDate);
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<String>(endDate);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || currentStageCode != null) {
      map['current_stage_code'] = Variable<String>(currentStageCode);
    }
    if (!nullToAbsent || currentStageName != null) {
      map['current_stage_name'] = Variable<String>(currentStageName);
    }
    if (!nullToAbsent || currentStageExpectedEnd != null) {
      map['current_stage_expected_end'] = Variable<String>(
        currentStageExpectedEnd,
      );
    }
    return map;
  }

  CropCyclesCompanion toCompanion(bool nullToAbsent) {
    return CropCyclesCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      orchardId: Value(orchardId),
      name: Value(name),
      startDate: Value(startDate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      status: Value(status),
      currentStageCode: currentStageCode == null && nullToAbsent
          ? const Value.absent()
          : Value(currentStageCode),
      currentStageName: currentStageName == null && nullToAbsent
          ? const Value.absent()
          : Value(currentStageName),
      currentStageExpectedEnd: currentStageExpectedEnd == null && nullToAbsent
          ? const Value.absent()
          : Value(currentStageExpectedEnd),
    );
  }

  factory CropCycle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CropCycle(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      orchardId: serializer.fromJson<String>(json['orchardId']),
      name: serializer.fromJson<String>(json['name']),
      startDate: serializer.fromJson<String>(json['startDate']),
      endDate: serializer.fromJson<String?>(json['endDate']),
      status: serializer.fromJson<String>(json['status']),
      currentStageCode: serializer.fromJson<String?>(json['currentStageCode']),
      currentStageName: serializer.fromJson<String?>(json['currentStageName']),
      currentStageExpectedEnd: serializer.fromJson<String?>(
        json['currentStageExpectedEnd'],
      ),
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
      'startDate': serializer.toJson<String>(startDate),
      'endDate': serializer.toJson<String?>(endDate),
      'status': serializer.toJson<String>(status),
      'currentStageCode': serializer.toJson<String?>(currentStageCode),
      'currentStageName': serializer.toJson<String?>(currentStageName),
      'currentStageExpectedEnd': serializer.toJson<String?>(
        currentStageExpectedEnd,
      ),
    };
  }

  CropCycle copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    String? orchardId,
    String? name,
    String? startDate,
    Value<String?> endDate = const Value.absent(),
    String? status,
    Value<String?> currentStageCode = const Value.absent(),
    Value<String?> currentStageName = const Value.absent(),
    Value<String?> currentStageExpectedEnd = const Value.absent(),
  }) => CropCycle(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    orchardId: orchardId ?? this.orchardId,
    name: name ?? this.name,
    startDate: startDate ?? this.startDate,
    endDate: endDate.present ? endDate.value : this.endDate,
    status: status ?? this.status,
    currentStageCode: currentStageCode.present
        ? currentStageCode.value
        : this.currentStageCode,
    currentStageName: currentStageName.present
        ? currentStageName.value
        : this.currentStageName,
    currentStageExpectedEnd: currentStageExpectedEnd.present
        ? currentStageExpectedEnd.value
        : this.currentStageExpectedEnd,
  );
  CropCycle copyWithCompanion(CropCyclesCompanion data) {
    return CropCycle(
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
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      status: data.status.present ? data.status.value : this.status,
      currentStageCode: data.currentStageCode.present
          ? data.currentStageCode.value
          : this.currentStageCode,
      currentStageName: data.currentStageName.present
          ? data.currentStageName.value
          : this.currentStageName,
      currentStageExpectedEnd: data.currentStageExpectedEnd.present
          ? data.currentStageExpectedEnd.value
          : this.currentStageExpectedEnd,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CropCycle(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('orchardId: $orchardId, ')
          ..write('name: $name, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('status: $status, ')
          ..write('currentStageCode: $currentStageCode, ')
          ..write('currentStageName: $currentStageName, ')
          ..write('currentStageExpectedEnd: $currentStageExpectedEnd')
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
    startDate,
    endDate,
    status,
    currentStageCode,
    currentStageName,
    currentStageExpectedEnd,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CropCycle &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.orchardId == this.orchardId &&
          other.name == this.name &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.status == this.status &&
          other.currentStageCode == this.currentStageCode &&
          other.currentStageName == this.currentStageName &&
          other.currentStageExpectedEnd == this.currentStageExpectedEnd);
}

class CropCyclesCompanion extends UpdateCompanion<CropCycle> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String> orchardId;
  final Value<String> name;
  final Value<String> startDate;
  final Value<String?> endDate;
  final Value<String> status;
  final Value<String?> currentStageCode;
  final Value<String?> currentStageName;
  final Value<String?> currentStageExpectedEnd;
  final Value<int> rowid;
  const CropCyclesCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.orchardId = const Value.absent(),
    this.name = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.status = const Value.absent(),
    this.currentStageCode = const Value.absent(),
    this.currentStageName = const Value.absent(),
    this.currentStageExpectedEnd = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CropCyclesCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    required String orchardId,
    required String name,
    required String startDate,
    this.endDate = const Value.absent(),
    this.status = const Value.absent(),
    this.currentStageCode = const Value.absent(),
    this.currentStageName = const Value.absent(),
    this.currentStageExpectedEnd = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       orchardId = Value(orchardId),
       name = Value(name),
       startDate = Value(startDate);
  static Insertable<CropCycle> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? orchardId,
    Expression<String>? name,
    Expression<String>? startDate,
    Expression<String>? endDate,
    Expression<String>? status,
    Expression<String>? currentStageCode,
    Expression<String>? currentStageName,
    Expression<String>? currentStageExpectedEnd,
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
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (status != null) 'status': status,
      if (currentStageCode != null) 'current_stage_code': currentStageCode,
      if (currentStageName != null) 'current_stage_name': currentStageName,
      if (currentStageExpectedEnd != null)
        'current_stage_expected_end': currentStageExpectedEnd,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CropCyclesCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String>? orchardId,
    Value<String>? name,
    Value<String>? startDate,
    Value<String?>? endDate,
    Value<String>? status,
    Value<String?>? currentStageCode,
    Value<String?>? currentStageName,
    Value<String?>? currentStageExpectedEnd,
    Value<int>? rowid,
  }) {
    return CropCyclesCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      orchardId: orchardId ?? this.orchardId,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      currentStageCode: currentStageCode ?? this.currentStageCode,
      currentStageName: currentStageName ?? this.currentStageName,
      currentStageExpectedEnd:
          currentStageExpectedEnd ?? this.currentStageExpectedEnd,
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
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(endDate.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (currentStageCode.present) {
      map['current_stage_code'] = Variable<String>(currentStageCode.value);
    }
    if (currentStageName.present) {
      map['current_stage_name'] = Variable<String>(currentStageName.value);
    }
    if (currentStageExpectedEnd.present) {
      map['current_stage_expected_end'] = Variable<String>(
        currentStageExpectedEnd.value,
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CropCyclesCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('orchardId: $orchardId, ')
          ..write('name: $name, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('status: $status, ')
          ..write('currentStageCode: $currentStageCode, ')
          ..write('currentStageName: $currentStageName, ')
          ..write('currentStageExpectedEnd: $currentStageExpectedEnd, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ActivitiesTable extends Activities
    with TableInfo<$ActivitiesTable, Activity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ActivitiesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _typeCodeMeta = const VerificationMeta(
    'typeCode',
  );
  @override
  late final GeneratedColumn<String> typeCode = GeneratedColumn<String>(
    'type_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeNameMeta = const VerificationMeta(
    'typeName',
  );
  @override
  late final GeneratedColumn<String> typeName = GeneratedColumn<String>(
    'type_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _performedOnMeta = const VerificationMeta(
    'performedOn',
  );
  @override
  late final GeneratedColumn<String> performedOn = GeneratedColumn<String>(
    'performed_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orchardIdsMeta = const VerificationMeta(
    'orchardIds',
  );
  @override
  late final GeneratedColumn<String> orchardIds = GeneratedColumn<String>(
    'orchard_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orchardNamesMeta = const VerificationMeta(
    'orchardNames',
  );
  @override
  late final GeneratedColumn<String> orchardNames = GeneratedColumn<String>(
    'orchard_names',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _totalCostMeta = const VerificationMeta(
    'totalCost',
  );
  @override
  late final GeneratedColumn<String> totalCost = GeneratedColumn<String>(
    'total_cost',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _provisionalCostMeta = const VerificationMeta(
    'provisionalCost',
  );
  @override
  late final GeneratedColumn<String> provisionalCost = GeneratedColumn<String>(
    'provisional_cost',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    typeCode,
    typeName,
    performedOn,
    status,
    orchardIds,
    orchardNames,
    summary,
    totalCost,
    provisionalCost,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'activities';
  @override
  VerificationContext validateIntegrity(
    Insertable<Activity> instance, {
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
    if (data.containsKey('type_code')) {
      context.handle(
        _typeCodeMeta,
        typeCode.isAcceptableOrUnknown(data['type_code']!, _typeCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeCodeMeta);
    }
    if (data.containsKey('type_name')) {
      context.handle(
        _typeNameMeta,
        typeName.isAcceptableOrUnknown(data['type_name']!, _typeNameMeta),
      );
    } else if (isInserting) {
      context.missing(_typeNameMeta);
    }
    if (data.containsKey('performed_on')) {
      context.handle(
        _performedOnMeta,
        performedOn.isAcceptableOrUnknown(
          data['performed_on']!,
          _performedOnMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_performedOnMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('orchard_ids')) {
      context.handle(
        _orchardIdsMeta,
        orchardIds.isAcceptableOrUnknown(data['orchard_ids']!, _orchardIdsMeta),
      );
    } else if (isInserting) {
      context.missing(_orchardIdsMeta);
    }
    if (data.containsKey('orchard_names')) {
      context.handle(
        _orchardNamesMeta,
        orchardNames.isAcceptableOrUnknown(
          data['orchard_names']!,
          _orchardNamesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_orchardNamesMeta);
    }
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    }
    if (data.containsKey('total_cost')) {
      context.handle(
        _totalCostMeta,
        totalCost.isAcceptableOrUnknown(data['total_cost']!, _totalCostMeta),
      );
    }
    if (data.containsKey('provisional_cost')) {
      context.handle(
        _provisionalCostMeta,
        provisionalCost.isAcceptableOrUnknown(
          data['provisional_cost']!,
          _provisionalCostMeta,
        ),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Activity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Activity(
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
      typeCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type_code'],
      )!,
      typeName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type_name'],
      )!,
      performedOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}performed_on'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      orchardIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}orchard_ids'],
      )!,
      orchardNames: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}orchard_names'],
      )!,
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      )!,
      totalCost: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}total_cost'],
      ),
      provisionalCost: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provisional_cost'],
      ),
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $ActivitiesTable createAlias(String alias) {
    return $ActivitiesTable(attachedDatabase, alias);
  }
}

class Activity extends DataClass implements Insertable<Activity> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;
  final String typeCode;
  final String typeName;
  final String performedOn;
  final String status;

  /// JSON: danh sách id vườn, để lọc theo vườn.
  final String orchardIds;
  final String orchardNames;
  final String summary;

  /// Chi phí do server tính sau khi xác nhận; null nếu chưa có.
  final String? totalCost;

  /// Chi phí tạm tính trên máy theo giá bình quân đã đồng bộ.
  final String? provisionalCost;
  final String payload;
  const Activity({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    required this.typeCode,
    required this.typeName,
    required this.performedOn,
    required this.status,
    required this.orchardIds,
    required this.orchardNames,
    required this.summary,
    this.totalCost,
    this.provisionalCost,
    required this.payload,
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
    map['type_code'] = Variable<String>(typeCode);
    map['type_name'] = Variable<String>(typeName);
    map['performed_on'] = Variable<String>(performedOn);
    map['status'] = Variable<String>(status);
    map['orchard_ids'] = Variable<String>(orchardIds);
    map['orchard_names'] = Variable<String>(orchardNames);
    map['summary'] = Variable<String>(summary);
    if (!nullToAbsent || totalCost != null) {
      map['total_cost'] = Variable<String>(totalCost);
    }
    if (!nullToAbsent || provisionalCost != null) {
      map['provisional_cost'] = Variable<String>(provisionalCost);
    }
    map['payload'] = Variable<String>(payload);
    return map;
  }

  ActivitiesCompanion toCompanion(bool nullToAbsent) {
    return ActivitiesCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      typeCode: Value(typeCode),
      typeName: Value(typeName),
      performedOn: Value(performedOn),
      status: Value(status),
      orchardIds: Value(orchardIds),
      orchardNames: Value(orchardNames),
      summary: Value(summary),
      totalCost: totalCost == null && nullToAbsent
          ? const Value.absent()
          : Value(totalCost),
      provisionalCost: provisionalCost == null && nullToAbsent
          ? const Value.absent()
          : Value(provisionalCost),
      payload: Value(payload),
    );
  }

  factory Activity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Activity(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      typeCode: serializer.fromJson<String>(json['typeCode']),
      typeName: serializer.fromJson<String>(json['typeName']),
      performedOn: serializer.fromJson<String>(json['performedOn']),
      status: serializer.fromJson<String>(json['status']),
      orchardIds: serializer.fromJson<String>(json['orchardIds']),
      orchardNames: serializer.fromJson<String>(json['orchardNames']),
      summary: serializer.fromJson<String>(json['summary']),
      totalCost: serializer.fromJson<String?>(json['totalCost']),
      provisionalCost: serializer.fromJson<String?>(json['provisionalCost']),
      payload: serializer.fromJson<String>(json['payload']),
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
      'typeCode': serializer.toJson<String>(typeCode),
      'typeName': serializer.toJson<String>(typeName),
      'performedOn': serializer.toJson<String>(performedOn),
      'status': serializer.toJson<String>(status),
      'orchardIds': serializer.toJson<String>(orchardIds),
      'orchardNames': serializer.toJson<String>(orchardNames),
      'summary': serializer.toJson<String>(summary),
      'totalCost': serializer.toJson<String?>(totalCost),
      'provisionalCost': serializer.toJson<String?>(provisionalCost),
      'payload': serializer.toJson<String>(payload),
    };
  }

  Activity copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    String? typeCode,
    String? typeName,
    String? performedOn,
    String? status,
    String? orchardIds,
    String? orchardNames,
    String? summary,
    Value<String?> totalCost = const Value.absent(),
    Value<String?> provisionalCost = const Value.absent(),
    String? payload,
  }) => Activity(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    typeCode: typeCode ?? this.typeCode,
    typeName: typeName ?? this.typeName,
    performedOn: performedOn ?? this.performedOn,
    status: status ?? this.status,
    orchardIds: orchardIds ?? this.orchardIds,
    orchardNames: orchardNames ?? this.orchardNames,
    summary: summary ?? this.summary,
    totalCost: totalCost.present ? totalCost.value : this.totalCost,
    provisionalCost: provisionalCost.present
        ? provisionalCost.value
        : this.provisionalCost,
    payload: payload ?? this.payload,
  );
  Activity copyWithCompanion(ActivitiesCompanion data) {
    return Activity(
      id: data.id.present ? data.id.value : this.id,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      localUpdatedAt: data.localUpdatedAt.present
          ? data.localUpdatedAt.value
          : this.localUpdatedAt,
      typeCode: data.typeCode.present ? data.typeCode.value : this.typeCode,
      typeName: data.typeName.present ? data.typeName.value : this.typeName,
      performedOn: data.performedOn.present
          ? data.performedOn.value
          : this.performedOn,
      status: data.status.present ? data.status.value : this.status,
      orchardIds: data.orchardIds.present
          ? data.orchardIds.value
          : this.orchardIds,
      orchardNames: data.orchardNames.present
          ? data.orchardNames.value
          : this.orchardNames,
      summary: data.summary.present ? data.summary.value : this.summary,
      totalCost: data.totalCost.present ? data.totalCost.value : this.totalCost,
      provisionalCost: data.provisionalCost.present
          ? data.provisionalCost.value
          : this.provisionalCost,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Activity(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('typeCode: $typeCode, ')
          ..write('typeName: $typeName, ')
          ..write('performedOn: $performedOn, ')
          ..write('status: $status, ')
          ..write('orchardIds: $orchardIds, ')
          ..write('orchardNames: $orchardNames, ')
          ..write('summary: $summary, ')
          ..write('totalCost: $totalCost, ')
          ..write('provisionalCost: $provisionalCost, ')
          ..write('payload: $payload')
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
    typeCode,
    typeName,
    performedOn,
    status,
    orchardIds,
    orchardNames,
    summary,
    totalCost,
    provisionalCost,
    payload,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Activity &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.typeCode == this.typeCode &&
          other.typeName == this.typeName &&
          other.performedOn == this.performedOn &&
          other.status == this.status &&
          other.orchardIds == this.orchardIds &&
          other.orchardNames == this.orchardNames &&
          other.summary == this.summary &&
          other.totalCost == this.totalCost &&
          other.provisionalCost == this.provisionalCost &&
          other.payload == this.payload);
}

class ActivitiesCompanion extends UpdateCompanion<Activity> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String> typeCode;
  final Value<String> typeName;
  final Value<String> performedOn;
  final Value<String> status;
  final Value<String> orchardIds;
  final Value<String> orchardNames;
  final Value<String> summary;
  final Value<String?> totalCost;
  final Value<String?> provisionalCost;
  final Value<String> payload;
  final Value<int> rowid;
  const ActivitiesCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.typeCode = const Value.absent(),
    this.typeName = const Value.absent(),
    this.performedOn = const Value.absent(),
    this.status = const Value.absent(),
    this.orchardIds = const Value.absent(),
    this.orchardNames = const Value.absent(),
    this.summary = const Value.absent(),
    this.totalCost = const Value.absent(),
    this.provisionalCost = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ActivitiesCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    required String typeCode,
    required String typeName,
    required String performedOn,
    required String status,
    required String orchardIds,
    required String orchardNames,
    this.summary = const Value.absent(),
    this.totalCost = const Value.absent(),
    this.provisionalCost = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       typeCode = Value(typeCode),
       typeName = Value(typeName),
       performedOn = Value(performedOn),
       status = Value(status),
       orchardIds = Value(orchardIds),
       orchardNames = Value(orchardNames);
  static Insertable<Activity> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? typeCode,
    Expression<String>? typeName,
    Expression<String>? performedOn,
    Expression<String>? status,
    Expression<String>? orchardIds,
    Expression<String>? orchardNames,
    Expression<String>? summary,
    Expression<String>? totalCost,
    Expression<String>? provisionalCost,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (serverVersion != null) 'server_version': serverVersion,
      if (syncState != null) 'sync_state': syncState,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (typeCode != null) 'type_code': typeCode,
      if (typeName != null) 'type_name': typeName,
      if (performedOn != null) 'performed_on': performedOn,
      if (status != null) 'status': status,
      if (orchardIds != null) 'orchard_ids': orchardIds,
      if (orchardNames != null) 'orchard_names': orchardNames,
      if (summary != null) 'summary': summary,
      if (totalCost != null) 'total_cost': totalCost,
      if (provisionalCost != null) 'provisional_cost': provisionalCost,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ActivitiesCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String>? typeCode,
    Value<String>? typeName,
    Value<String>? performedOn,
    Value<String>? status,
    Value<String>? orchardIds,
    Value<String>? orchardNames,
    Value<String>? summary,
    Value<String?>? totalCost,
    Value<String?>? provisionalCost,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return ActivitiesCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      typeCode: typeCode ?? this.typeCode,
      typeName: typeName ?? this.typeName,
      performedOn: performedOn ?? this.performedOn,
      status: status ?? this.status,
      orchardIds: orchardIds ?? this.orchardIds,
      orchardNames: orchardNames ?? this.orchardNames,
      summary: summary ?? this.summary,
      totalCost: totalCost ?? this.totalCost,
      provisionalCost: provisionalCost ?? this.provisionalCost,
      payload: payload ?? this.payload,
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
    if (typeCode.present) {
      map['type_code'] = Variable<String>(typeCode.value);
    }
    if (typeName.present) {
      map['type_name'] = Variable<String>(typeName.value);
    }
    if (performedOn.present) {
      map['performed_on'] = Variable<String>(performedOn.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (orchardIds.present) {
      map['orchard_ids'] = Variable<String>(orchardIds.value);
    }
    if (orchardNames.present) {
      map['orchard_names'] = Variable<String>(orchardNames.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (totalCost.present) {
      map['total_cost'] = Variable<String>(totalCost.value);
    }
    if (provisionalCost.present) {
      map['provisional_cost'] = Variable<String>(provisionalCost.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ActivitiesCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('typeCode: $typeCode, ')
          ..write('typeName: $typeName, ')
          ..write('performedOn: $performedOn, ')
          ..write('status: $status, ')
          ..write('orchardIds: $orchardIds, ')
          ..write('orchardNames: $orchardNames, ')
          ..write('summary: $summary, ')
          ..write('totalCost: $totalCost, ')
          ..write('provisionalCost: $provisionalCost, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LedgerRecordsTable extends LedgerRecords
    with TableInfo<$LedgerRecordsTable, LedgerRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LedgerRecordsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orchardIdMeta = const VerificationMeta(
    'orchardId',
  );
  @override
  late final GeneratedColumn<String> orchardId = GeneratedColumn<String>(
    'orchard_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subtitleMeta = const VerificationMeta(
    'subtitle',
  );
  @override
  late final GeneratedColumn<String> subtitle = GeneratedColumn<String>(
    'subtitle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<String> amount = GeneratedColumn<String>(
    'amount',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<String> quantity = GeneratedColumn<String>(
    'quantity',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _saleIdMeta = const VerificationMeta('saleId');
  @override
  late final GeneratedColumn<String> saleId = GeneratedColumn<String>(
    'sale_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    kind,
    orchardId,
    occurredOn,
    status,
    title,
    subtitle,
    direction,
    amount,
    quantity,
    saleId,
    data,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ledger_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<LedgerRecord> instance, {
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
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('orchard_id')) {
      context.handle(
        _orchardIdMeta,
        orchardId.isAcceptableOrUnknown(data['orchard_id']!, _orchardIdMeta),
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
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('subtitle')) {
      context.handle(
        _subtitleMeta,
        subtitle.isAcceptableOrUnknown(data['subtitle']!, _subtitleMeta),
      );
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    }
    if (data.containsKey('sale_id')) {
      context.handle(
        _saleIdMeta,
        saleId.isAcceptableOrUnknown(data['sale_id']!, _saleIdMeta),
      );
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LedgerRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LedgerRecord(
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
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      orchardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}orchard_id'],
      ),
      occurredOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurred_on'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      subtitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      ),
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}amount'],
      ),
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quantity'],
      ),
      saleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sale_id'],
      ),
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data'],
      )!,
    );
  }

  @override
  $LedgerRecordsTable createAlias(String alias) {
    return $LedgerRecordsTable(attachedDatabase, alias);
  }
}

class LedgerRecord extends DataClass implements Insertable<LedgerRecord> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;

  /// harvest | sale | finance_txn
  final String kind;
  final String? orchardId;
  final String occurredOn;
  final String status;
  final String title;
  final String subtitle;

  /// IN (khoản thu) | OUT (khoản chi); null với thu hoạch.
  final String? direction;
  final String? amount;

  /// Tổng kg (thu hoạch, phiếu bán).
  final String? quantity;
  final String? saleId;
  final String data;
  const LedgerRecord({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    required this.kind,
    this.orchardId,
    required this.occurredOn,
    required this.status,
    required this.title,
    required this.subtitle,
    this.direction,
    this.amount,
    this.quantity,
    this.saleId,
    required this.data,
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
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || orchardId != null) {
      map['orchard_id'] = Variable<String>(orchardId);
    }
    map['occurred_on'] = Variable<String>(occurredOn);
    map['status'] = Variable<String>(status);
    map['title'] = Variable<String>(title);
    map['subtitle'] = Variable<String>(subtitle);
    if (!nullToAbsent || direction != null) {
      map['direction'] = Variable<String>(direction);
    }
    if (!nullToAbsent || amount != null) {
      map['amount'] = Variable<String>(amount);
    }
    if (!nullToAbsent || quantity != null) {
      map['quantity'] = Variable<String>(quantity);
    }
    if (!nullToAbsent || saleId != null) {
      map['sale_id'] = Variable<String>(saleId);
    }
    map['data'] = Variable<String>(data);
    return map;
  }

  LedgerRecordsCompanion toCompanion(bool nullToAbsent) {
    return LedgerRecordsCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      kind: Value(kind),
      orchardId: orchardId == null && nullToAbsent
          ? const Value.absent()
          : Value(orchardId),
      occurredOn: Value(occurredOn),
      status: Value(status),
      title: Value(title),
      subtitle: Value(subtitle),
      direction: direction == null && nullToAbsent
          ? const Value.absent()
          : Value(direction),
      amount: amount == null && nullToAbsent
          ? const Value.absent()
          : Value(amount),
      quantity: quantity == null && nullToAbsent
          ? const Value.absent()
          : Value(quantity),
      saleId: saleId == null && nullToAbsent
          ? const Value.absent()
          : Value(saleId),
      data: Value(data),
    );
  }

  factory LedgerRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LedgerRecord(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      kind: serializer.fromJson<String>(json['kind']),
      orchardId: serializer.fromJson<String?>(json['orchardId']),
      occurredOn: serializer.fromJson<String>(json['occurredOn']),
      status: serializer.fromJson<String>(json['status']),
      title: serializer.fromJson<String>(json['title']),
      subtitle: serializer.fromJson<String>(json['subtitle']),
      direction: serializer.fromJson<String?>(json['direction']),
      amount: serializer.fromJson<String?>(json['amount']),
      quantity: serializer.fromJson<String?>(json['quantity']),
      saleId: serializer.fromJson<String?>(json['saleId']),
      data: serializer.fromJson<String>(json['data']),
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
      'kind': serializer.toJson<String>(kind),
      'orchardId': serializer.toJson<String?>(orchardId),
      'occurredOn': serializer.toJson<String>(occurredOn),
      'status': serializer.toJson<String>(status),
      'title': serializer.toJson<String>(title),
      'subtitle': serializer.toJson<String>(subtitle),
      'direction': serializer.toJson<String?>(direction),
      'amount': serializer.toJson<String?>(amount),
      'quantity': serializer.toJson<String?>(quantity),
      'saleId': serializer.toJson<String?>(saleId),
      'data': serializer.toJson<String>(data),
    };
  }

  LedgerRecord copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    String? kind,
    Value<String?> orchardId = const Value.absent(),
    String? occurredOn,
    String? status,
    String? title,
    String? subtitle,
    Value<String?> direction = const Value.absent(),
    Value<String?> amount = const Value.absent(),
    Value<String?> quantity = const Value.absent(),
    Value<String?> saleId = const Value.absent(),
    String? data,
  }) => LedgerRecord(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    kind: kind ?? this.kind,
    orchardId: orchardId.present ? orchardId.value : this.orchardId,
    occurredOn: occurredOn ?? this.occurredOn,
    status: status ?? this.status,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    direction: direction.present ? direction.value : this.direction,
    amount: amount.present ? amount.value : this.amount,
    quantity: quantity.present ? quantity.value : this.quantity,
    saleId: saleId.present ? saleId.value : this.saleId,
    data: data ?? this.data,
  );
  LedgerRecord copyWithCompanion(LedgerRecordsCompanion data) {
    return LedgerRecord(
      id: data.id.present ? data.id.value : this.id,
      farmId: data.farmId.present ? data.farmId.value : this.farmId,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      localUpdatedAt: data.localUpdatedAt.present
          ? data.localUpdatedAt.value
          : this.localUpdatedAt,
      kind: data.kind.present ? data.kind.value : this.kind,
      orchardId: data.orchardId.present ? data.orchardId.value : this.orchardId,
      occurredOn: data.occurredOn.present
          ? data.occurredOn.value
          : this.occurredOn,
      status: data.status.present ? data.status.value : this.status,
      title: data.title.present ? data.title.value : this.title,
      subtitle: data.subtitle.present ? data.subtitle.value : this.subtitle,
      direction: data.direction.present ? data.direction.value : this.direction,
      amount: data.amount.present ? data.amount.value : this.amount,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      saleId: data.saleId.present ? data.saleId.value : this.saleId,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LedgerRecord(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('kind: $kind, ')
          ..write('orchardId: $orchardId, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('direction: $direction, ')
          ..write('amount: $amount, ')
          ..write('quantity: $quantity, ')
          ..write('saleId: $saleId, ')
          ..write('data: $data')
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
    kind,
    orchardId,
    occurredOn,
    status,
    title,
    subtitle,
    direction,
    amount,
    quantity,
    saleId,
    data,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LedgerRecord &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.kind == this.kind &&
          other.orchardId == this.orchardId &&
          other.occurredOn == this.occurredOn &&
          other.status == this.status &&
          other.title == this.title &&
          other.subtitle == this.subtitle &&
          other.direction == this.direction &&
          other.amount == this.amount &&
          other.quantity == this.quantity &&
          other.saleId == this.saleId &&
          other.data == this.data);
}

class LedgerRecordsCompanion extends UpdateCompanion<LedgerRecord> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String> kind;
  final Value<String?> orchardId;
  final Value<String> occurredOn;
  final Value<String> status;
  final Value<String> title;
  final Value<String> subtitle;
  final Value<String?> direction;
  final Value<String?> amount;
  final Value<String?> quantity;
  final Value<String?> saleId;
  final Value<String> data;
  final Value<int> rowid;
  const LedgerRecordsCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.orchardId = const Value.absent(),
    this.occurredOn = const Value.absent(),
    this.status = const Value.absent(),
    this.title = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.direction = const Value.absent(),
    this.amount = const Value.absent(),
    this.quantity = const Value.absent(),
    this.saleId = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LedgerRecordsCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    required String kind,
    this.orchardId = const Value.absent(),
    required String occurredOn,
    required String status,
    required String title,
    this.subtitle = const Value.absent(),
    this.direction = const Value.absent(),
    this.amount = const Value.absent(),
    this.quantity = const Value.absent(),
    this.saleId = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       kind = Value(kind),
       occurredOn = Value(occurredOn),
       status = Value(status),
       title = Value(title);
  static Insertable<LedgerRecord> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? kind,
    Expression<String>? orchardId,
    Expression<String>? occurredOn,
    Expression<String>? status,
    Expression<String>? title,
    Expression<String>? subtitle,
    Expression<String>? direction,
    Expression<String>? amount,
    Expression<String>? quantity,
    Expression<String>? saleId,
    Expression<String>? data,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (serverVersion != null) 'server_version': serverVersion,
      if (syncState != null) 'sync_state': syncState,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (kind != null) 'kind': kind,
      if (orchardId != null) 'orchard_id': orchardId,
      if (occurredOn != null) 'occurred_on': occurredOn,
      if (status != null) 'status': status,
      if (title != null) 'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (direction != null) 'direction': direction,
      if (amount != null) 'amount': amount,
      if (quantity != null) 'quantity': quantity,
      if (saleId != null) 'sale_id': saleId,
      if (data != null) 'data': data,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LedgerRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String>? kind,
    Value<String?>? orchardId,
    Value<String>? occurredOn,
    Value<String>? status,
    Value<String>? title,
    Value<String>? subtitle,
    Value<String?>? direction,
    Value<String?>? amount,
    Value<String?>? quantity,
    Value<String?>? saleId,
    Value<String>? data,
    Value<int>? rowid,
  }) {
    return LedgerRecordsCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      kind: kind ?? this.kind,
      orchardId: orchardId ?? this.orchardId,
      occurredOn: occurredOn ?? this.occurredOn,
      status: status ?? this.status,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      direction: direction ?? this.direction,
      amount: amount ?? this.amount,
      quantity: quantity ?? this.quantity,
      saleId: saleId ?? this.saleId,
      data: data ?? this.data,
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
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (orchardId.present) {
      map['orchard_id'] = Variable<String>(orchardId.value);
    }
    if (occurredOn.present) {
      map['occurred_on'] = Variable<String>(occurredOn.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (subtitle.present) {
      map['subtitle'] = Variable<String>(subtitle.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (amount.present) {
      map['amount'] = Variable<String>(amount.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<String>(quantity.value);
    }
    if (saleId.present) {
      map['sale_id'] = Variable<String>(saleId.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LedgerRecordsCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('kind: $kind, ')
          ..write('orchardId: $orchardId, ')
          ..write('occurredOn: $occurredOn, ')
          ..write('status: $status, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('direction: $direction, ')
          ..write('amount: $amount, ')
          ..write('quantity: $quantity, ')
          ..write('saleId: $saleId, ')
          ..write('data: $data, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, TaskRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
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
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _orchardNameMeta = const VerificationMeta(
    'orchardName',
  );
  @override
  late final GeneratedColumn<String> orchardName = GeneratedColumn<String>(
    'orchard_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activityTypeCodeMeta = const VerificationMeta(
    'activityTypeCode',
  );
  @override
  late final GeneratedColumn<String> activityTypeCode = GeneratedColumn<String>(
    'activity_type_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activityTypeNameMeta = const VerificationMeta(
    'activityTypeName',
  );
  @override
  late final GeneratedColumn<String> activityTypeName = GeneratedColumn<String>(
    'activity_type_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueOnMeta = const VerificationMeta('dueOn');
  @override
  late final GeneratedColumn<String> dueOn = GeneratedColumn<String>(
    'due_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueTimeMeta = const VerificationMeta(
    'dueTime',
  );
  @override
  late final GeneratedColumn<String> dueTime = GeneratedColumn<String>(
    'due_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repeatDaysMeta = const VerificationMeta(
    'repeatDays',
  );
  @override
  late final GeneratedColumn<int> repeatDays = GeneratedColumn<int>(
    'repeat_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _assigneeIdMeta = const VerificationMeta(
    'assigneeId',
  );
  @override
  late final GeneratedColumn<String> assigneeId = GeneratedColumn<String>(
    'assignee_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _assigneeNameMeta = const VerificationMeta(
    'assigneeName',
  );
  @override
  late final GeneratedColumn<String> assigneeName = GeneratedColumn<String>(
    'assignee_name',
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
    defaultValue: const Constant('OPEN'),
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _doneByNameMeta = const VerificationMeta(
    'doneByName',
  );
  @override
  late final GeneratedColumn<String> doneByName = GeneratedColumn<String>(
    'done_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activityIdMeta = const VerificationMeta(
    'activityId',
  );
  @override
  late final GeneratedColumn<String> activityId = GeneratedColumn<String>(
    'activity_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    farmId,
    serverVersion,
    syncState,
    localUpdatedAt,
    orchardId,
    orchardName,
    title,
    activityTypeCode,
    activityTypeName,
    dueOn,
    dueTime,
    repeatDays,
    assigneeId,
    assigneeName,
    notes,
    status,
    doneAt,
    doneByName,
    activityId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<TaskRow> instance, {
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
    }
    if (data.containsKey('orchard_name')) {
      context.handle(
        _orchardNameMeta,
        orchardName.isAcceptableOrUnknown(
          data['orchard_name']!,
          _orchardNameMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('activity_type_code')) {
      context.handle(
        _activityTypeCodeMeta,
        activityTypeCode.isAcceptableOrUnknown(
          data['activity_type_code']!,
          _activityTypeCodeMeta,
        ),
      );
    }
    if (data.containsKey('activity_type_name')) {
      context.handle(
        _activityTypeNameMeta,
        activityTypeName.isAcceptableOrUnknown(
          data['activity_type_name']!,
          _activityTypeNameMeta,
        ),
      );
    }
    if (data.containsKey('due_on')) {
      context.handle(
        _dueOnMeta,
        dueOn.isAcceptableOrUnknown(data['due_on']!, _dueOnMeta),
      );
    } else if (isInserting) {
      context.missing(_dueOnMeta);
    }
    if (data.containsKey('due_time')) {
      context.handle(
        _dueTimeMeta,
        dueTime.isAcceptableOrUnknown(data['due_time']!, _dueTimeMeta),
      );
    }
    if (data.containsKey('repeat_days')) {
      context.handle(
        _repeatDaysMeta,
        repeatDays.isAcceptableOrUnknown(data['repeat_days']!, _repeatDaysMeta),
      );
    }
    if (data.containsKey('assignee_id')) {
      context.handle(
        _assigneeIdMeta,
        assigneeId.isAcceptableOrUnknown(data['assignee_id']!, _assigneeIdMeta),
      );
    }
    if (data.containsKey('assignee_name')) {
      context.handle(
        _assigneeNameMeta,
        assigneeName.isAcceptableOrUnknown(
          data['assignee_name']!,
          _assigneeNameMeta,
        ),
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
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    }
    if (data.containsKey('done_by_name')) {
      context.handle(
        _doneByNameMeta,
        doneByName.isAcceptableOrUnknown(
          data['done_by_name']!,
          _doneByNameMeta,
        ),
      );
    }
    if (data.containsKey('activity_id')) {
      context.handle(
        _activityIdMeta,
        activityId.isAcceptableOrUnknown(data['activity_id']!, _activityIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TaskRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskRow(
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
      ),
      orchardName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}orchard_name'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      activityTypeCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}activity_type_code'],
      ),
      activityTypeName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}activity_type_name'],
      ),
      dueOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_on'],
      )!,
      dueTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_time'],
      ),
      repeatDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}repeat_days'],
      ),
      assigneeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assignee_id'],
      ),
      assigneeName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}assignee_name'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      ),
      doneByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}done_by_name'],
      ),
      activityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}activity_id'],
      ),
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class TaskRow extends DataClass implements Insertable<TaskRow> {
  final String id;
  final String farmId;

  /// Version do server cấp; null khi bản ghi chưa từng lên server.
  final int? serverVersion;
  final String syncState;
  final DateTime localUpdatedAt;
  final String? orchardId;
  final String? orchardName;
  final String title;
  final String? activityTypeCode;
  final String? activityTypeName;

  /// yyyy-MM-dd và HH:mm theo giờ địa phương.
  final String dueOn;
  final String? dueTime;
  final int? repeatDays;
  final String? assigneeId;
  final String? assigneeName;
  final String? notes;

  /// OPEN | DONE | CANCELLED
  final String status;
  final DateTime? doneAt;
  final String? doneByName;
  final String? activityId;
  const TaskRow({
    required this.id,
    required this.farmId,
    this.serverVersion,
    required this.syncState,
    required this.localUpdatedAt,
    this.orchardId,
    this.orchardName,
    required this.title,
    this.activityTypeCode,
    this.activityTypeName,
    required this.dueOn,
    this.dueTime,
    this.repeatDays,
    this.assigneeId,
    this.assigneeName,
    this.notes,
    required this.status,
    this.doneAt,
    this.doneByName,
    this.activityId,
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
    if (!nullToAbsent || orchardId != null) {
      map['orchard_id'] = Variable<String>(orchardId);
    }
    if (!nullToAbsent || orchardName != null) {
      map['orchard_name'] = Variable<String>(orchardName);
    }
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || activityTypeCode != null) {
      map['activity_type_code'] = Variable<String>(activityTypeCode);
    }
    if (!nullToAbsent || activityTypeName != null) {
      map['activity_type_name'] = Variable<String>(activityTypeName);
    }
    map['due_on'] = Variable<String>(dueOn);
    if (!nullToAbsent || dueTime != null) {
      map['due_time'] = Variable<String>(dueTime);
    }
    if (!nullToAbsent || repeatDays != null) {
      map['repeat_days'] = Variable<int>(repeatDays);
    }
    if (!nullToAbsent || assigneeId != null) {
      map['assignee_id'] = Variable<String>(assigneeId);
    }
    if (!nullToAbsent || assigneeName != null) {
      map['assignee_name'] = Variable<String>(assigneeName);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || doneAt != null) {
      map['done_at'] = Variable<DateTime>(doneAt);
    }
    if (!nullToAbsent || doneByName != null) {
      map['done_by_name'] = Variable<String>(doneByName);
    }
    if (!nullToAbsent || activityId != null) {
      map['activity_id'] = Variable<String>(activityId);
    }
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      farmId: Value(farmId),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      syncState: Value(syncState),
      localUpdatedAt: Value(localUpdatedAt),
      orchardId: orchardId == null && nullToAbsent
          ? const Value.absent()
          : Value(orchardId),
      orchardName: orchardName == null && nullToAbsent
          ? const Value.absent()
          : Value(orchardName),
      title: Value(title),
      activityTypeCode: activityTypeCode == null && nullToAbsent
          ? const Value.absent()
          : Value(activityTypeCode),
      activityTypeName: activityTypeName == null && nullToAbsent
          ? const Value.absent()
          : Value(activityTypeName),
      dueOn: Value(dueOn),
      dueTime: dueTime == null && nullToAbsent
          ? const Value.absent()
          : Value(dueTime),
      repeatDays: repeatDays == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatDays),
      assigneeId: assigneeId == null && nullToAbsent
          ? const Value.absent()
          : Value(assigneeId),
      assigneeName: assigneeName == null && nullToAbsent
          ? const Value.absent()
          : Value(assigneeName),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      status: Value(status),
      doneAt: doneAt == null && nullToAbsent
          ? const Value.absent()
          : Value(doneAt),
      doneByName: doneByName == null && nullToAbsent
          ? const Value.absent()
          : Value(doneByName),
      activityId: activityId == null && nullToAbsent
          ? const Value.absent()
          : Value(activityId),
    );
  }

  factory TaskRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskRow(
      id: serializer.fromJson<String>(json['id']),
      farmId: serializer.fromJson<String>(json['farmId']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      syncState: serializer.fromJson<String>(json['syncState']),
      localUpdatedAt: serializer.fromJson<DateTime>(json['localUpdatedAt']),
      orchardId: serializer.fromJson<String?>(json['orchardId']),
      orchardName: serializer.fromJson<String?>(json['orchardName']),
      title: serializer.fromJson<String>(json['title']),
      activityTypeCode: serializer.fromJson<String?>(json['activityTypeCode']),
      activityTypeName: serializer.fromJson<String?>(json['activityTypeName']),
      dueOn: serializer.fromJson<String>(json['dueOn']),
      dueTime: serializer.fromJson<String?>(json['dueTime']),
      repeatDays: serializer.fromJson<int?>(json['repeatDays']),
      assigneeId: serializer.fromJson<String?>(json['assigneeId']),
      assigneeName: serializer.fromJson<String?>(json['assigneeName']),
      notes: serializer.fromJson<String?>(json['notes']),
      status: serializer.fromJson<String>(json['status']),
      doneAt: serializer.fromJson<DateTime?>(json['doneAt']),
      doneByName: serializer.fromJson<String?>(json['doneByName']),
      activityId: serializer.fromJson<String?>(json['activityId']),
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
      'orchardId': serializer.toJson<String?>(orchardId),
      'orchardName': serializer.toJson<String?>(orchardName),
      'title': serializer.toJson<String>(title),
      'activityTypeCode': serializer.toJson<String?>(activityTypeCode),
      'activityTypeName': serializer.toJson<String?>(activityTypeName),
      'dueOn': serializer.toJson<String>(dueOn),
      'dueTime': serializer.toJson<String?>(dueTime),
      'repeatDays': serializer.toJson<int?>(repeatDays),
      'assigneeId': serializer.toJson<String?>(assigneeId),
      'assigneeName': serializer.toJson<String?>(assigneeName),
      'notes': serializer.toJson<String?>(notes),
      'status': serializer.toJson<String>(status),
      'doneAt': serializer.toJson<DateTime?>(doneAt),
      'doneByName': serializer.toJson<String?>(doneByName),
      'activityId': serializer.toJson<String?>(activityId),
    };
  }

  TaskRow copyWith({
    String? id,
    String? farmId,
    Value<int?> serverVersion = const Value.absent(),
    String? syncState,
    DateTime? localUpdatedAt,
    Value<String?> orchardId = const Value.absent(),
    Value<String?> orchardName = const Value.absent(),
    String? title,
    Value<String?> activityTypeCode = const Value.absent(),
    Value<String?> activityTypeName = const Value.absent(),
    String? dueOn,
    Value<String?> dueTime = const Value.absent(),
    Value<int?> repeatDays = const Value.absent(),
    Value<String?> assigneeId = const Value.absent(),
    Value<String?> assigneeName = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    String? status,
    Value<DateTime?> doneAt = const Value.absent(),
    Value<String?> doneByName = const Value.absent(),
    Value<String?> activityId = const Value.absent(),
  }) => TaskRow(
    id: id ?? this.id,
    farmId: farmId ?? this.farmId,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    syncState: syncState ?? this.syncState,
    localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
    orchardId: orchardId.present ? orchardId.value : this.orchardId,
    orchardName: orchardName.present ? orchardName.value : this.orchardName,
    title: title ?? this.title,
    activityTypeCode: activityTypeCode.present
        ? activityTypeCode.value
        : this.activityTypeCode,
    activityTypeName: activityTypeName.present
        ? activityTypeName.value
        : this.activityTypeName,
    dueOn: dueOn ?? this.dueOn,
    dueTime: dueTime.present ? dueTime.value : this.dueTime,
    repeatDays: repeatDays.present ? repeatDays.value : this.repeatDays,
    assigneeId: assigneeId.present ? assigneeId.value : this.assigneeId,
    assigneeName: assigneeName.present ? assigneeName.value : this.assigneeName,
    notes: notes.present ? notes.value : this.notes,
    status: status ?? this.status,
    doneAt: doneAt.present ? doneAt.value : this.doneAt,
    doneByName: doneByName.present ? doneByName.value : this.doneByName,
    activityId: activityId.present ? activityId.value : this.activityId,
  );
  TaskRow copyWithCompanion(TasksCompanion data) {
    return TaskRow(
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
      orchardName: data.orchardName.present
          ? data.orchardName.value
          : this.orchardName,
      title: data.title.present ? data.title.value : this.title,
      activityTypeCode: data.activityTypeCode.present
          ? data.activityTypeCode.value
          : this.activityTypeCode,
      activityTypeName: data.activityTypeName.present
          ? data.activityTypeName.value
          : this.activityTypeName,
      dueOn: data.dueOn.present ? data.dueOn.value : this.dueOn,
      dueTime: data.dueTime.present ? data.dueTime.value : this.dueTime,
      repeatDays: data.repeatDays.present
          ? data.repeatDays.value
          : this.repeatDays,
      assigneeId: data.assigneeId.present
          ? data.assigneeId.value
          : this.assigneeId,
      assigneeName: data.assigneeName.present
          ? data.assigneeName.value
          : this.assigneeName,
      notes: data.notes.present ? data.notes.value : this.notes,
      status: data.status.present ? data.status.value : this.status,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
      doneByName: data.doneByName.present
          ? data.doneByName.value
          : this.doneByName,
      activityId: data.activityId.present
          ? data.activityId.value
          : this.activityId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskRow(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('orchardId: $orchardId, ')
          ..write('orchardName: $orchardName, ')
          ..write('title: $title, ')
          ..write('activityTypeCode: $activityTypeCode, ')
          ..write('activityTypeName: $activityTypeName, ')
          ..write('dueOn: $dueOn, ')
          ..write('dueTime: $dueTime, ')
          ..write('repeatDays: $repeatDays, ')
          ..write('assigneeId: $assigneeId, ')
          ..write('assigneeName: $assigneeName, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('doneAt: $doneAt, ')
          ..write('doneByName: $doneByName, ')
          ..write('activityId: $activityId')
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
    orchardName,
    title,
    activityTypeCode,
    activityTypeName,
    dueOn,
    dueTime,
    repeatDays,
    assigneeId,
    assigneeName,
    notes,
    status,
    doneAt,
    doneByName,
    activityId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskRow &&
          other.id == this.id &&
          other.farmId == this.farmId &&
          other.serverVersion == this.serverVersion &&
          other.syncState == this.syncState &&
          other.localUpdatedAt == this.localUpdatedAt &&
          other.orchardId == this.orchardId &&
          other.orchardName == this.orchardName &&
          other.title == this.title &&
          other.activityTypeCode == this.activityTypeCode &&
          other.activityTypeName == this.activityTypeName &&
          other.dueOn == this.dueOn &&
          other.dueTime == this.dueTime &&
          other.repeatDays == this.repeatDays &&
          other.assigneeId == this.assigneeId &&
          other.assigneeName == this.assigneeName &&
          other.notes == this.notes &&
          other.status == this.status &&
          other.doneAt == this.doneAt &&
          other.doneByName == this.doneByName &&
          other.activityId == this.activityId);
}

class TasksCompanion extends UpdateCompanion<TaskRow> {
  final Value<String> id;
  final Value<String> farmId;
  final Value<int?> serverVersion;
  final Value<String> syncState;
  final Value<DateTime> localUpdatedAt;
  final Value<String?> orchardId;
  final Value<String?> orchardName;
  final Value<String> title;
  final Value<String?> activityTypeCode;
  final Value<String?> activityTypeName;
  final Value<String> dueOn;
  final Value<String?> dueTime;
  final Value<int?> repeatDays;
  final Value<String?> assigneeId;
  final Value<String?> assigneeName;
  final Value<String?> notes;
  final Value<String> status;
  final Value<DateTime?> doneAt;
  final Value<String?> doneByName;
  final Value<String?> activityId;
  final Value<int> rowid;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.farmId = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.orchardId = const Value.absent(),
    this.orchardName = const Value.absent(),
    this.title = const Value.absent(),
    this.activityTypeCode = const Value.absent(),
    this.activityTypeName = const Value.absent(),
    this.dueOn = const Value.absent(),
    this.dueTime = const Value.absent(),
    this.repeatDays = const Value.absent(),
    this.assigneeId = const Value.absent(),
    this.assigneeName = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.doneByName = const Value.absent(),
    this.activityId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TasksCompanion.insert({
    required String id,
    required String farmId,
    this.serverVersion = const Value.absent(),
    this.syncState = const Value.absent(),
    this.localUpdatedAt = const Value.absent(),
    this.orchardId = const Value.absent(),
    this.orchardName = const Value.absent(),
    required String title,
    this.activityTypeCode = const Value.absent(),
    this.activityTypeName = const Value.absent(),
    required String dueOn,
    this.dueTime = const Value.absent(),
    this.repeatDays = const Value.absent(),
    this.assigneeId = const Value.absent(),
    this.assigneeName = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.doneByName = const Value.absent(),
    this.activityId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       farmId = Value(farmId),
       title = Value(title),
       dueOn = Value(dueOn);
  static Insertable<TaskRow> custom({
    Expression<String>? id,
    Expression<String>? farmId,
    Expression<int>? serverVersion,
    Expression<String>? syncState,
    Expression<DateTime>? localUpdatedAt,
    Expression<String>? orchardId,
    Expression<String>? orchardName,
    Expression<String>? title,
    Expression<String>? activityTypeCode,
    Expression<String>? activityTypeName,
    Expression<String>? dueOn,
    Expression<String>? dueTime,
    Expression<int>? repeatDays,
    Expression<String>? assigneeId,
    Expression<String>? assigneeName,
    Expression<String>? notes,
    Expression<String>? status,
    Expression<DateTime>? doneAt,
    Expression<String>? doneByName,
    Expression<String>? activityId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (farmId != null) 'farm_id': farmId,
      if (serverVersion != null) 'server_version': serverVersion,
      if (syncState != null) 'sync_state': syncState,
      if (localUpdatedAt != null) 'local_updated_at': localUpdatedAt,
      if (orchardId != null) 'orchard_id': orchardId,
      if (orchardName != null) 'orchard_name': orchardName,
      if (title != null) 'title': title,
      if (activityTypeCode != null) 'activity_type_code': activityTypeCode,
      if (activityTypeName != null) 'activity_type_name': activityTypeName,
      if (dueOn != null) 'due_on': dueOn,
      if (dueTime != null) 'due_time': dueTime,
      if (repeatDays != null) 'repeat_days': repeatDays,
      if (assigneeId != null) 'assignee_id': assigneeId,
      if (assigneeName != null) 'assignee_name': assigneeName,
      if (notes != null) 'notes': notes,
      if (status != null) 'status': status,
      if (doneAt != null) 'done_at': doneAt,
      if (doneByName != null) 'done_by_name': doneByName,
      if (activityId != null) 'activity_id': activityId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TasksCompanion copyWith({
    Value<String>? id,
    Value<String>? farmId,
    Value<int?>? serverVersion,
    Value<String>? syncState,
    Value<DateTime>? localUpdatedAt,
    Value<String?>? orchardId,
    Value<String?>? orchardName,
    Value<String>? title,
    Value<String?>? activityTypeCode,
    Value<String?>? activityTypeName,
    Value<String>? dueOn,
    Value<String?>? dueTime,
    Value<int?>? repeatDays,
    Value<String?>? assigneeId,
    Value<String?>? assigneeName,
    Value<String?>? notes,
    Value<String>? status,
    Value<DateTime?>? doneAt,
    Value<String?>? doneByName,
    Value<String?>? activityId,
    Value<int>? rowid,
  }) {
    return TasksCompanion(
      id: id ?? this.id,
      farmId: farmId ?? this.farmId,
      serverVersion: serverVersion ?? this.serverVersion,
      syncState: syncState ?? this.syncState,
      localUpdatedAt: localUpdatedAt ?? this.localUpdatedAt,
      orchardId: orchardId ?? this.orchardId,
      orchardName: orchardName ?? this.orchardName,
      title: title ?? this.title,
      activityTypeCode: activityTypeCode ?? this.activityTypeCode,
      activityTypeName: activityTypeName ?? this.activityTypeName,
      dueOn: dueOn ?? this.dueOn,
      dueTime: dueTime ?? this.dueTime,
      repeatDays: repeatDays ?? this.repeatDays,
      assigneeId: assigneeId ?? this.assigneeId,
      assigneeName: assigneeName ?? this.assigneeName,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      doneAt: doneAt ?? this.doneAt,
      doneByName: doneByName ?? this.doneByName,
      activityId: activityId ?? this.activityId,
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
    if (orchardName.present) {
      map['orchard_name'] = Variable<String>(orchardName.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (activityTypeCode.present) {
      map['activity_type_code'] = Variable<String>(activityTypeCode.value);
    }
    if (activityTypeName.present) {
      map['activity_type_name'] = Variable<String>(activityTypeName.value);
    }
    if (dueOn.present) {
      map['due_on'] = Variable<String>(dueOn.value);
    }
    if (dueTime.present) {
      map['due_time'] = Variable<String>(dueTime.value);
    }
    if (repeatDays.present) {
      map['repeat_days'] = Variable<int>(repeatDays.value);
    }
    if (assigneeId.present) {
      map['assignee_id'] = Variable<String>(assigneeId.value);
    }
    if (assigneeName.present) {
      map['assignee_name'] = Variable<String>(assigneeName.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (doneByName.present) {
      map['done_by_name'] = Variable<String>(doneByName.value);
    }
    if (activityId.present) {
      map['activity_id'] = Variable<String>(activityId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('farmId: $farmId, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('syncState: $syncState, ')
          ..write('localUpdatedAt: $localUpdatedAt, ')
          ..write('orchardId: $orchardId, ')
          ..write('orchardName: $orchardName, ')
          ..write('title: $title, ')
          ..write('activityTypeCode: $activityTypeCode, ')
          ..write('activityTypeName: $activityTypeName, ')
          ..write('dueOn: $dueOn, ')
          ..write('dueTime: $dueTime, ')
          ..write('repeatDays: $repeatDays, ')
          ..write('assigneeId: $assigneeId, ')
          ..write('assigneeName: $assigneeName, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('doneAt: $doneAt, ')
          ..write('doneByName: $doneByName, ')
          ..write('activityId: $activityId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedResponsesTable extends CachedResponses
    with TableInfo<$CachedResponsesTable, CachedResponse> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedResponsesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, body, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_responses';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedResponse> instance, {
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
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  CachedResponse map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedResponse(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $CachedResponsesTable createAlias(String alias) {
    return $CachedResponsesTable(attachedDatabase, alias);
  }
}

class CachedResponse extends DataClass implements Insertable<CachedResponse> {
  final String key;
  final String body;
  final DateTime fetchedAt;
  const CachedResponse({
    required this.key,
    required this.body,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['body'] = Variable<String>(body);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  CachedResponsesCompanion toCompanion(bool nullToAbsent) {
    return CachedResponsesCompanion(
      key: Value(key),
      body: Value(body),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory CachedResponse.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedResponse(
      key: serializer.fromJson<String>(json['key']),
      body: serializer.fromJson<String>(json['body']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'body': serializer.toJson<String>(body),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  CachedResponse copyWith({String? key, String? body, DateTime? fetchedAt}) =>
      CachedResponse(
        key: key ?? this.key,
        body: body ?? this.body,
        fetchedAt: fetchedAt ?? this.fetchedAt,
      );
  CachedResponse copyWithCompanion(CachedResponsesCompanion data) {
    return CachedResponse(
      key: data.key.present ? data.key.value : this.key,
      body: data.body.present ? data.body.value : this.body,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedResponse(')
          ..write('key: $key, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, body, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedResponse &&
          other.key == this.key &&
          other.body == this.body &&
          other.fetchedAt == this.fetchedAt);
}

class CachedResponsesCompanion extends UpdateCompanion<CachedResponse> {
  final Value<String> key;
  final Value<String> body;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const CachedResponsesCompanion({
    this.key = const Value.absent(),
    this.body = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedResponsesCompanion.insert({
    required String key,
    required String body,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       body = Value(body),
       fetchedAt = Value(fetchedAt);
  static Insertable<CachedResponse> custom({
    Expression<String>? key,
    Expression<String>? body,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (body != null) 'body': body,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedResponsesCompanion copyWith({
    Value<String>? key,
    Value<String>? body,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return CachedResponsesCompanion(
      key: key ?? this.key,
      body: body ?? this.body,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedResponsesCompanion(')
          ..write('key: $key, ')
          ..write('body: $body, ')
          ..write('fetchedAt: $fetchedAt, ')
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
  late final $CatalogItemsTable catalogItems = $CatalogItemsTable(this);
  late final $UnitsTable units = $UnitsTable(this);
  late final $ProductsTable products = $ProductsTable(this);
  late final $CropCyclesTable cropCycles = $CropCyclesTable(this);
  late final $ActivitiesTable activities = $ActivitiesTable(this);
  late final $LedgerRecordsTable ledgerRecords = $LedgerRecordsTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $CachedResponsesTable cachedResponses = $CachedResponsesTable(
    this,
  );
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    farms,
    orchards,
    orchardBlocks,
    catalogItems,
    units,
    products,
    cropCycles,
    activities,
    ledgerRecords,
    tasks,
    cachedResponses,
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
  Value<String?> latitude,
  Value<String?> longitude,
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
  Value<String?> latitude,
  Value<String?> longitude,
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

  ColumnFilters<String> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get longitude => $composableBuilder(
    column: $table.longitude,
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

  ColumnOrderings<String> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get longitude => $composableBuilder(
    column: $table.longitude,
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

  GeneratedColumn<String> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<String> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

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
                Value<String?> latitude = const Value.absent(),
                Value<String?> longitude = const Value.absent(),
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
                latitude: latitude,
                longitude: longitude,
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
                Value<String?> latitude = const Value.absent(),
                Value<String?> longitude = const Value.absent(),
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
                latitude: latitude,
                longitude: longitude,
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
typedef $$CatalogItemsTableCreateCompanionBuilder =
    CatalogItemsCompanion Function({
      required String id,
      required String farmId,
      required String kind,
      Value<String?> code,
      required String name,
      Value<int> sortOrder,
      Value<int> rowid,
    });
typedef $$CatalogItemsTableUpdateCompanionBuilder =
    CatalogItemsCompanion Function({
      Value<String> id,
      Value<String> farmId,
      Value<String> kind,
      Value<String?> code,
      Value<String> name,
      Value<int> sortOrder,
      Value<int> rowid,
    });

class $$CatalogItemsTableFilterComposer
    extends Composer<_$AppDatabase, $CatalogItemsTable> {
  $$CatalogItemsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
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

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CatalogItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $CatalogItemsTable> {
  $$CatalogItemsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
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

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CatalogItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CatalogItemsTable> {
  $$CatalogItemsTableAnnotationComposer({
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

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$CatalogItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CatalogItemsTable,
          CatalogItem,
          $$CatalogItemsTableFilterComposer,
          $$CatalogItemsTableOrderingComposer,
          $$CatalogItemsTableAnnotationComposer,
          $$CatalogItemsTableCreateCompanionBuilder,
          $$CatalogItemsTableUpdateCompanionBuilder,
          (
            CatalogItem,
            BaseReferences<_$AppDatabase, $CatalogItemsTable, CatalogItem>,
          ),
          CatalogItem,
          PrefetchHooks Function()
        > {
  $$CatalogItemsTableTableManager(_$AppDatabase db, $CatalogItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CatalogItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CatalogItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CatalogItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CatalogItemsCompanion(
                id: id,
                farmId: farmId,
                kind: kind,
                code: code,
                name: name,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                required String kind,
                Value<String?> code = const Value.absent(),
                required String name,
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CatalogItemsCompanion.insert(
                id: id,
                farmId: farmId,
                kind: kind,
                code: code,
                name: name,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CatalogItemsTable, CatalogItem>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CatalogItemsTable,
                    CatalogItem
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CatalogItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CatalogItemsTable,
      CatalogItem,
      $$CatalogItemsTableFilterComposer,
      $$CatalogItemsTableOrderingComposer,
      $$CatalogItemsTableAnnotationComposer,
      $$CatalogItemsTableCreateCompanionBuilder,
      $$CatalogItemsTableUpdateCompanionBuilder,
      (
        CatalogItem,
        BaseReferences<_$AppDatabase, $CatalogItemsTable, CatalogItem>,
      ),
      CatalogItem,
      PrefetchHooks Function()
    >;
typedef $$UnitsTableCreateCompanionBuilder = UnitsCompanion Function({
  required String id,
  required String code,
  required String name,
  required String dimension,
  Value<String?> toCanonical,
  Value<int> rowid,
});
typedef $$UnitsTableUpdateCompanionBuilder = UnitsCompanion Function({
  Value<String> id,
  Value<String> code,
  Value<String> name,
  Value<String> dimension,
  Value<String?> toCanonical,
  Value<int> rowid,
});

class $$UnitsTableFilterComposer extends Composer<_$AppDatabase, $UnitsTable> {
  $$UnitsTableFilterComposer({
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

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dimension => $composableBuilder(
    column: $table.dimension,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get toCanonical => $composableBuilder(
    column: $table.toCanonical,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UnitsTableOrderingComposer
    extends Composer<_$AppDatabase, $UnitsTable> {
  $$UnitsTableOrderingComposer({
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

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dimension => $composableBuilder(
    column: $table.dimension,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get toCanonical => $composableBuilder(
    column: $table.toCanonical,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UnitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UnitsTable> {
  $$UnitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get dimension =>
      $composableBuilder(column: $table.dimension, builder: (column) => column);

  GeneratedColumn<String> get toCanonical => $composableBuilder(
    column: $table.toCanonical,
    builder: (column) => column,
  );
}

class $$UnitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UnitsTable,
          Unit,
          $$UnitsTableFilterComposer,
          $$UnitsTableOrderingComposer,
          $$UnitsTableAnnotationComposer,
          $$UnitsTableCreateCompanionBuilder,
          $$UnitsTableUpdateCompanionBuilder,
          (Unit, BaseReferences<_$AppDatabase, $UnitsTable, Unit>),
          Unit,
          PrefetchHooks Function()
        > {
  $$UnitsTableTableManager(_$AppDatabase db, $UnitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UnitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UnitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UnitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> dimension = const Value.absent(),
                Value<String?> toCanonical = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UnitsCompanion(
                id: id,
                code: code,
                name: name,
                dimension: dimension,
                toCanonical: toCanonical,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String code,
                required String name,
                required String dimension,
                Value<String?> toCanonical = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UnitsCompanion.insert(
                id: id,
                code: code,
                name: name,
                dimension: dimension,
                toCanonical: toCanonical,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UnitsTable, Unit>(table),
                  BaseReferences<_$AppDatabase, $UnitsTable, Unit>(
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

typedef $$UnitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UnitsTable,
      Unit,
      $$UnitsTableFilterComposer,
      $$UnitsTableOrderingComposer,
      $$UnitsTableAnnotationComposer,
      $$UnitsTableCreateCompanionBuilder,
      $$UnitsTableUpdateCompanionBuilder,
      (Unit, BaseReferences<_$AppDatabase, $UnitsTable, Unit>),
      Unit,
      PrefetchHooks Function()
    >;
typedef $$ProductsTableCreateCompanionBuilder = ProductsCompanion Function({
  required String id,
  required String farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  required String categoryId,
  Value<String?> categoryCode,
  required String name,
  Value<String?> baseUnitId,
  Value<String?> baseUnitCode,
  Value<String> stockQty,
  Value<String> avgCost,
  Value<String> conversionsJson,
  Value<String?> formulation,
  Value<String?> activeIngredient,
  Value<int?> phiDays,
  Value<int> rowid,
});
typedef $$ProductsTableUpdateCompanionBuilder = ProductsCompanion Function({
  Value<String> id,
  Value<String> farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String> categoryId,
  Value<String?> categoryCode,
  Value<String> name,
  Value<String?> baseUnitId,
  Value<String?> baseUnitCode,
  Value<String> stockQty,
  Value<String> avgCost,
  Value<String> conversionsJson,
  Value<String?> formulation,
  Value<String?> activeIngredient,
  Value<int?> phiDays,
  Value<int> rowid,
});

class $$ProductsTableFilterComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableFilterComposer({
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

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryCode => $composableBuilder(
    column: $table.categoryCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseUnitId => $composableBuilder(
    column: $table.baseUnitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseUnitCode => $composableBuilder(
    column: $table.baseUnitCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stockQty => $composableBuilder(
    column: $table.stockQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avgCost => $composableBuilder(
    column: $table.avgCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conversionsJson => $composableBuilder(
    column: $table.conversionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get formulation => $composableBuilder(
    column: $table.formulation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeIngredient => $composableBuilder(
    column: $table.activeIngredient,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get phiDays => $composableBuilder(
    column: $table.phiDays,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProductsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableOrderingComposer({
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

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryCode => $composableBuilder(
    column: $table.categoryCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseUnitId => $composableBuilder(
    column: $table.baseUnitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseUnitCode => $composableBuilder(
    column: $table.baseUnitCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stockQty => $composableBuilder(
    column: $table.stockQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avgCost => $composableBuilder(
    column: $table.avgCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conversionsJson => $composableBuilder(
    column: $table.conversionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get formulation => $composableBuilder(
    column: $table.formulation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeIngredient => $composableBuilder(
    column: $table.activeIngredient,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get phiDays => $composableBuilder(
    column: $table.phiDays,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProductsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableAnnotationComposer({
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

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryCode => $composableBuilder(
    column: $table.categoryCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get baseUnitId => $composableBuilder(
    column: $table.baseUnitId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get baseUnitCode => $composableBuilder(
    column: $table.baseUnitCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stockQty =>
      $composableBuilder(column: $table.stockQty, builder: (column) => column);

  GeneratedColumn<String> get avgCost =>
      $composableBuilder(column: $table.avgCost, builder: (column) => column);

  GeneratedColumn<String> get conversionsJson => $composableBuilder(
    column: $table.conversionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get formulation => $composableBuilder(
    column: $table.formulation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activeIngredient => $composableBuilder(
    column: $table.activeIngredient,
    builder: (column) => column,
  );

  GeneratedColumn<int> get phiDays =>
      $composableBuilder(column: $table.phiDays, builder: (column) => column);
}

class $$ProductsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProductsTable,
          Product,
          $$ProductsTableFilterComposer,
          $$ProductsTableOrderingComposer,
          $$ProductsTableAnnotationComposer,
          $$ProductsTableCreateCompanionBuilder,
          $$ProductsTableUpdateCompanionBuilder,
          (Product, BaseReferences<_$AppDatabase, $ProductsTable, Product>),
          Product,
          PrefetchHooks Function()
        > {
  $$ProductsTableTableManager(_$AppDatabase db, $ProductsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String?> categoryCode = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> baseUnitId = const Value.absent(),
                Value<String?> baseUnitCode = const Value.absent(),
                Value<String> stockQty = const Value.absent(),
                Value<String> avgCost = const Value.absent(),
                Value<String> conversionsJson = const Value.absent(),
                Value<String?> formulation = const Value.absent(),
                Value<String?> activeIngredient = const Value.absent(),
                Value<int?> phiDays = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProductsCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                categoryId: categoryId,
                categoryCode: categoryCode,
                name: name,
                baseUnitId: baseUnitId,
                baseUnitCode: baseUnitCode,
                stockQty: stockQty,
                avgCost: avgCost,
                conversionsJson: conversionsJson,
                formulation: formulation,
                activeIngredient: activeIngredient,
                phiDays: phiDays,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                required String categoryId,
                Value<String?> categoryCode = const Value.absent(),
                required String name,
                Value<String?> baseUnitId = const Value.absent(),
                Value<String?> baseUnitCode = const Value.absent(),
                Value<String> stockQty = const Value.absent(),
                Value<String> avgCost = const Value.absent(),
                Value<String> conversionsJson = const Value.absent(),
                Value<String?> formulation = const Value.absent(),
                Value<String?> activeIngredient = const Value.absent(),
                Value<int?> phiDays = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProductsCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                categoryId: categoryId,
                categoryCode: categoryCode,
                name: name,
                baseUnitId: baseUnitId,
                baseUnitCode: baseUnitCode,
                stockQty: stockQty,
                avgCost: avgCost,
                conversionsJson: conversionsJson,
                formulation: formulation,
                activeIngredient: activeIngredient,
                phiDays: phiDays,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProductsTable, Product>(table),
                  BaseReferences<_$AppDatabase, $ProductsTable, Product>(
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

typedef $$ProductsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProductsTable,
      Product,
      $$ProductsTableFilterComposer,
      $$ProductsTableOrderingComposer,
      $$ProductsTableAnnotationComposer,
      $$ProductsTableCreateCompanionBuilder,
      $$ProductsTableUpdateCompanionBuilder,
      (Product, BaseReferences<_$AppDatabase, $ProductsTable, Product>),
      Product,
      PrefetchHooks Function()
    >;
typedef $$CropCyclesTableCreateCompanionBuilder = CropCyclesCompanion Function({
  required String id,
  required String farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  required String orchardId,
  required String name,
  required String startDate,
  Value<String?> endDate,
  Value<String> status,
  Value<String?> currentStageCode,
  Value<String?> currentStageName,
  Value<String?> currentStageExpectedEnd,
  Value<int> rowid,
});
typedef $$CropCyclesTableUpdateCompanionBuilder = CropCyclesCompanion Function({
  Value<String> id,
  Value<String> farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String> orchardId,
  Value<String> name,
  Value<String> startDate,
  Value<String?> endDate,
  Value<String> status,
  Value<String?> currentStageCode,
  Value<String?> currentStageName,
  Value<String?> currentStageExpectedEnd,
  Value<int> rowid,
});

class $$CropCyclesTableFilterComposer
    extends Composer<_$AppDatabase, $CropCyclesTable> {
  $$CropCyclesTableFilterComposer({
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

  ColumnFilters<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentStageCode => $composableBuilder(
    column: $table.currentStageCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentStageName => $composableBuilder(
    column: $table.currentStageName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentStageExpectedEnd => $composableBuilder(
    column: $table.currentStageExpectedEnd,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CropCyclesTableOrderingComposer
    extends Composer<_$AppDatabase, $CropCyclesTable> {
  $$CropCyclesTableOrderingComposer({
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

  ColumnOrderings<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentStageCode => $composableBuilder(
    column: $table.currentStageCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentStageName => $composableBuilder(
    column: $table.currentStageName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentStageExpectedEnd => $composableBuilder(
    column: $table.currentStageExpectedEnd,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CropCyclesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CropCyclesTable> {
  $$CropCyclesTableAnnotationComposer({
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

  GeneratedColumn<String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<String> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get currentStageCode => $composableBuilder(
    column: $table.currentStageCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currentStageName => $composableBuilder(
    column: $table.currentStageName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currentStageExpectedEnd => $composableBuilder(
    column: $table.currentStageExpectedEnd,
    builder: (column) => column,
  );
}

class $$CropCyclesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CropCyclesTable,
          CropCycle,
          $$CropCyclesTableFilterComposer,
          $$CropCyclesTableOrderingComposer,
          $$CropCyclesTableAnnotationComposer,
          $$CropCyclesTableCreateCompanionBuilder,
          $$CropCyclesTableUpdateCompanionBuilder,
          (
            CropCycle,
            BaseReferences<_$AppDatabase, $CropCyclesTable, CropCycle>,
          ),
          CropCycle,
          PrefetchHooks Function()
        > {
  $$CropCyclesTableTableManager(_$AppDatabase db, $CropCyclesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CropCyclesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CropCyclesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CropCyclesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String> orchardId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> startDate = const Value.absent(),
                Value<String?> endDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> currentStageCode = const Value.absent(),
                Value<String?> currentStageName = const Value.absent(),
                Value<String?> currentStageExpectedEnd = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CropCyclesCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                orchardId: orchardId,
                name: name,
                startDate: startDate,
                endDate: endDate,
                status: status,
                currentStageCode: currentStageCode,
                currentStageName: currentStageName,
                currentStageExpectedEnd: currentStageExpectedEnd,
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
                required String startDate,
                Value<String?> endDate = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> currentStageCode = const Value.absent(),
                Value<String?> currentStageName = const Value.absent(),
                Value<String?> currentStageExpectedEnd = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CropCyclesCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                orchardId: orchardId,
                name: name,
                startDate: startDate,
                endDate: endDate,
                status: status,
                currentStageCode: currentStageCode,
                currentStageName: currentStageName,
                currentStageExpectedEnd: currentStageExpectedEnd,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CropCyclesTable, CropCycle>(table),
                  BaseReferences<_$AppDatabase, $CropCyclesTable, CropCycle>(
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

typedef $$CropCyclesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CropCyclesTable,
      CropCycle,
      $$CropCyclesTableFilterComposer,
      $$CropCyclesTableOrderingComposer,
      $$CropCyclesTableAnnotationComposer,
      $$CropCyclesTableCreateCompanionBuilder,
      $$CropCyclesTableUpdateCompanionBuilder,
      (CropCycle, BaseReferences<_$AppDatabase, $CropCyclesTable, CropCycle>),
      CropCycle,
      PrefetchHooks Function()
    >;
typedef $$ActivitiesTableCreateCompanionBuilder = ActivitiesCompanion Function({
  required String id,
  required String farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  required String typeCode,
  required String typeName,
  required String performedOn,
  required String status,
  required String orchardIds,
  required String orchardNames,
  Value<String> summary,
  Value<String?> totalCost,
  Value<String?> provisionalCost,
  Value<String> payload,
  Value<int> rowid,
});
typedef $$ActivitiesTableUpdateCompanionBuilder = ActivitiesCompanion Function({
  Value<String> id,
  Value<String> farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String> typeCode,
  Value<String> typeName,
  Value<String> performedOn,
  Value<String> status,
  Value<String> orchardIds,
  Value<String> orchardNames,
  Value<String> summary,
  Value<String?> totalCost,
  Value<String?> provisionalCost,
  Value<String> payload,
  Value<int> rowid,
});

class $$ActivitiesTableFilterComposer
    extends Composer<_$AppDatabase, $ActivitiesTable> {
  $$ActivitiesTableFilterComposer({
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

  ColumnFilters<String> get typeCode => $composableBuilder(
    column: $table.typeCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get typeName => $composableBuilder(
    column: $table.typeName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get performedOn => $composableBuilder(
    column: $table.performedOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get orchardIds => $composableBuilder(
    column: $table.orchardIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get orchardNames => $composableBuilder(
    column: $table.orchardNames,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get totalCost => $composableBuilder(
    column: $table.totalCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get provisionalCost => $composableBuilder(
    column: $table.provisionalCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ActivitiesTableOrderingComposer
    extends Composer<_$AppDatabase, $ActivitiesTable> {
  $$ActivitiesTableOrderingComposer({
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

  ColumnOrderings<String> get typeCode => $composableBuilder(
    column: $table.typeCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get typeName => $composableBuilder(
    column: $table.typeName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get performedOn => $composableBuilder(
    column: $table.performedOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get orchardIds => $composableBuilder(
    column: $table.orchardIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get orchardNames => $composableBuilder(
    column: $table.orchardNames,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get totalCost => $composableBuilder(
    column: $table.totalCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get provisionalCost => $composableBuilder(
    column: $table.provisionalCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ActivitiesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ActivitiesTable> {
  $$ActivitiesTableAnnotationComposer({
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

  GeneratedColumn<String> get typeCode =>
      $composableBuilder(column: $table.typeCode, builder: (column) => column);

  GeneratedColumn<String> get typeName =>
      $composableBuilder(column: $table.typeName, builder: (column) => column);

  GeneratedColumn<String> get performedOn => $composableBuilder(
    column: $table.performedOn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get orchardIds => $composableBuilder(
    column: $table.orchardIds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get orchardNames => $composableBuilder(
    column: $table.orchardNames,
    builder: (column) => column,
  );

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get totalCost =>
      $composableBuilder(column: $table.totalCost, builder: (column) => column);

  GeneratedColumn<String> get provisionalCost => $composableBuilder(
    column: $table.provisionalCost,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$ActivitiesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ActivitiesTable,
          Activity,
          $$ActivitiesTableFilterComposer,
          $$ActivitiesTableOrderingComposer,
          $$ActivitiesTableAnnotationComposer,
          $$ActivitiesTableCreateCompanionBuilder,
          $$ActivitiesTableUpdateCompanionBuilder,
          (Activity, BaseReferences<_$AppDatabase, $ActivitiesTable, Activity>),
          Activity,
          PrefetchHooks Function()
        > {
  $$ActivitiesTableTableManager(_$AppDatabase db, $ActivitiesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ActivitiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ActivitiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ActivitiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String> typeCode = const Value.absent(),
                Value<String> typeName = const Value.absent(),
                Value<String> performedOn = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> orchardIds = const Value.absent(),
                Value<String> orchardNames = const Value.absent(),
                Value<String> summary = const Value.absent(),
                Value<String?> totalCost = const Value.absent(),
                Value<String?> provisionalCost = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ActivitiesCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                typeCode: typeCode,
                typeName: typeName,
                performedOn: performedOn,
                status: status,
                orchardIds: orchardIds,
                orchardNames: orchardNames,
                summary: summary,
                totalCost: totalCost,
                provisionalCost: provisionalCost,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                required String typeCode,
                required String typeName,
                required String performedOn,
                required String status,
                required String orchardIds,
                required String orchardNames,
                Value<String> summary = const Value.absent(),
                Value<String?> totalCost = const Value.absent(),
                Value<String?> provisionalCost = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ActivitiesCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                typeCode: typeCode,
                typeName: typeName,
                performedOn: performedOn,
                status: status,
                orchardIds: orchardIds,
                orchardNames: orchardNames,
                summary: summary,
                totalCost: totalCost,
                provisionalCost: provisionalCost,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ActivitiesTable, Activity>(table),
                  BaseReferences<_$AppDatabase, $ActivitiesTable, Activity>(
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

typedef $$ActivitiesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ActivitiesTable,
      Activity,
      $$ActivitiesTableFilterComposer,
      $$ActivitiesTableOrderingComposer,
      $$ActivitiesTableAnnotationComposer,
      $$ActivitiesTableCreateCompanionBuilder,
      $$ActivitiesTableUpdateCompanionBuilder,
      (Activity, BaseReferences<_$AppDatabase, $ActivitiesTable, Activity>),
      Activity,
      PrefetchHooks Function()
    >;
typedef $$LedgerRecordsTableCreateCompanionBuilder =
    LedgerRecordsCompanion Function({
      required String id,
      required String farmId,
      Value<int?> serverVersion,
      Value<String> syncState,
      Value<DateTime> localUpdatedAt,
      required String kind,
      Value<String?> orchardId,
      required String occurredOn,
      required String status,
      required String title,
      Value<String> subtitle,
      Value<String?> direction,
      Value<String?> amount,
      Value<String?> quantity,
      Value<String?> saleId,
      Value<String> data,
      Value<int> rowid,
    });
typedef $$LedgerRecordsTableUpdateCompanionBuilder =
    LedgerRecordsCompanion Function({
      Value<String> id,
      Value<String> farmId,
      Value<int?> serverVersion,
      Value<String> syncState,
      Value<DateTime> localUpdatedAt,
      Value<String> kind,
      Value<String?> orchardId,
      Value<String> occurredOn,
      Value<String> status,
      Value<String> title,
      Value<String> subtitle,
      Value<String?> direction,
      Value<String?> amount,
      Value<String?> quantity,
      Value<String?> saleId,
      Value<String> data,
      Value<int> rowid,
    });

class $$LedgerRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $LedgerRecordsTable> {
  $$LedgerRecordsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get orchardId => $composableBuilder(
    column: $table.orchardId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get saleId => $composableBuilder(
    column: $table.saleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LedgerRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $LedgerRecordsTable> {
  $$LedgerRecordsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get orchardId => $composableBuilder(
    column: $table.orchardId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get saleId => $composableBuilder(
    column: $table.saleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LedgerRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LedgerRecordsTable> {
  $$LedgerRecordsTableAnnotationComposer({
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

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get orchardId =>
      $composableBuilder(column: $table.orchardId, builder: (column) => column);

  GeneratedColumn<String> get occurredOn => $composableBuilder(
    column: $table.occurredOn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get subtitle =>
      $composableBuilder(column: $table.subtitle, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<String> get saleId =>
      $composableBuilder(column: $table.saleId, builder: (column) => column);

  GeneratedColumn<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$LedgerRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LedgerRecordsTable,
          LedgerRecord,
          $$LedgerRecordsTableFilterComposer,
          $$LedgerRecordsTableOrderingComposer,
          $$LedgerRecordsTableAnnotationComposer,
          $$LedgerRecordsTableCreateCompanionBuilder,
          $$LedgerRecordsTableUpdateCompanionBuilder,
          (
            LedgerRecord,
            BaseReferences<_$AppDatabase, $LedgerRecordsTable, LedgerRecord>,
          ),
          LedgerRecord,
          PrefetchHooks Function()
        > {
  $$LedgerRecordsTableTableManager(_$AppDatabase db, $LedgerRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LedgerRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LedgerRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LedgerRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> orchardId = const Value.absent(),
                Value<String> occurredOn = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> subtitle = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<String?> amount = const Value.absent(),
                Value<String?> quantity = const Value.absent(),
                Value<String?> saleId = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerRecordsCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                kind: kind,
                orchardId: orchardId,
                occurredOn: occurredOn,
                status: status,
                title: title,
                subtitle: subtitle,
                direction: direction,
                amount: amount,
                quantity: quantity,
                saleId: saleId,
                data: data,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                required String kind,
                Value<String?> orchardId = const Value.absent(),
                required String occurredOn,
                required String status,
                required String title,
                Value<String> subtitle = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<String?> amount = const Value.absent(),
                Value<String?> quantity = const Value.absent(),
                Value<String?> saleId = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerRecordsCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                kind: kind,
                orchardId: orchardId,
                occurredOn: occurredOn,
                status: status,
                title: title,
                subtitle: subtitle,
                direction: direction,
                amount: amount,
                quantity: quantity,
                saleId: saleId,
                data: data,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LedgerRecordsTable, LedgerRecord>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LedgerRecordsTable,
                    LedgerRecord
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LedgerRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LedgerRecordsTable,
      LedgerRecord,
      $$LedgerRecordsTableFilterComposer,
      $$LedgerRecordsTableOrderingComposer,
      $$LedgerRecordsTableAnnotationComposer,
      $$LedgerRecordsTableCreateCompanionBuilder,
      $$LedgerRecordsTableUpdateCompanionBuilder,
      (
        LedgerRecord,
        BaseReferences<_$AppDatabase, $LedgerRecordsTable, LedgerRecord>,
      ),
      LedgerRecord,
      PrefetchHooks Function()
    >;
typedef $$TasksTableCreateCompanionBuilder = TasksCompanion Function({
  required String id,
  required String farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String?> orchardId,
  Value<String?> orchardName,
  required String title,
  Value<String?> activityTypeCode,
  Value<String?> activityTypeName,
  required String dueOn,
  Value<String?> dueTime,
  Value<int?> repeatDays,
  Value<String?> assigneeId,
  Value<String?> assigneeName,
  Value<String?> notes,
  Value<String> status,
  Value<DateTime?> doneAt,
  Value<String?> doneByName,
  Value<String?> activityId,
  Value<int> rowid,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<String> id,
  Value<String> farmId,
  Value<int?> serverVersion,
  Value<String> syncState,
  Value<DateTime> localUpdatedAt,
  Value<String?> orchardId,
  Value<String?> orchardName,
  Value<String> title,
  Value<String?> activityTypeCode,
  Value<String?> activityTypeName,
  Value<String> dueOn,
  Value<String?> dueTime,
  Value<int?> repeatDays,
  Value<String?> assigneeId,
  Value<String?> assigneeName,
  Value<String?> notes,
  Value<String> status,
  Value<DateTime?> doneAt,
  Value<String?> doneByName,
  Value<String?> activityId,
  Value<int> rowid,
});

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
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

  ColumnFilters<String> get orchardName => $composableBuilder(
    column: $table.orchardName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activityTypeCode => $composableBuilder(
    column: $table.activityTypeCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activityTypeName => $composableBuilder(
    column: $table.activityTypeName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueOn => $composableBuilder(
    column: $table.dueOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueTime => $composableBuilder(
    column: $table.dueTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repeatDays => $composableBuilder(
    column: $table.repeatDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assigneeId => $composableBuilder(
    column: $table.assigneeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assigneeName => $composableBuilder(
    column: $table.assigneeName,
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

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get doneByName => $composableBuilder(
    column: $table.doneByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activityId => $composableBuilder(
    column: $table.activityId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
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

  ColumnOrderings<String> get orchardName => $composableBuilder(
    column: $table.orchardName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activityTypeCode => $composableBuilder(
    column: $table.activityTypeCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activityTypeName => $composableBuilder(
    column: $table.activityTypeName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueOn => $composableBuilder(
    column: $table.dueOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueTime => $composableBuilder(
    column: $table.dueTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repeatDays => $composableBuilder(
    column: $table.repeatDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assigneeId => $composableBuilder(
    column: $table.assigneeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assigneeName => $composableBuilder(
    column: $table.assigneeName,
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

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get doneByName => $composableBuilder(
    column: $table.doneByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activityId => $composableBuilder(
    column: $table.activityId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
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

  GeneratedColumn<String> get orchardName => $composableBuilder(
    column: $table.orchardName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get activityTypeCode => $composableBuilder(
    column: $table.activityTypeCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activityTypeName => $composableBuilder(
    column: $table.activityTypeName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dueOn =>
      $composableBuilder(column: $table.dueOn, builder: (column) => column);

  GeneratedColumn<String> get dueTime =>
      $composableBuilder(column: $table.dueTime, builder: (column) => column);

  GeneratedColumn<int> get repeatDays => $composableBuilder(
    column: $table.repeatDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assigneeId => $composableBuilder(
    column: $table.assigneeId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get assigneeName => $composableBuilder(
    column: $table.assigneeName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);

  GeneratedColumn<String> get doneByName => $composableBuilder(
    column: $table.doneByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activityId => $composableBuilder(
    column: $table.activityId,
    builder: (column) => column,
  );
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasksTable,
          TaskRow,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (TaskRow, BaseReferences<_$AppDatabase, $TasksTable, TaskRow>),
          TaskRow,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> farmId = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String?> orchardId = const Value.absent(),
                Value<String?> orchardName = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> activityTypeCode = const Value.absent(),
                Value<String?> activityTypeName = const Value.absent(),
                Value<String> dueOn = const Value.absent(),
                Value<String?> dueTime = const Value.absent(),
                Value<int?> repeatDays = const Value.absent(),
                Value<String?> assigneeId = const Value.absent(),
                Value<String?> assigneeName = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<String?> doneByName = const Value.absent(),
                Value<String?> activityId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                orchardId: orchardId,
                orchardName: orchardName,
                title: title,
                activityTypeCode: activityTypeCode,
                activityTypeName: activityTypeName,
                dueOn: dueOn,
                dueTime: dueTime,
                repeatDays: repeatDays,
                assigneeId: assigneeId,
                assigneeName: assigneeName,
                notes: notes,
                status: status,
                doneAt: doneAt,
                doneByName: doneByName,
                activityId: activityId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String farmId,
                Value<int?> serverVersion = const Value.absent(),
                Value<String> syncState = const Value.absent(),
                Value<DateTime> localUpdatedAt = const Value.absent(),
                Value<String?> orchardId = const Value.absent(),
                Value<String?> orchardName = const Value.absent(),
                required String title,
                Value<String?> activityTypeCode = const Value.absent(),
                Value<String?> activityTypeName = const Value.absent(),
                required String dueOn,
                Value<String?> dueTime = const Value.absent(),
                Value<int?> repeatDays = const Value.absent(),
                Value<String?> assigneeId = const Value.absent(),
                Value<String?> assigneeName = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<String?> doneByName = const Value.absent(),
                Value<String?> activityId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion.insert(
                id: id,
                farmId: farmId,
                serverVersion: serverVersion,
                syncState: syncState,
                localUpdatedAt: localUpdatedAt,
                orchardId: orchardId,
                orchardName: orchardName,
                title: title,
                activityTypeCode: activityTypeCode,
                activityTypeName: activityTypeName,
                dueOn: dueOn,
                dueTime: dueTime,
                repeatDays: repeatDays,
                assigneeId: assigneeId,
                assigneeName: assigneeName,
                notes: notes,
                status: status,
                doneAt: doneAt,
                doneByName: doneByName,
                activityId: activityId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasksTable, TaskRow>(table),
                  BaseReferences<_$AppDatabase, $TasksTable, TaskRow>(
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

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasksTable,
      TaskRow,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (TaskRow, BaseReferences<_$AppDatabase, $TasksTable, TaskRow>),
      TaskRow,
      PrefetchHooks Function()
    >;
typedef $$CachedResponsesTableCreateCompanionBuilder =
    CachedResponsesCompanion Function({
      required String key,
      required String body,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$CachedResponsesTableUpdateCompanionBuilder =
    CachedResponsesCompanion Function({
      Value<String> key,
      Value<String> body,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

class $$CachedResponsesTableFilterComposer
    extends Composer<_$AppDatabase, $CachedResponsesTable> {
  $$CachedResponsesTableFilterComposer({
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

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedResponsesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedResponsesTable> {
  $$CachedResponsesTableOrderingComposer({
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

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedResponsesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedResponsesTable> {
  $$CachedResponsesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$CachedResponsesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedResponsesTable,
          CachedResponse,
          $$CachedResponsesTableFilterComposer,
          $$CachedResponsesTableOrderingComposer,
          $$CachedResponsesTableAnnotationComposer,
          $$CachedResponsesTableCreateCompanionBuilder,
          $$CachedResponsesTableUpdateCompanionBuilder,
          (
            CachedResponse,
            BaseReferences<
              _$AppDatabase,
              $CachedResponsesTable,
              CachedResponse
            >,
          ),
          CachedResponse,
          PrefetchHooks Function()
        > {
  $$CachedResponsesTableTableManager(
    _$AppDatabase db,
    $CachedResponsesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedResponsesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedResponsesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedResponsesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedResponsesCompanion(
                key: key,
                body: body,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String body,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedResponsesCompanion.insert(
                key: key,
                body: body,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedResponsesTable, CachedResponse>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedResponsesTable,
                    CachedResponse
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedResponsesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedResponsesTable,
      CachedResponse,
      $$CachedResponsesTableFilterComposer,
      $$CachedResponsesTableOrderingComposer,
      $$CachedResponsesTableAnnotationComposer,
      $$CachedResponsesTableCreateCompanionBuilder,
      $$CachedResponsesTableUpdateCompanionBuilder,
      (
        CachedResponse,
        BaseReferences<_$AppDatabase, $CachedResponsesTable, CachedResponse>,
      ),
      CachedResponse,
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
  $$CatalogItemsTableTableManager get catalogItems =>
      $$CatalogItemsTableTableManager(_db, _db.catalogItems);
  $$UnitsTableTableManager get units =>
      $$UnitsTableTableManager(_db, _db.units);
  $$ProductsTableTableManager get products =>
      $$ProductsTableTableManager(_db, _db.products);
  $$CropCyclesTableTableManager get cropCycles =>
      $$CropCyclesTableTableManager(_db, _db.cropCycles);
  $$ActivitiesTableTableManager get activities =>
      $$ActivitiesTableTableManager(_db, _db.activities);
  $$LedgerRecordsTableTableManager get ledgerRecords =>
      $$LedgerRecordsTableTableManager(_db, _db.ledgerRecords);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$CachedResponsesTableTableManager get cachedResponses =>
      $$CachedResponsesTableTableManager(_db, _db.cachedResponses);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
}
