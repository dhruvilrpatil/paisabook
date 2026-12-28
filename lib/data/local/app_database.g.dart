// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $BooksTable extends Books with TableInfo<$BooksTable, BookRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ledgerIdMeta = const VerificationMeta(
    'ledgerId',
  );
  @override
  late final GeneratedColumn<String> ledgerId = GeneratedColumn<String>(
    'ledger_id',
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
    check: () => kind.isIn(['personal', 'group']),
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
  static const VerificationMeta _ownerUidMeta = const VerificationMeta(
    'ownerUid',
  );
  @override
  late final GeneratedColumn<String> ownerUid = GeneratedColumn<String>(
    'owner_uid',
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
    check: () => role.isIn(['admin', 'editor', 'viewer']),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _downloadCompleteMeta = const VerificationMeta(
    'downloadComplete',
  );
  @override
  late final GeneratedColumn<bool> downloadComplete = GeneratedColumn<bool>(
    'download_complete',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("download_complete" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _needsRepairMeta = const VerificationMeta(
    'needsRepair',
  );
  @override
  late final GeneratedColumn<bool> needsRepair = GeneratedColumn<bool>(
    'needs_repair',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("needs_repair" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastServerSyncMicrosMeta =
      const VerificationMeta('lastServerSyncMicros');
  @override
  late final GeneratedColumn<int> lastServerSyncMicros = GeneratedColumn<int>(
    'last_server_sync_micros',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sceneMeta = const VerificationMeta('scene');
  @override
  late final GeneratedColumn<String> scene = GeneratedColumn<String>(
    'scene',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _photoMeta = const VerificationMeta('photo');
  @override
  late final GeneratedColumn<Uint8List> photo = GeneratedColumn<Uint8List>(
    'photo',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _withPlaceMeta = const VerificationMeta(
    'withPlace',
  );
  @override
  late final GeneratedColumn<bool> withPlace = GeneratedColumn<bool>(
    'with_place',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("with_place" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _categoryOrderMeta = const VerificationMeta(
    'categoryOrder',
  );
  @override
  late final GeneratedColumn<String> categoryOrder = GeneratedColumn<String>(
    'category_order',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _settingsBaseMeta = const VerificationMeta(
    'settingsBase',
  );
  @override
  late final GeneratedColumn<String> settingsBase = GeneratedColumn<String>(
    'settings_base',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ledgerId,
    kind,
    name,
    ownerUid,
    role,
    active,
    archived,
    downloadComplete,
    needsRepair,
    lastServerSyncMicros,
    scene,
    photo,
    withPlace,
    categoryOrder,
    settingsBase,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'books';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ledger_id')) {
      context.handle(
        _ledgerIdMeta,
        ledgerId.isAcceptableOrUnknown(data['ledger_id']!, _ledgerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ledgerIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('owner_uid')) {
      context.handle(
        _ownerUidMeta,
        ownerUid.isAcceptableOrUnknown(data['owner_uid']!, _ownerUidMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerUidMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    } else if (isInserting) {
      context.missing(_activeMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('download_complete')) {
      context.handle(
        _downloadCompleteMeta,
        downloadComplete.isAcceptableOrUnknown(
          data['download_complete']!,
          _downloadCompleteMeta,
        ),
      );
    }
    if (data.containsKey('needs_repair')) {
      context.handle(
        _needsRepairMeta,
        needsRepair.isAcceptableOrUnknown(
          data['needs_repair']!,
          _needsRepairMeta,
        ),
      );
    }
    if (data.containsKey('last_server_sync_micros')) {
      context.handle(
        _lastServerSyncMicrosMeta,
        lastServerSyncMicros.isAcceptableOrUnknown(
          data['last_server_sync_micros']!,
          _lastServerSyncMicrosMeta,
        ),
      );
    }
    if (data.containsKey('scene')) {
      context.handle(
        _sceneMeta,
        scene.isAcceptableOrUnknown(data['scene']!, _sceneMeta),
      );
    }
    if (data.containsKey('photo')) {
      context.handle(
        _photoMeta,
        photo.isAcceptableOrUnknown(data['photo']!, _photoMeta),
      );
    }
    if (data.containsKey('with_place')) {
      context.handle(
        _withPlaceMeta,
        withPlace.isAcceptableOrUnknown(data['with_place']!, _withPlaceMeta),
      );
    }
    if (data.containsKey('category_order')) {
      context.handle(
        _categoryOrderMeta,
        categoryOrder.isAcceptableOrUnknown(
          data['category_order']!,
          _categoryOrderMeta,
        ),
      );
    }
    if (data.containsKey('settings_base')) {
      context.handle(
        _settingsBaseMeta,
        settingsBase.isAcceptableOrUnknown(
          data['settings_base']!,
          _settingsBaseMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ledgerId};
  @override
  BookRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookRow(
      ledgerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      ownerUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_uid'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      downloadComplete: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}download_complete'],
      )!,
      needsRepair: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}needs_repair'],
      )!,
      lastServerSyncMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_server_sync_micros'],
      ),
      scene: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scene'],
      ),
      photo: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}photo'],
      ),
      withPlace: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}with_place'],
      )!,
      categoryOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_order'],
      ),
      settingsBase: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settings_base'],
      ),
    );
  }

  @override
  $BooksTable createAlias(String alias) {
    return $BooksTable(attachedDatabase, alias);
  }
}

class BookRow extends DataClass implements Insertable<BookRow> {
  final String ledgerId;
  final String kind;
  final String name;
  final String ownerUid;
  final String role;
  final bool active;
  final bool archived;
  final bool downloadComplete;

  /// The server's history did not fit together, so totals are withheld.
  /// Added in version 2.
  final bool needsRepair;
  final int? lastServerSyncMicros;

  /// What stands for the book: the name of a picture that comes with the app, or a
  /// photo. At most one of them. Added in version 3.
  final String? scene;
  final Uint8List? photo;

  /// Whether new entries get the place where they are made. Chosen on this device and
  /// never sent. Added in version 3.
  final bool withPlace;

  /// The keys of its categories as this person arranged them, as a JSON list. Nobody else sees
  /// it. Added in version 4.
  final String? categoryOrder;

  /// A JSON list: what the account of this person had on the server for the categories when this
  /// device last compared, followed by what it sent since. Tells what was changed here. Added in
  /// version 5.
  final String? settingsBase;
  const BookRow({
    required this.ledgerId,
    required this.kind,
    required this.name,
    required this.ownerUid,
    required this.role,
    required this.active,
    required this.archived,
    required this.downloadComplete,
    required this.needsRepair,
    this.lastServerSyncMicros,
    this.scene,
    this.photo,
    required this.withPlace,
    this.categoryOrder,
    this.settingsBase,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ledger_id'] = Variable<String>(ledgerId);
    map['kind'] = Variable<String>(kind);
    map['name'] = Variable<String>(name);
    map['owner_uid'] = Variable<String>(ownerUid);
    map['role'] = Variable<String>(role);
    map['active'] = Variable<bool>(active);
    map['archived'] = Variable<bool>(archived);
    map['download_complete'] = Variable<bool>(downloadComplete);
    map['needs_repair'] = Variable<bool>(needsRepair);
    if (!nullToAbsent || lastServerSyncMicros != null) {
      map['last_server_sync_micros'] = Variable<int>(lastServerSyncMicros);
    }
    if (!nullToAbsent || scene != null) {
      map['scene'] = Variable<String>(scene);
    }
    if (!nullToAbsent || photo != null) {
      map['photo'] = Variable<Uint8List>(photo);
    }
    map['with_place'] = Variable<bool>(withPlace);
    if (!nullToAbsent || categoryOrder != null) {
      map['category_order'] = Variable<String>(categoryOrder);
    }
    if (!nullToAbsent || settingsBase != null) {
      map['settings_base'] = Variable<String>(settingsBase);
    }
    return map;
  }

  BooksCompanion toCompanion(bool nullToAbsent) {
    return BooksCompanion(
      ledgerId: Value(ledgerId),
      kind: Value(kind),
      name: Value(name),
      ownerUid: Value(ownerUid),
      role: Value(role),
      active: Value(active),
      archived: Value(archived),
      downloadComplete: Value(downloadComplete),
      needsRepair: Value(needsRepair),
      lastServerSyncMicros: lastServerSyncMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(lastServerSyncMicros),
      scene: scene == null && nullToAbsent
          ? const Value.absent()
          : Value(scene),
      photo: photo == null && nullToAbsent
          ? const Value.absent()
          : Value(photo),
      withPlace: Value(withPlace),
      categoryOrder: categoryOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryOrder),
      settingsBase: settingsBase == null && nullToAbsent
          ? const Value.absent()
          : Value(settingsBase),
    );
  }

  factory BookRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookRow(
      ledgerId: serializer.fromJson<String>(json['ledgerId']),
      kind: serializer.fromJson<String>(json['kind']),
      name: serializer.fromJson<String>(json['name']),
      ownerUid: serializer.fromJson<String>(json['ownerUid']),
      role: serializer.fromJson<String>(json['role']),
      active: serializer.fromJson<bool>(json['active']),
      archived: serializer.fromJson<bool>(json['archived']),
      downloadComplete: serializer.fromJson<bool>(json['downloadComplete']),
      needsRepair: serializer.fromJson<bool>(json['needsRepair']),
      lastServerSyncMicros: serializer.fromJson<int?>(
        json['lastServerSyncMicros'],
      ),
      scene: serializer.fromJson<String?>(json['scene']),
      photo: serializer.fromJson<Uint8List?>(json['photo']),
      withPlace: serializer.fromJson<bool>(json['withPlace']),
      categoryOrder: serializer.fromJson<String?>(json['categoryOrder']),
      settingsBase: serializer.fromJson<String?>(json['settingsBase']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ledgerId': serializer.toJson<String>(ledgerId),
      'kind': serializer.toJson<String>(kind),
      'name': serializer.toJson<String>(name),
      'ownerUid': serializer.toJson<String>(ownerUid),
      'role': serializer.toJson<String>(role),
      'active': serializer.toJson<bool>(active),
      'archived': serializer.toJson<bool>(archived),
      'downloadComplete': serializer.toJson<bool>(downloadComplete),
      'needsRepair': serializer.toJson<bool>(needsRepair),
      'lastServerSyncMicros': serializer.toJson<int?>(lastServerSyncMicros),
      'scene': serializer.toJson<String?>(scene),
      'photo': serializer.toJson<Uint8List?>(photo),
      'withPlace': serializer.toJson<bool>(withPlace),
      'categoryOrder': serializer.toJson<String?>(categoryOrder),
      'settingsBase': serializer.toJson<String?>(settingsBase),
    };
  }

  BookRow copyWith({
    String? ledgerId,
    String? kind,
    String? name,
    String? ownerUid,
    String? role,
    bool? active,
    bool? archived,
    bool? downloadComplete,
    bool? needsRepair,
    Value<int?> lastServerSyncMicros = const Value.absent(),
    Value<String?> scene = const Value.absent(),
    Value<Uint8List?> photo = const Value.absent(),
    bool? withPlace,
    Value<String?> categoryOrder = const Value.absent(),
    Value<String?> settingsBase = const Value.absent(),
  }) => BookRow(
    ledgerId: ledgerId ?? this.ledgerId,
    kind: kind ?? this.kind,
    name: name ?? this.name,
    ownerUid: ownerUid ?? this.ownerUid,
    role: role ?? this.role,
    active: active ?? this.active,
    archived: archived ?? this.archived,
    downloadComplete: downloadComplete ?? this.downloadComplete,
    needsRepair: needsRepair ?? this.needsRepair,
    lastServerSyncMicros: lastServerSyncMicros.present
        ? lastServerSyncMicros.value
        : this.lastServerSyncMicros,
    scene: scene.present ? scene.value : this.scene,
    photo: photo.present ? photo.value : this.photo,
    withPlace: withPlace ?? this.withPlace,
    categoryOrder: categoryOrder.present
        ? categoryOrder.value
        : this.categoryOrder,
    settingsBase: settingsBase.present ? settingsBase.value : this.settingsBase,
  );
  BookRow copyWithCompanion(BooksCompanion data) {
    return BookRow(
      ledgerId: data.ledgerId.present ? data.ledgerId.value : this.ledgerId,
      kind: data.kind.present ? data.kind.value : this.kind,
      name: data.name.present ? data.name.value : this.name,
      ownerUid: data.ownerUid.present ? data.ownerUid.value : this.ownerUid,
      role: data.role.present ? data.role.value : this.role,
      active: data.active.present ? data.active.value : this.active,
      archived: data.archived.present ? data.archived.value : this.archived,
      downloadComplete: data.downloadComplete.present
          ? data.downloadComplete.value
          : this.downloadComplete,
      needsRepair: data.needsRepair.present
          ? data.needsRepair.value
          : this.needsRepair,
      lastServerSyncMicros: data.lastServerSyncMicros.present
          ? data.lastServerSyncMicros.value
          : this.lastServerSyncMicros,
      scene: data.scene.present ? data.scene.value : this.scene,
      photo: data.photo.present ? data.photo.value : this.photo,
      withPlace: data.withPlace.present ? data.withPlace.value : this.withPlace,
      categoryOrder: data.categoryOrder.present
          ? data.categoryOrder.value
          : this.categoryOrder,
      settingsBase: data.settingsBase.present
          ? data.settingsBase.value
          : this.settingsBase,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookRow(')
          ..write('ledgerId: $ledgerId, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('role: $role, ')
          ..write('active: $active, ')
          ..write('archived: $archived, ')
          ..write('downloadComplete: $downloadComplete, ')
          ..write('needsRepair: $needsRepair, ')
          ..write('lastServerSyncMicros: $lastServerSyncMicros, ')
          ..write('scene: $scene, ')
          ..write('photo: $photo, ')
          ..write('withPlace: $withPlace, ')
          ..write('categoryOrder: $categoryOrder, ')
          ..write('settingsBase: $settingsBase')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ledgerId,
    kind,
    name,
    ownerUid,
    role,
    active,
    archived,
    downloadComplete,
    needsRepair,
    lastServerSyncMicros,
    scene,
    $driftBlobEquality.hash(photo),
    withPlace,
    categoryOrder,
    settingsBase,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookRow &&
          other.ledgerId == this.ledgerId &&
          other.kind == this.kind &&
          other.name == this.name &&
          other.ownerUid == this.ownerUid &&
          other.role == this.role &&
          other.active == this.active &&
          other.archived == this.archived &&
          other.downloadComplete == this.downloadComplete &&
          other.needsRepair == this.needsRepair &&
          other.lastServerSyncMicros == this.lastServerSyncMicros &&
          other.scene == this.scene &&
          $driftBlobEquality.equals(other.photo, this.photo) &&
          other.withPlace == this.withPlace &&
          other.categoryOrder == this.categoryOrder &&
          other.settingsBase == this.settingsBase);
}

class BooksCompanion extends UpdateCompanion<BookRow> {
  final Value<String> ledgerId;
  final Value<String> kind;
  final Value<String> name;
  final Value<String> ownerUid;
  final Value<String> role;
  final Value<bool> active;
  final Value<bool> archived;
  final Value<bool> downloadComplete;
  final Value<bool> needsRepair;
  final Value<int?> lastServerSyncMicros;
  final Value<String?> scene;
  final Value<Uint8List?> photo;
  final Value<bool> withPlace;
  final Value<String?> categoryOrder;
  final Value<String?> settingsBase;
  final Value<int> rowid;
  const BooksCompanion({
    this.ledgerId = const Value.absent(),
    this.kind = const Value.absent(),
    this.name = const Value.absent(),
    this.ownerUid = const Value.absent(),
    this.role = const Value.absent(),
    this.active = const Value.absent(),
    this.archived = const Value.absent(),
    this.downloadComplete = const Value.absent(),
    this.needsRepair = const Value.absent(),
    this.lastServerSyncMicros = const Value.absent(),
    this.scene = const Value.absent(),
    this.photo = const Value.absent(),
    this.withPlace = const Value.absent(),
    this.categoryOrder = const Value.absent(),
    this.settingsBase = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BooksCompanion.insert({
    required String ledgerId,
    required String kind,
    required String name,
    required String ownerUid,
    required String role,
    required bool active,
    this.archived = const Value.absent(),
    this.downloadComplete = const Value.absent(),
    this.needsRepair = const Value.absent(),
    this.lastServerSyncMicros = const Value.absent(),
    this.scene = const Value.absent(),
    this.photo = const Value.absent(),
    this.withPlace = const Value.absent(),
    this.categoryOrder = const Value.absent(),
    this.settingsBase = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ledgerId = Value(ledgerId),
       kind = Value(kind),
       name = Value(name),
       ownerUid = Value(ownerUid),
       role = Value(role),
       active = Value(active);
  static Insertable<BookRow> custom({
    Expression<String>? ledgerId,
    Expression<String>? kind,
    Expression<String>? name,
    Expression<String>? ownerUid,
    Expression<String>? role,
    Expression<bool>? active,
    Expression<bool>? archived,
    Expression<bool>? downloadComplete,
    Expression<bool>? needsRepair,
    Expression<int>? lastServerSyncMicros,
    Expression<String>? scene,
    Expression<Uint8List>? photo,
    Expression<bool>? withPlace,
    Expression<String>? categoryOrder,
    Expression<String>? settingsBase,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ledgerId != null) 'ledger_id': ledgerId,
      if (kind != null) 'kind': kind,
      if (name != null) 'name': name,
      if (ownerUid != null) 'owner_uid': ownerUid,
      if (role != null) 'role': role,
      if (active != null) 'active': active,
      if (archived != null) 'archived': archived,
      if (downloadComplete != null) 'download_complete': downloadComplete,
      if (needsRepair != null) 'needs_repair': needsRepair,
      if (lastServerSyncMicros != null)
        'last_server_sync_micros': lastServerSyncMicros,
      if (scene != null) 'scene': scene,
      if (photo != null) 'photo': photo,
      if (withPlace != null) 'with_place': withPlace,
      if (categoryOrder != null) 'category_order': categoryOrder,
      if (settingsBase != null) 'settings_base': settingsBase,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BooksCompanion copyWith({
    Value<String>? ledgerId,
    Value<String>? kind,
    Value<String>? name,
    Value<String>? ownerUid,
    Value<String>? role,
    Value<bool>? active,
    Value<bool>? archived,
    Value<bool>? downloadComplete,
    Value<bool>? needsRepair,
    Value<int?>? lastServerSyncMicros,
    Value<String?>? scene,
    Value<Uint8List?>? photo,
    Value<bool>? withPlace,
    Value<String?>? categoryOrder,
    Value<String?>? settingsBase,
    Value<int>? rowid,
  }) {
    return BooksCompanion(
      ledgerId: ledgerId ?? this.ledgerId,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      ownerUid: ownerUid ?? this.ownerUid,
      role: role ?? this.role,
      active: active ?? this.active,
      archived: archived ?? this.archived,
      downloadComplete: downloadComplete ?? this.downloadComplete,
      needsRepair: needsRepair ?? this.needsRepair,
      lastServerSyncMicros: lastServerSyncMicros ?? this.lastServerSyncMicros,
      scene: scene ?? this.scene,
      photo: photo ?? this.photo,
      withPlace: withPlace ?? this.withPlace,
      categoryOrder: categoryOrder ?? this.categoryOrder,
      settingsBase: settingsBase ?? this.settingsBase,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ledgerId.present) {
      map['ledger_id'] = Variable<String>(ledgerId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (ownerUid.present) {
      map['owner_uid'] = Variable<String>(ownerUid.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (downloadComplete.present) {
      map['download_complete'] = Variable<bool>(downloadComplete.value);
    }
    if (needsRepair.present) {
      map['needs_repair'] = Variable<bool>(needsRepair.value);
    }
    if (lastServerSyncMicros.present) {
      map['last_server_sync_micros'] = Variable<int>(
        lastServerSyncMicros.value,
      );
    }
    if (scene.present) {
      map['scene'] = Variable<String>(scene.value);
    }
    if (photo.present) {
      map['photo'] = Variable<Uint8List>(photo.value);
    }
    if (withPlace.present) {
      map['with_place'] = Variable<bool>(withPlace.value);
    }
    if (categoryOrder.present) {
      map['category_order'] = Variable<String>(categoryOrder.value);
    }
    if (settingsBase.present) {
      map['settings_base'] = Variable<String>(settingsBase.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BooksCompanion(')
          ..write('ledgerId: $ledgerId, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('ownerUid: $ownerUid, ')
          ..write('role: $role, ')
          ..write('active: $active, ')
          ..write('archived: $archived, ')
          ..write('downloadComplete: $downloadComplete, ')
          ..write('needsRepair: $needsRepair, ')
          ..write('lastServerSyncMicros: $lastServerSyncMicros, ')
          ..write('scene: $scene, ')
          ..write('photo: $photo, ')
          ..write('withPlace: $withPlace, ')
          ..write('categoryOrder: $categoryOrder, ')
          ..write('settingsBase: $settingsBase, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AcceptedEventsTable extends AcceptedEvents
    with TableInfo<$AcceptedEventsTable, AcceptedEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AcceptedEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ledgerIdMeta = const VerificationMeta(
    'ledgerId',
  );
  @override
  late final GeneratedColumn<String> ledgerId = GeneratedColumn<String>(
    'ledger_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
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
  static const VerificationMeta _updatedAtSecondsMeta = const VerificationMeta(
    'updatedAtSeconds',
  );
  @override
  late final GeneratedColumn<int> updatedAtSeconds = GeneratedColumn<int>(
    'updated_at_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtNanosMeta = const VerificationMeta(
    'updatedAtNanos',
  );
  @override
  late final GeneratedColumn<int> updatedAtNanos = GeneratedColumn<int>(
    'updated_at_nanos',
    aliasedName,
    false,
    check: () => ComparableExpr(updatedAtNanos).isBetweenValues(0, 999999999),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    ledgerId,
    opId,
    entryId,
    payload,
    updatedAtSeconds,
    updatedAtNanos,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accepted_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<AcceptedEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ledger_id')) {
      context.handle(
        _ledgerIdMeta,
        ledgerId.isAcceptableOrUnknown(data['ledger_id']!, _ledgerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ledgerIdMeta);
    }
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('updated_at_seconds')) {
      context.handle(
        _updatedAtSecondsMeta,
        updatedAtSeconds.isAcceptableOrUnknown(
          data['updated_at_seconds']!,
          _updatedAtSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtSecondsMeta);
    }
    if (data.containsKey('updated_at_nanos')) {
      context.handle(
        _updatedAtNanosMeta,
        updatedAtNanos.isAcceptableOrUnknown(
          data['updated_at_nanos']!,
          _updatedAtNanosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtNanosMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ledgerId, opId};
  @override
  AcceptedEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AcceptedEventRow(
      ledgerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_id'],
      )!,
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      updatedAtSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_seconds'],
      )!,
      updatedAtNanos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_nanos'],
      )!,
    );
  }

  @override
  $AcceptedEventsTable createAlias(String alias) {
    return $AcceptedEventsTable(attachedDatabase, alias);
  }
}

class AcceptedEventRow extends DataClass
    implements Insertable<AcceptedEventRow> {
  final String ledgerId;
  final String opId;
  final String entryId;

  /// The complete immutable event as canonical JSON.
  final String payload;
  final int updatedAtSeconds;
  final int updatedAtNanos;
  const AcceptedEventRow({
    required this.ledgerId,
    required this.opId,
    required this.entryId,
    required this.payload,
    required this.updatedAtSeconds,
    required this.updatedAtNanos,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ledger_id'] = Variable<String>(ledgerId);
    map['op_id'] = Variable<String>(opId);
    map['entry_id'] = Variable<String>(entryId);
    map['payload'] = Variable<String>(payload);
    map['updated_at_seconds'] = Variable<int>(updatedAtSeconds);
    map['updated_at_nanos'] = Variable<int>(updatedAtNanos);
    return map;
  }

  AcceptedEventsCompanion toCompanion(bool nullToAbsent) {
    return AcceptedEventsCompanion(
      ledgerId: Value(ledgerId),
      opId: Value(opId),
      entryId: Value(entryId),
      payload: Value(payload),
      updatedAtSeconds: Value(updatedAtSeconds),
      updatedAtNanos: Value(updatedAtNanos),
    );
  }

  factory AcceptedEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AcceptedEventRow(
      ledgerId: serializer.fromJson<String>(json['ledgerId']),
      opId: serializer.fromJson<String>(json['opId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      payload: serializer.fromJson<String>(json['payload']),
      updatedAtSeconds: serializer.fromJson<int>(json['updatedAtSeconds']),
      updatedAtNanos: serializer.fromJson<int>(json['updatedAtNanos']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ledgerId': serializer.toJson<String>(ledgerId),
      'opId': serializer.toJson<String>(opId),
      'entryId': serializer.toJson<String>(entryId),
      'payload': serializer.toJson<String>(payload),
      'updatedAtSeconds': serializer.toJson<int>(updatedAtSeconds),
      'updatedAtNanos': serializer.toJson<int>(updatedAtNanos),
    };
  }

  AcceptedEventRow copyWith({
    String? ledgerId,
    String? opId,
    String? entryId,
    String? payload,
    int? updatedAtSeconds,
    int? updatedAtNanos,
  }) => AcceptedEventRow(
    ledgerId: ledgerId ?? this.ledgerId,
    opId: opId ?? this.opId,
    entryId: entryId ?? this.entryId,
    payload: payload ?? this.payload,
    updatedAtSeconds: updatedAtSeconds ?? this.updatedAtSeconds,
    updatedAtNanos: updatedAtNanos ?? this.updatedAtNanos,
  );
  AcceptedEventRow copyWithCompanion(AcceptedEventsCompanion data) {
    return AcceptedEventRow(
      ledgerId: data.ledgerId.present ? data.ledgerId.value : this.ledgerId,
      opId: data.opId.present ? data.opId.value : this.opId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      payload: data.payload.present ? data.payload.value : this.payload,
      updatedAtSeconds: data.updatedAtSeconds.present
          ? data.updatedAtSeconds.value
          : this.updatedAtSeconds,
      updatedAtNanos: data.updatedAtNanos.present
          ? data.updatedAtNanos.value
          : this.updatedAtNanos,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AcceptedEventRow(')
          ..write('ledgerId: $ledgerId, ')
          ..write('opId: $opId, ')
          ..write('entryId: $entryId, ')
          ..write('payload: $payload, ')
          ..write('updatedAtSeconds: $updatedAtSeconds, ')
          ..write('updatedAtNanos: $updatedAtNanos')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ledgerId,
    opId,
    entryId,
    payload,
    updatedAtSeconds,
    updatedAtNanos,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AcceptedEventRow &&
          other.ledgerId == this.ledgerId &&
          other.opId == this.opId &&
          other.entryId == this.entryId &&
          other.payload == this.payload &&
          other.updatedAtSeconds == this.updatedAtSeconds &&
          other.updatedAtNanos == this.updatedAtNanos);
}

class AcceptedEventsCompanion extends UpdateCompanion<AcceptedEventRow> {
  final Value<String> ledgerId;
  final Value<String> opId;
  final Value<String> entryId;
  final Value<String> payload;
  final Value<int> updatedAtSeconds;
  final Value<int> updatedAtNanos;
  final Value<int> rowid;
  const AcceptedEventsCompanion({
    this.ledgerId = const Value.absent(),
    this.opId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.payload = const Value.absent(),
    this.updatedAtSeconds = const Value.absent(),
    this.updatedAtNanos = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AcceptedEventsCompanion.insert({
    required String ledgerId,
    required String opId,
    required String entryId,
    required String payload,
    required int updatedAtSeconds,
    required int updatedAtNanos,
    this.rowid = const Value.absent(),
  }) : ledgerId = Value(ledgerId),
       opId = Value(opId),
       entryId = Value(entryId),
       payload = Value(payload),
       updatedAtSeconds = Value(updatedAtSeconds),
       updatedAtNanos = Value(updatedAtNanos);
  static Insertable<AcceptedEventRow> custom({
    Expression<String>? ledgerId,
    Expression<String>? opId,
    Expression<String>? entryId,
    Expression<String>? payload,
    Expression<int>? updatedAtSeconds,
    Expression<int>? updatedAtNanos,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ledgerId != null) 'ledger_id': ledgerId,
      if (opId != null) 'op_id': opId,
      if (entryId != null) 'entry_id': entryId,
      if (payload != null) 'payload': payload,
      if (updatedAtSeconds != null) 'updated_at_seconds': updatedAtSeconds,
      if (updatedAtNanos != null) 'updated_at_nanos': updatedAtNanos,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AcceptedEventsCompanion copyWith({
    Value<String>? ledgerId,
    Value<String>? opId,
    Value<String>? entryId,
    Value<String>? payload,
    Value<int>? updatedAtSeconds,
    Value<int>? updatedAtNanos,
    Value<int>? rowid,
  }) {
    return AcceptedEventsCompanion(
      ledgerId: ledgerId ?? this.ledgerId,
      opId: opId ?? this.opId,
      entryId: entryId ?? this.entryId,
      payload: payload ?? this.payload,
      updatedAtSeconds: updatedAtSeconds ?? this.updatedAtSeconds,
      updatedAtNanos: updatedAtNanos ?? this.updatedAtNanos,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ledgerId.present) {
      map['ledger_id'] = Variable<String>(ledgerId.value);
    }
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (updatedAtSeconds.present) {
      map['updated_at_seconds'] = Variable<int>(updatedAtSeconds.value);
    }
    if (updatedAtNanos.present) {
      map['updated_at_nanos'] = Variable<int>(updatedAtNanos.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AcceptedEventsCompanion(')
          ..write('ledgerId: $ledgerId, ')
          ..write('opId: $opId, ')
          ..write('entryId: $entryId, ')
          ..write('payload: $payload, ')
          ..write('updatedAtSeconds: $updatedAtSeconds, ')
          ..write('updatedAtNanos: $updatedAtNanos, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _ledgerIdMeta = const VerificationMeta(
    'ledgerId',
  );
  @override
  late final GeneratedColumn<String> ledgerId = GeneratedColumn<String>(
    'ledger_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalUidMeta = const VerificationMeta(
    'originalUid',
  );
  @override
  late final GeneratedColumn<String> originalUid = GeneratedColumn<String>(
    'original_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseIdMeta = const VerificationMeta('baseId');
  @override
  late final GeneratedColumn<String> baseId = GeneratedColumn<String>(
    'base_id',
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
    check: () => kind.isIn(['create', 'edit', 'delete']),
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
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    check: () => state.isIn([
      'queued',
      'submitted',
      'accepted',
      'retry_wait',
      'blocked',
      'rejected',
    ]),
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
  static const VerificationMeta _nextRetryMicrosMeta = const VerificationMeta(
    'nextRetryMicros',
  );
  @override
  late final GeneratedColumn<int> nextRetryMicros = GeneratedColumn<int>(
    'next_retry_micros',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorClassMeta = const VerificationMeta(
    'errorClass',
  );
  @override
  late final GeneratedColumn<String> errorClass = GeneratedColumn<String>(
    'error_class',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sequence,
    ledgerId,
    opId,
    entryId,
    originalUid,
    baseId,
    kind,
    payload,
    state,
    attempts,
    nextRetryMicros,
    errorClass,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    }
    if (data.containsKey('ledger_id')) {
      context.handle(
        _ledgerIdMeta,
        ledgerId.isAcceptableOrUnknown(data['ledger_id']!, _ledgerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ledgerIdMeta);
    }
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('original_uid')) {
      context.handle(
        _originalUidMeta,
        originalUid.isAcceptableOrUnknown(
          data['original_uid']!,
          _originalUidMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalUidMeta);
    }
    if (data.containsKey('base_id')) {
      context.handle(
        _baseIdMeta,
        baseId.isAcceptableOrUnknown(data['base_id']!, _baseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_baseIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_retry_micros')) {
      context.handle(
        _nextRetryMicrosMeta,
        nextRetryMicros.isAcceptableOrUnknown(
          data['next_retry_micros']!,
          _nextRetryMicrosMeta,
        ),
      );
    }
    if (data.containsKey('error_class')) {
      context.handle(
        _errorClassMeta,
        errorClass.isAcceptableOrUnknown(data['error_class']!, _errorClassMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sequence};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {ledgerId, opId},
  ];
  @override
  OutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxRow(
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      ledgerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_id'],
      )!,
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      originalUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_uid'],
      )!,
      baseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextRetryMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_retry_micros'],
      ),
      errorClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_class'],
      ),
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OutboxRow extends DataClass implements Insertable<OutboxRow> {
  /// Local order. AUTOINCREMENT never reuses a number, even after deletes.
  final int sequence;
  final String ledgerId;
  final String opId;
  final String entryId;
  final String originalUid;
  final String baseId;
  final String kind;
  final String payload;
  final String state;
  final int attempts;
  final int? nextRetryMicros;
  final String? errorClass;
  const OutboxRow({
    required this.sequence,
    required this.ledgerId,
    required this.opId,
    required this.entryId,
    required this.originalUid,
    required this.baseId,
    required this.kind,
    required this.payload,
    required this.state,
    required this.attempts,
    this.nextRetryMicros,
    this.errorClass,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['sequence'] = Variable<int>(sequence);
    map['ledger_id'] = Variable<String>(ledgerId);
    map['op_id'] = Variable<String>(opId);
    map['entry_id'] = Variable<String>(entryId);
    map['original_uid'] = Variable<String>(originalUid);
    map['base_id'] = Variable<String>(baseId);
    map['kind'] = Variable<String>(kind);
    map['payload'] = Variable<String>(payload);
    map['state'] = Variable<String>(state);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || nextRetryMicros != null) {
      map['next_retry_micros'] = Variable<int>(nextRetryMicros);
    }
    if (!nullToAbsent || errorClass != null) {
      map['error_class'] = Variable<String>(errorClass);
    }
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      sequence: Value(sequence),
      ledgerId: Value(ledgerId),
      opId: Value(opId),
      entryId: Value(entryId),
      originalUid: Value(originalUid),
      baseId: Value(baseId),
      kind: Value(kind),
      payload: Value(payload),
      state: Value(state),
      attempts: Value(attempts),
      nextRetryMicros: nextRetryMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRetryMicros),
      errorClass: errorClass == null && nullToAbsent
          ? const Value.absent()
          : Value(errorClass),
    );
  }

  factory OutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxRow(
      sequence: serializer.fromJson<int>(json['sequence']),
      ledgerId: serializer.fromJson<String>(json['ledgerId']),
      opId: serializer.fromJson<String>(json['opId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      originalUid: serializer.fromJson<String>(json['originalUid']),
      baseId: serializer.fromJson<String>(json['baseId']),
      kind: serializer.fromJson<String>(json['kind']),
      payload: serializer.fromJson<String>(json['payload']),
      state: serializer.fromJson<String>(json['state']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextRetryMicros: serializer.fromJson<int?>(json['nextRetryMicros']),
      errorClass: serializer.fromJson<String?>(json['errorClass']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sequence': serializer.toJson<int>(sequence),
      'ledgerId': serializer.toJson<String>(ledgerId),
      'opId': serializer.toJson<String>(opId),
      'entryId': serializer.toJson<String>(entryId),
      'originalUid': serializer.toJson<String>(originalUid),
      'baseId': serializer.toJson<String>(baseId),
      'kind': serializer.toJson<String>(kind),
      'payload': serializer.toJson<String>(payload),
      'state': serializer.toJson<String>(state),
      'attempts': serializer.toJson<int>(attempts),
      'nextRetryMicros': serializer.toJson<int?>(nextRetryMicros),
      'errorClass': serializer.toJson<String?>(errorClass),
    };
  }

  OutboxRow copyWith({
    int? sequence,
    String? ledgerId,
    String? opId,
    String? entryId,
    String? originalUid,
    String? baseId,
    String? kind,
    String? payload,
    String? state,
    int? attempts,
    Value<int?> nextRetryMicros = const Value.absent(),
    Value<String?> errorClass = const Value.absent(),
  }) => OutboxRow(
    sequence: sequence ?? this.sequence,
    ledgerId: ledgerId ?? this.ledgerId,
    opId: opId ?? this.opId,
    entryId: entryId ?? this.entryId,
    originalUid: originalUid ?? this.originalUid,
    baseId: baseId ?? this.baseId,
    kind: kind ?? this.kind,
    payload: payload ?? this.payload,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    nextRetryMicros: nextRetryMicros.present
        ? nextRetryMicros.value
        : this.nextRetryMicros,
    errorClass: errorClass.present ? errorClass.value : this.errorClass,
  );
  OutboxRow copyWithCompanion(OutboxCompanion data) {
    return OutboxRow(
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      ledgerId: data.ledgerId.present ? data.ledgerId.value : this.ledgerId,
      opId: data.opId.present ? data.opId.value : this.opId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      originalUid: data.originalUid.present
          ? data.originalUid.value
          : this.originalUid,
      baseId: data.baseId.present ? data.baseId.value : this.baseId,
      kind: data.kind.present ? data.kind.value : this.kind,
      payload: data.payload.present ? data.payload.value : this.payload,
      state: data.state.present ? data.state.value : this.state,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextRetryMicros: data.nextRetryMicros.present
          ? data.nextRetryMicros.value
          : this.nextRetryMicros,
      errorClass: data.errorClass.present
          ? data.errorClass.value
          : this.errorClass,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRow(')
          ..write('sequence: $sequence, ')
          ..write('ledgerId: $ledgerId, ')
          ..write('opId: $opId, ')
          ..write('entryId: $entryId, ')
          ..write('originalUid: $originalUid, ')
          ..write('baseId: $baseId, ')
          ..write('kind: $kind, ')
          ..write('payload: $payload, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('nextRetryMicros: $nextRetryMicros, ')
          ..write('errorClass: $errorClass')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sequence,
    ledgerId,
    opId,
    entryId,
    originalUid,
    baseId,
    kind,
    payload,
    state,
    attempts,
    nextRetryMicros,
    errorClass,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxRow &&
          other.sequence == this.sequence &&
          other.ledgerId == this.ledgerId &&
          other.opId == this.opId &&
          other.entryId == this.entryId &&
          other.originalUid == this.originalUid &&
          other.baseId == this.baseId &&
          other.kind == this.kind &&
          other.payload == this.payload &&
          other.state == this.state &&
          other.attempts == this.attempts &&
          other.nextRetryMicros == this.nextRetryMicros &&
          other.errorClass == this.errorClass);
}

class OutboxCompanion extends UpdateCompanion<OutboxRow> {
  final Value<int> sequence;
  final Value<String> ledgerId;
  final Value<String> opId;
  final Value<String> entryId;
  final Value<String> originalUid;
  final Value<String> baseId;
  final Value<String> kind;
  final Value<String> payload;
  final Value<String> state;
  final Value<int> attempts;
  final Value<int?> nextRetryMicros;
  final Value<String?> errorClass;
  const OutboxCompanion({
    this.sequence = const Value.absent(),
    this.ledgerId = const Value.absent(),
    this.opId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.originalUid = const Value.absent(),
    this.baseId = const Value.absent(),
    this.kind = const Value.absent(),
    this.payload = const Value.absent(),
    this.state = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextRetryMicros = const Value.absent(),
    this.errorClass = const Value.absent(),
  });
  OutboxCompanion.insert({
    this.sequence = const Value.absent(),
    required String ledgerId,
    required String opId,
    required String entryId,
    required String originalUid,
    required String baseId,
    required String kind,
    required String payload,
    required String state,
    this.attempts = const Value.absent(),
    this.nextRetryMicros = const Value.absent(),
    this.errorClass = const Value.absent(),
  }) : ledgerId = Value(ledgerId),
       opId = Value(opId),
       entryId = Value(entryId),
       originalUid = Value(originalUid),
       baseId = Value(baseId),
       kind = Value(kind),
       payload = Value(payload),
       state = Value(state);
  static Insertable<OutboxRow> custom({
    Expression<int>? sequence,
    Expression<String>? ledgerId,
    Expression<String>? opId,
    Expression<String>? entryId,
    Expression<String>? originalUid,
    Expression<String>? baseId,
    Expression<String>? kind,
    Expression<String>? payload,
    Expression<String>? state,
    Expression<int>? attempts,
    Expression<int>? nextRetryMicros,
    Expression<String>? errorClass,
  }) {
    return RawValuesInsertable({
      if (sequence != null) 'sequence': sequence,
      if (ledgerId != null) 'ledger_id': ledgerId,
      if (opId != null) 'op_id': opId,
      if (entryId != null) 'entry_id': entryId,
      if (originalUid != null) 'original_uid': originalUid,
      if (baseId != null) 'base_id': baseId,
      if (kind != null) 'kind': kind,
      if (payload != null) 'payload': payload,
      if (state != null) 'state': state,
      if (attempts != null) 'attempts': attempts,
      if (nextRetryMicros != null) 'next_retry_micros': nextRetryMicros,
      if (errorClass != null) 'error_class': errorClass,
    });
  }

  OutboxCompanion copyWith({
    Value<int>? sequence,
    Value<String>? ledgerId,
    Value<String>? opId,
    Value<String>? entryId,
    Value<String>? originalUid,
    Value<String>? baseId,
    Value<String>? kind,
    Value<String>? payload,
    Value<String>? state,
    Value<int>? attempts,
    Value<int?>? nextRetryMicros,
    Value<String?>? errorClass,
  }) {
    return OutboxCompanion(
      sequence: sequence ?? this.sequence,
      ledgerId: ledgerId ?? this.ledgerId,
      opId: opId ?? this.opId,
      entryId: entryId ?? this.entryId,
      originalUid: originalUid ?? this.originalUid,
      baseId: baseId ?? this.baseId,
      kind: kind ?? this.kind,
      payload: payload ?? this.payload,
      state: state ?? this.state,
      attempts: attempts ?? this.attempts,
      nextRetryMicros: nextRetryMicros ?? this.nextRetryMicros,
      errorClass: errorClass ?? this.errorClass,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (ledgerId.present) {
      map['ledger_id'] = Variable<String>(ledgerId.value);
    }
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (originalUid.present) {
      map['original_uid'] = Variable<String>(originalUid.value);
    }
    if (baseId.present) {
      map['base_id'] = Variable<String>(baseId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextRetryMicros.present) {
      map['next_retry_micros'] = Variable<int>(nextRetryMicros.value);
    }
    if (errorClass.present) {
      map['error_class'] = Variable<String>(errorClass.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('sequence: $sequence, ')
          ..write('ledgerId: $ledgerId, ')
          ..write('opId: $opId, ')
          ..write('entryId: $entryId, ')
          ..write('originalUid: $originalUid, ')
          ..write('baseId: $baseId, ')
          ..write('kind: $kind, ')
          ..write('payload: $payload, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('nextRetryMicros: $nextRetryMicros, ')
          ..write('errorClass: $errorClass')
          ..write(')'))
        .toString();
  }
}

class $EntryViewsTable extends EntryViews
    with TableInfo<$EntryViewsTable, EntryViewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntryViewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ledgerIdMeta = const VerificationMeta(
    'ledgerId',
  );
  @override
  late final GeneratedColumn<String> ledgerId = GeneratedColumn<String>(
    'ledger_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    false,
    check: () => direction.isIn(['credit', 'debit']),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMinorMeta = const VerificationMeta(
    'amountMinor',
  );
  @override
  late final GeneratedColumn<int> amountMinor = GeneratedColumn<int>(
    'amount_minor',
    aliasedName,
    false,
    check: () => ComparableExpr(amountMinor).isBetweenValues(1, 999999999999),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paymentModeMeta = const VerificationMeta(
    'paymentMode',
  );
  @override
  late final GeneratedColumn<String> paymentMode = GeneratedColumn<String>(
    'payment_mode',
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
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMicrosMeta = const VerificationMeta(
    'occurredAtMicros',
  );
  @override
  late final GeneratedColumn<int> occurredAtMicros = GeneratedColumn<int>(
    'occurred_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _placeLatE6Meta = const VerificationMeta(
    'placeLatE6',
  );
  @override
  late final GeneratedColumn<int> placeLatE6 = GeneratedColumn<int>(
    'place_lat_e6',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _placeLngE6Meta = const VerificationMeta(
    'placeLngE6',
  );
  @override
  late final GeneratedColumn<int> placeLngE6 = GeneratedColumn<int>(
    'place_lng_e6',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _placeAccuracyMMeta = const VerificationMeta(
    'placeAccuracyM',
  );
  @override
  late final GeneratedColumn<int> placeAccuracyM = GeneratedColumn<int>(
    'place_accuracy_m',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _winnersMeta = const VerificationMeta(
    'winners',
  );
  @override
  late final GeneratedColumn<String> winners = GeneratedColumn<String>(
    'winners',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latestBaseIdMeta = const VerificationMeta(
    'latestBaseId',
  );
  @override
  late final GeneratedColumn<String> latestBaseId = GeneratedColumn<String>(
    'latest_base_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pendingCountMeta = const VerificationMeta(
    'pendingCount',
  );
  @override
  late final GeneratedColumn<int> pendingCount = GeneratedColumn<int>(
    'pending_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    ledgerId,
    entryId,
    direction,
    amountMinor,
    category,
    paymentMode,
    note,
    occurredAtMicros,
    placeLatE6,
    placeLngE6,
    placeAccuracyM,
    winners,
    latestBaseId,
    deleted,
    pendingCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entry_views';
  @override
  VerificationContext validateIntegrity(
    Insertable<EntryViewRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ledger_id')) {
      context.handle(
        _ledgerIdMeta,
        ledgerId.isAcceptableOrUnknown(data['ledger_id']!, _ledgerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ledgerIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    } else if (isInserting) {
      context.missing(_directionMeta);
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
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('payment_mode')) {
      context.handle(
        _paymentModeMeta,
        paymentMode.isAcceptableOrUnknown(
          data['payment_mode']!,
          _paymentModeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_paymentModeMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    if (data.containsKey('occurred_at_micros')) {
      context.handle(
        _occurredAtMicrosMeta,
        occurredAtMicros.isAcceptableOrUnknown(
          data['occurred_at_micros']!,
          _occurredAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMicrosMeta);
    }
    if (data.containsKey('place_lat_e6')) {
      context.handle(
        _placeLatE6Meta,
        placeLatE6.isAcceptableOrUnknown(
          data['place_lat_e6']!,
          _placeLatE6Meta,
        ),
      );
    }
    if (data.containsKey('place_lng_e6')) {
      context.handle(
        _placeLngE6Meta,
        placeLngE6.isAcceptableOrUnknown(
          data['place_lng_e6']!,
          _placeLngE6Meta,
        ),
      );
    }
    if (data.containsKey('place_accuracy_m')) {
      context.handle(
        _placeAccuracyMMeta,
        placeAccuracyM.isAcceptableOrUnknown(
          data['place_accuracy_m']!,
          _placeAccuracyMMeta,
        ),
      );
    }
    if (data.containsKey('winners')) {
      context.handle(
        _winnersMeta,
        winners.isAcceptableOrUnknown(data['winners']!, _winnersMeta),
      );
    } else if (isInserting) {
      context.missing(_winnersMeta);
    }
    if (data.containsKey('latest_base_id')) {
      context.handle(
        _latestBaseIdMeta,
        latestBaseId.isAcceptableOrUnknown(
          data['latest_base_id']!,
          _latestBaseIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_latestBaseIdMeta);
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('pending_count')) {
      context.handle(
        _pendingCountMeta,
        pendingCount.isAcceptableOrUnknown(
          data['pending_count']!,
          _pendingCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ledgerId, entryId};
  @override
  EntryViewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EntryViewRow(
      ledgerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      )!,
      amountMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_minor'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      paymentMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payment_mode'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      occurredAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at_micros'],
      )!,
      placeLatE6: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}place_lat_e6'],
      ),
      placeLngE6: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}place_lng_e6'],
      ),
      placeAccuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}place_accuracy_m'],
      ),
      winners: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}winners'],
      )!,
      latestBaseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_base_id'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      pendingCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pending_count'],
      )!,
    );
  }

  @override
  $EntryViewsTable createAlias(String alias) {
    return $EntryViewsTable(attachedDatabase, alias);
  }
}

class EntryViewRow extends DataClass implements Insertable<EntryViewRow> {
  final String ledgerId;
  final String entryId;
  final String direction;

  /// Whole paise.
  final int amountMinor;
  final String category;
  final String paymentMode;
  final String note;
  final int occurredAtMicros;

  /// Where it was made, in millionths of a degree, and within how many metres. All of
  /// them or none. Added in version 3.
  final int? placeLatE6;
  final int? placeLngE6;
  final int? placeAccuracyM;

  /// Winning operation ID for each field, in the order of `EntryField`. Empty for a
  /// place that was never set.
  final String winners;
  final String latestBaseId;
  final bool deleted;
  final int pendingCount;
  const EntryViewRow({
    required this.ledgerId,
    required this.entryId,
    required this.direction,
    required this.amountMinor,
    required this.category,
    required this.paymentMode,
    required this.note,
    required this.occurredAtMicros,
    this.placeLatE6,
    this.placeLngE6,
    this.placeAccuracyM,
    required this.winners,
    required this.latestBaseId,
    required this.deleted,
    required this.pendingCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ledger_id'] = Variable<String>(ledgerId);
    map['entry_id'] = Variable<String>(entryId);
    map['direction'] = Variable<String>(direction);
    map['amount_minor'] = Variable<int>(amountMinor);
    map['category'] = Variable<String>(category);
    map['payment_mode'] = Variable<String>(paymentMode);
    map['note'] = Variable<String>(note);
    map['occurred_at_micros'] = Variable<int>(occurredAtMicros);
    if (!nullToAbsent || placeLatE6 != null) {
      map['place_lat_e6'] = Variable<int>(placeLatE6);
    }
    if (!nullToAbsent || placeLngE6 != null) {
      map['place_lng_e6'] = Variable<int>(placeLngE6);
    }
    if (!nullToAbsent || placeAccuracyM != null) {
      map['place_accuracy_m'] = Variable<int>(placeAccuracyM);
    }
    map['winners'] = Variable<String>(winners);
    map['latest_base_id'] = Variable<String>(latestBaseId);
    map['deleted'] = Variable<bool>(deleted);
    map['pending_count'] = Variable<int>(pendingCount);
    return map;
  }

  EntryViewsCompanion toCompanion(bool nullToAbsent) {
    return EntryViewsCompanion(
      ledgerId: Value(ledgerId),
      entryId: Value(entryId),
      direction: Value(direction),
      amountMinor: Value(amountMinor),
      category: Value(category),
      paymentMode: Value(paymentMode),
      note: Value(note),
      occurredAtMicros: Value(occurredAtMicros),
      placeLatE6: placeLatE6 == null && nullToAbsent
          ? const Value.absent()
          : Value(placeLatE6),
      placeLngE6: placeLngE6 == null && nullToAbsent
          ? const Value.absent()
          : Value(placeLngE6),
      placeAccuracyM: placeAccuracyM == null && nullToAbsent
          ? const Value.absent()
          : Value(placeAccuracyM),
      winners: Value(winners),
      latestBaseId: Value(latestBaseId),
      deleted: Value(deleted),
      pendingCount: Value(pendingCount),
    );
  }

  factory EntryViewRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EntryViewRow(
      ledgerId: serializer.fromJson<String>(json['ledgerId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      direction: serializer.fromJson<String>(json['direction']),
      amountMinor: serializer.fromJson<int>(json['amountMinor']),
      category: serializer.fromJson<String>(json['category']),
      paymentMode: serializer.fromJson<String>(json['paymentMode']),
      note: serializer.fromJson<String>(json['note']),
      occurredAtMicros: serializer.fromJson<int>(json['occurredAtMicros']),
      placeLatE6: serializer.fromJson<int?>(json['placeLatE6']),
      placeLngE6: serializer.fromJson<int?>(json['placeLngE6']),
      placeAccuracyM: serializer.fromJson<int?>(json['placeAccuracyM']),
      winners: serializer.fromJson<String>(json['winners']),
      latestBaseId: serializer.fromJson<String>(json['latestBaseId']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      pendingCount: serializer.fromJson<int>(json['pendingCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ledgerId': serializer.toJson<String>(ledgerId),
      'entryId': serializer.toJson<String>(entryId),
      'direction': serializer.toJson<String>(direction),
      'amountMinor': serializer.toJson<int>(amountMinor),
      'category': serializer.toJson<String>(category),
      'paymentMode': serializer.toJson<String>(paymentMode),
      'note': serializer.toJson<String>(note),
      'occurredAtMicros': serializer.toJson<int>(occurredAtMicros),
      'placeLatE6': serializer.toJson<int?>(placeLatE6),
      'placeLngE6': serializer.toJson<int?>(placeLngE6),
      'placeAccuracyM': serializer.toJson<int?>(placeAccuracyM),
      'winners': serializer.toJson<String>(winners),
      'latestBaseId': serializer.toJson<String>(latestBaseId),
      'deleted': serializer.toJson<bool>(deleted),
      'pendingCount': serializer.toJson<int>(pendingCount),
    };
  }

  EntryViewRow copyWith({
    String? ledgerId,
    String? entryId,
    String? direction,
    int? amountMinor,
    String? category,
    String? paymentMode,
    String? note,
    int? occurredAtMicros,
    Value<int?> placeLatE6 = const Value.absent(),
    Value<int?> placeLngE6 = const Value.absent(),
    Value<int?> placeAccuracyM = const Value.absent(),
    String? winners,
    String? latestBaseId,
    bool? deleted,
    int? pendingCount,
  }) => EntryViewRow(
    ledgerId: ledgerId ?? this.ledgerId,
    entryId: entryId ?? this.entryId,
    direction: direction ?? this.direction,
    amountMinor: amountMinor ?? this.amountMinor,
    category: category ?? this.category,
    paymentMode: paymentMode ?? this.paymentMode,
    note: note ?? this.note,
    occurredAtMicros: occurredAtMicros ?? this.occurredAtMicros,
    placeLatE6: placeLatE6.present ? placeLatE6.value : this.placeLatE6,
    placeLngE6: placeLngE6.present ? placeLngE6.value : this.placeLngE6,
    placeAccuracyM: placeAccuracyM.present
        ? placeAccuracyM.value
        : this.placeAccuracyM,
    winners: winners ?? this.winners,
    latestBaseId: latestBaseId ?? this.latestBaseId,
    deleted: deleted ?? this.deleted,
    pendingCount: pendingCount ?? this.pendingCount,
  );
  EntryViewRow copyWithCompanion(EntryViewsCompanion data) {
    return EntryViewRow(
      ledgerId: data.ledgerId.present ? data.ledgerId.value : this.ledgerId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      direction: data.direction.present ? data.direction.value : this.direction,
      amountMinor: data.amountMinor.present
          ? data.amountMinor.value
          : this.amountMinor,
      category: data.category.present ? data.category.value : this.category,
      paymentMode: data.paymentMode.present
          ? data.paymentMode.value
          : this.paymentMode,
      note: data.note.present ? data.note.value : this.note,
      occurredAtMicros: data.occurredAtMicros.present
          ? data.occurredAtMicros.value
          : this.occurredAtMicros,
      placeLatE6: data.placeLatE6.present
          ? data.placeLatE6.value
          : this.placeLatE6,
      placeLngE6: data.placeLngE6.present
          ? data.placeLngE6.value
          : this.placeLngE6,
      placeAccuracyM: data.placeAccuracyM.present
          ? data.placeAccuracyM.value
          : this.placeAccuracyM,
      winners: data.winners.present ? data.winners.value : this.winners,
      latestBaseId: data.latestBaseId.present
          ? data.latestBaseId.value
          : this.latestBaseId,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      pendingCount: data.pendingCount.present
          ? data.pendingCount.value
          : this.pendingCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EntryViewRow(')
          ..write('ledgerId: $ledgerId, ')
          ..write('entryId: $entryId, ')
          ..write('direction: $direction, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('category: $category, ')
          ..write('paymentMode: $paymentMode, ')
          ..write('note: $note, ')
          ..write('occurredAtMicros: $occurredAtMicros, ')
          ..write('placeLatE6: $placeLatE6, ')
          ..write('placeLngE6: $placeLngE6, ')
          ..write('placeAccuracyM: $placeAccuracyM, ')
          ..write('winners: $winners, ')
          ..write('latestBaseId: $latestBaseId, ')
          ..write('deleted: $deleted, ')
          ..write('pendingCount: $pendingCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ledgerId,
    entryId,
    direction,
    amountMinor,
    category,
    paymentMode,
    note,
    occurredAtMicros,
    placeLatE6,
    placeLngE6,
    placeAccuracyM,
    winners,
    latestBaseId,
    deleted,
    pendingCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EntryViewRow &&
          other.ledgerId == this.ledgerId &&
          other.entryId == this.entryId &&
          other.direction == this.direction &&
          other.amountMinor == this.amountMinor &&
          other.category == this.category &&
          other.paymentMode == this.paymentMode &&
          other.note == this.note &&
          other.occurredAtMicros == this.occurredAtMicros &&
          other.placeLatE6 == this.placeLatE6 &&
          other.placeLngE6 == this.placeLngE6 &&
          other.placeAccuracyM == this.placeAccuracyM &&
          other.winners == this.winners &&
          other.latestBaseId == this.latestBaseId &&
          other.deleted == this.deleted &&
          other.pendingCount == this.pendingCount);
}

class EntryViewsCompanion extends UpdateCompanion<EntryViewRow> {
  final Value<String> ledgerId;
  final Value<String> entryId;
  final Value<String> direction;
  final Value<int> amountMinor;
  final Value<String> category;
  final Value<String> paymentMode;
  final Value<String> note;
  final Value<int> occurredAtMicros;
  final Value<int?> placeLatE6;
  final Value<int?> placeLngE6;
  final Value<int?> placeAccuracyM;
  final Value<String> winners;
  final Value<String> latestBaseId;
  final Value<bool> deleted;
  final Value<int> pendingCount;
  final Value<int> rowid;
  const EntryViewsCompanion({
    this.ledgerId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.direction = const Value.absent(),
    this.amountMinor = const Value.absent(),
    this.category = const Value.absent(),
    this.paymentMode = const Value.absent(),
    this.note = const Value.absent(),
    this.occurredAtMicros = const Value.absent(),
    this.placeLatE6 = const Value.absent(),
    this.placeLngE6 = const Value.absent(),
    this.placeAccuracyM = const Value.absent(),
    this.winners = const Value.absent(),
    this.latestBaseId = const Value.absent(),
    this.deleted = const Value.absent(),
    this.pendingCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EntryViewsCompanion.insert({
    required String ledgerId,
    required String entryId,
    required String direction,
    required int amountMinor,
    required String category,
    required String paymentMode,
    required String note,
    required int occurredAtMicros,
    this.placeLatE6 = const Value.absent(),
    this.placeLngE6 = const Value.absent(),
    this.placeAccuracyM = const Value.absent(),
    required String winners,
    required String latestBaseId,
    this.deleted = const Value.absent(),
    this.pendingCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ledgerId = Value(ledgerId),
       entryId = Value(entryId),
       direction = Value(direction),
       amountMinor = Value(amountMinor),
       category = Value(category),
       paymentMode = Value(paymentMode),
       note = Value(note),
       occurredAtMicros = Value(occurredAtMicros),
       winners = Value(winners),
       latestBaseId = Value(latestBaseId);
  static Insertable<EntryViewRow> custom({
    Expression<String>? ledgerId,
    Expression<String>? entryId,
    Expression<String>? direction,
    Expression<int>? amountMinor,
    Expression<String>? category,
    Expression<String>? paymentMode,
    Expression<String>? note,
    Expression<int>? occurredAtMicros,
    Expression<int>? placeLatE6,
    Expression<int>? placeLngE6,
    Expression<int>? placeAccuracyM,
    Expression<String>? winners,
    Expression<String>? latestBaseId,
    Expression<bool>? deleted,
    Expression<int>? pendingCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ledgerId != null) 'ledger_id': ledgerId,
      if (entryId != null) 'entry_id': entryId,
      if (direction != null) 'direction': direction,
      if (amountMinor != null) 'amount_minor': amountMinor,
      if (category != null) 'category': category,
      if (paymentMode != null) 'payment_mode': paymentMode,
      if (note != null) 'note': note,
      if (occurredAtMicros != null) 'occurred_at_micros': occurredAtMicros,
      if (placeLatE6 != null) 'place_lat_e6': placeLatE6,
      if (placeLngE6 != null) 'place_lng_e6': placeLngE6,
      if (placeAccuracyM != null) 'place_accuracy_m': placeAccuracyM,
      if (winners != null) 'winners': winners,
      if (latestBaseId != null) 'latest_base_id': latestBaseId,
      if (deleted != null) 'deleted': deleted,
      if (pendingCount != null) 'pending_count': pendingCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EntryViewsCompanion copyWith({
    Value<String>? ledgerId,
    Value<String>? entryId,
    Value<String>? direction,
    Value<int>? amountMinor,
    Value<String>? category,
    Value<String>? paymentMode,
    Value<String>? note,
    Value<int>? occurredAtMicros,
    Value<int?>? placeLatE6,
    Value<int?>? placeLngE6,
    Value<int?>? placeAccuracyM,
    Value<String>? winners,
    Value<String>? latestBaseId,
    Value<bool>? deleted,
    Value<int>? pendingCount,
    Value<int>? rowid,
  }) {
    return EntryViewsCompanion(
      ledgerId: ledgerId ?? this.ledgerId,
      entryId: entryId ?? this.entryId,
      direction: direction ?? this.direction,
      amountMinor: amountMinor ?? this.amountMinor,
      category: category ?? this.category,
      paymentMode: paymentMode ?? this.paymentMode,
      note: note ?? this.note,
      occurredAtMicros: occurredAtMicros ?? this.occurredAtMicros,
      placeLatE6: placeLatE6 ?? this.placeLatE6,
      placeLngE6: placeLngE6 ?? this.placeLngE6,
      placeAccuracyM: placeAccuracyM ?? this.placeAccuracyM,
      winners: winners ?? this.winners,
      latestBaseId: latestBaseId ?? this.latestBaseId,
      deleted: deleted ?? this.deleted,
      pendingCount: pendingCount ?? this.pendingCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ledgerId.present) {
      map['ledger_id'] = Variable<String>(ledgerId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (amountMinor.present) {
      map['amount_minor'] = Variable<int>(amountMinor.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (paymentMode.present) {
      map['payment_mode'] = Variable<String>(paymentMode.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (occurredAtMicros.present) {
      map['occurred_at_micros'] = Variable<int>(occurredAtMicros.value);
    }
    if (placeLatE6.present) {
      map['place_lat_e6'] = Variable<int>(placeLatE6.value);
    }
    if (placeLngE6.present) {
      map['place_lng_e6'] = Variable<int>(placeLngE6.value);
    }
    if (placeAccuracyM.present) {
      map['place_accuracy_m'] = Variable<int>(placeAccuracyM.value);
    }
    if (winners.present) {
      map['winners'] = Variable<String>(winners.value);
    }
    if (latestBaseId.present) {
      map['latest_base_id'] = Variable<String>(latestBaseId.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (pendingCount.present) {
      map['pending_count'] = Variable<int>(pendingCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntryViewsCompanion(')
          ..write('ledgerId: $ledgerId, ')
          ..write('entryId: $entryId, ')
          ..write('direction: $direction, ')
          ..write('amountMinor: $amountMinor, ')
          ..write('category: $category, ')
          ..write('paymentMode: $paymentMode, ')
          ..write('note: $note, ')
          ..write('occurredAtMicros: $occurredAtMicros, ')
          ..write('placeLatE6: $placeLatE6, ')
          ..write('placeLngE6: $placeLngE6, ')
          ..write('placeAccuracyM: $placeAccuracyM, ')
          ..write('winners: $winners, ')
          ..write('latestBaseId: $latestBaseId, ')
          ..write('deleted: $deleted, ')
          ..write('pendingCount: $pendingCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookTotalsTable extends BookTotals
    with TableInfo<$BookTotalsTable, BookTotalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookTotalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ledgerIdMeta = const VerificationMeta(
    'ledgerId',
  );
  @override
  late final GeneratedColumn<String> ledgerId = GeneratedColumn<String>(
    'ledger_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _confirmedIncomeMeta = const VerificationMeta(
    'confirmedIncome',
  );
  @override
  late final GeneratedColumn<String> confirmedIncome = GeneratedColumn<String>(
    'confirmed_income',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('0'),
  );
  static const VerificationMeta _confirmedExpenseMeta = const VerificationMeta(
    'confirmedExpense',
  );
  @override
  late final GeneratedColumn<String> confirmedExpense = GeneratedColumn<String>(
    'confirmed_expense',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('0'),
  );
  static const VerificationMeta _provisionalIncomeMeta = const VerificationMeta(
    'provisionalIncome',
  );
  @override
  late final GeneratedColumn<String> provisionalIncome =
      GeneratedColumn<String>(
        'provisional_income',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('0'),
      );
  static const VerificationMeta _provisionalExpenseMeta =
      const VerificationMeta('provisionalExpense');
  @override
  late final GeneratedColumn<String> provisionalExpense =
      GeneratedColumn<String>(
        'provisional_expense',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('0'),
      );
  static const VerificationMeta _replicaGenerationMeta = const VerificationMeta(
    'replicaGeneration',
  );
  @override
  late final GeneratedColumn<int> replicaGeneration = GeneratedColumn<int>(
    'replica_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    ledgerId,
    confirmedIncome,
    confirmedExpense,
    provisionalIncome,
    provisionalExpense,
    replicaGeneration,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_totals';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookTotalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ledger_id')) {
      context.handle(
        _ledgerIdMeta,
        ledgerId.isAcceptableOrUnknown(data['ledger_id']!, _ledgerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ledgerIdMeta);
    }
    if (data.containsKey('confirmed_income')) {
      context.handle(
        _confirmedIncomeMeta,
        confirmedIncome.isAcceptableOrUnknown(
          data['confirmed_income']!,
          _confirmedIncomeMeta,
        ),
      );
    }
    if (data.containsKey('confirmed_expense')) {
      context.handle(
        _confirmedExpenseMeta,
        confirmedExpense.isAcceptableOrUnknown(
          data['confirmed_expense']!,
          _confirmedExpenseMeta,
        ),
      );
    }
    if (data.containsKey('provisional_income')) {
      context.handle(
        _provisionalIncomeMeta,
        provisionalIncome.isAcceptableOrUnknown(
          data['provisional_income']!,
          _provisionalIncomeMeta,
        ),
      );
    }
    if (data.containsKey('provisional_expense')) {
      context.handle(
        _provisionalExpenseMeta,
        provisionalExpense.isAcceptableOrUnknown(
          data['provisional_expense']!,
          _provisionalExpenseMeta,
        ),
      );
    }
    if (data.containsKey('replica_generation')) {
      context.handle(
        _replicaGenerationMeta,
        replicaGeneration.isAcceptableOrUnknown(
          data['replica_generation']!,
          _replicaGenerationMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ledgerId};
  @override
  BookTotalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookTotalRow(
      ledgerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_id'],
      )!,
      confirmedIncome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}confirmed_income'],
      )!,
      confirmedExpense: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}confirmed_expense'],
      )!,
      provisionalIncome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provisional_income'],
      )!,
      provisionalExpense: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provisional_expense'],
      )!,
      replicaGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}replica_generation'],
      )!,
    );
  }

  @override
  $BookTotalsTable createAlias(String alias) {
    return $BookTotalsTable(attachedDatabase, alias);
  }
}

class BookTotalRow extends DataClass implements Insertable<BookTotalRow> {
  final String ledgerId;
  final String confirmedIncome;
  final String confirmedExpense;
  final String provisionalIncome;
  final String provisionalExpense;
  final int replicaGeneration;
  const BookTotalRow({
    required this.ledgerId,
    required this.confirmedIncome,
    required this.confirmedExpense,
    required this.provisionalIncome,
    required this.provisionalExpense,
    required this.replicaGeneration,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ledger_id'] = Variable<String>(ledgerId);
    map['confirmed_income'] = Variable<String>(confirmedIncome);
    map['confirmed_expense'] = Variable<String>(confirmedExpense);
    map['provisional_income'] = Variable<String>(provisionalIncome);
    map['provisional_expense'] = Variable<String>(provisionalExpense);
    map['replica_generation'] = Variable<int>(replicaGeneration);
    return map;
  }

  BookTotalsCompanion toCompanion(bool nullToAbsent) {
    return BookTotalsCompanion(
      ledgerId: Value(ledgerId),
      confirmedIncome: Value(confirmedIncome),
      confirmedExpense: Value(confirmedExpense),
      provisionalIncome: Value(provisionalIncome),
      provisionalExpense: Value(provisionalExpense),
      replicaGeneration: Value(replicaGeneration),
    );
  }

  factory BookTotalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookTotalRow(
      ledgerId: serializer.fromJson<String>(json['ledgerId']),
      confirmedIncome: serializer.fromJson<String>(json['confirmedIncome']),
      confirmedExpense: serializer.fromJson<String>(json['confirmedExpense']),
      provisionalIncome: serializer.fromJson<String>(json['provisionalIncome']),
      provisionalExpense: serializer.fromJson<String>(
        json['provisionalExpense'],
      ),
      replicaGeneration: serializer.fromJson<int>(json['replicaGeneration']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ledgerId': serializer.toJson<String>(ledgerId),
      'confirmedIncome': serializer.toJson<String>(confirmedIncome),
      'confirmedExpense': serializer.toJson<String>(confirmedExpense),
      'provisionalIncome': serializer.toJson<String>(provisionalIncome),
      'provisionalExpense': serializer.toJson<String>(provisionalExpense),
      'replicaGeneration': serializer.toJson<int>(replicaGeneration),
    };
  }

  BookTotalRow copyWith({
    String? ledgerId,
    String? confirmedIncome,
    String? confirmedExpense,
    String? provisionalIncome,
    String? provisionalExpense,
    int? replicaGeneration,
  }) => BookTotalRow(
    ledgerId: ledgerId ?? this.ledgerId,
    confirmedIncome: confirmedIncome ?? this.confirmedIncome,
    confirmedExpense: confirmedExpense ?? this.confirmedExpense,
    provisionalIncome: provisionalIncome ?? this.provisionalIncome,
    provisionalExpense: provisionalExpense ?? this.provisionalExpense,
    replicaGeneration: replicaGeneration ?? this.replicaGeneration,
  );
  BookTotalRow copyWithCompanion(BookTotalsCompanion data) {
    return BookTotalRow(
      ledgerId: data.ledgerId.present ? data.ledgerId.value : this.ledgerId,
      confirmedIncome: data.confirmedIncome.present
          ? data.confirmedIncome.value
          : this.confirmedIncome,
      confirmedExpense: data.confirmedExpense.present
          ? data.confirmedExpense.value
          : this.confirmedExpense,
      provisionalIncome: data.provisionalIncome.present
          ? data.provisionalIncome.value
          : this.provisionalIncome,
      provisionalExpense: data.provisionalExpense.present
          ? data.provisionalExpense.value
          : this.provisionalExpense,
      replicaGeneration: data.replicaGeneration.present
          ? data.replicaGeneration.value
          : this.replicaGeneration,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookTotalRow(')
          ..write('ledgerId: $ledgerId, ')
          ..write('confirmedIncome: $confirmedIncome, ')
          ..write('confirmedExpense: $confirmedExpense, ')
          ..write('provisionalIncome: $provisionalIncome, ')
          ..write('provisionalExpense: $provisionalExpense, ')
          ..write('replicaGeneration: $replicaGeneration')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    ledgerId,
    confirmedIncome,
    confirmedExpense,
    provisionalIncome,
    provisionalExpense,
    replicaGeneration,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookTotalRow &&
          other.ledgerId == this.ledgerId &&
          other.confirmedIncome == this.confirmedIncome &&
          other.confirmedExpense == this.confirmedExpense &&
          other.provisionalIncome == this.provisionalIncome &&
          other.provisionalExpense == this.provisionalExpense &&
          other.replicaGeneration == this.replicaGeneration);
}

class BookTotalsCompanion extends UpdateCompanion<BookTotalRow> {
  final Value<String> ledgerId;
  final Value<String> confirmedIncome;
  final Value<String> confirmedExpense;
  final Value<String> provisionalIncome;
  final Value<String> provisionalExpense;
  final Value<int> replicaGeneration;
  final Value<int> rowid;
  const BookTotalsCompanion({
    this.ledgerId = const Value.absent(),
    this.confirmedIncome = const Value.absent(),
    this.confirmedExpense = const Value.absent(),
    this.provisionalIncome = const Value.absent(),
    this.provisionalExpense = const Value.absent(),
    this.replicaGeneration = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookTotalsCompanion.insert({
    required String ledgerId,
    this.confirmedIncome = const Value.absent(),
    this.confirmedExpense = const Value.absent(),
    this.provisionalIncome = const Value.absent(),
    this.provisionalExpense = const Value.absent(),
    this.replicaGeneration = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ledgerId = Value(ledgerId);
  static Insertable<BookTotalRow> custom({
    Expression<String>? ledgerId,
    Expression<String>? confirmedIncome,
    Expression<String>? confirmedExpense,
    Expression<String>? provisionalIncome,
    Expression<String>? provisionalExpense,
    Expression<int>? replicaGeneration,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ledgerId != null) 'ledger_id': ledgerId,
      if (confirmedIncome != null) 'confirmed_income': confirmedIncome,
      if (confirmedExpense != null) 'confirmed_expense': confirmedExpense,
      if (provisionalIncome != null) 'provisional_income': provisionalIncome,
      if (provisionalExpense != null) 'provisional_expense': provisionalExpense,
      if (replicaGeneration != null) 'replica_generation': replicaGeneration,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookTotalsCompanion copyWith({
    Value<String>? ledgerId,
    Value<String>? confirmedIncome,
    Value<String>? confirmedExpense,
    Value<String>? provisionalIncome,
    Value<String>? provisionalExpense,
    Value<int>? replicaGeneration,
    Value<int>? rowid,
  }) {
    return BookTotalsCompanion(
      ledgerId: ledgerId ?? this.ledgerId,
      confirmedIncome: confirmedIncome ?? this.confirmedIncome,
      confirmedExpense: confirmedExpense ?? this.confirmedExpense,
      provisionalIncome: provisionalIncome ?? this.provisionalIncome,
      provisionalExpense: provisionalExpense ?? this.provisionalExpense,
      replicaGeneration: replicaGeneration ?? this.replicaGeneration,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ledgerId.present) {
      map['ledger_id'] = Variable<String>(ledgerId.value);
    }
    if (confirmedIncome.present) {
      map['confirmed_income'] = Variable<String>(confirmedIncome.value);
    }
    if (confirmedExpense.present) {
      map['confirmed_expense'] = Variable<String>(confirmedExpense.value);
    }
    if (provisionalIncome.present) {
      map['provisional_income'] = Variable<String>(provisionalIncome.value);
    }
    if (provisionalExpense.present) {
      map['provisional_expense'] = Variable<String>(provisionalExpense.value);
    }
    if (replicaGeneration.present) {
      map['replica_generation'] = Variable<int>(replicaGeneration.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookTotalsCompanion(')
          ..write('ledgerId: $ledgerId, ')
          ..write('confirmedIncome: $confirmedIncome, ')
          ..write('confirmedExpense: $confirmedExpense, ')
          ..write('provisionalIncome: $provisionalIncome, ')
          ..write('provisionalExpense: $provisionalExpense, ')
          ..write('replicaGeneration: $replicaGeneration, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavedCategoriesTable extends SavedCategories
    with TableInfo<$SavedCategoriesTable, SavedCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _ledgerIdMeta = const VerificationMeta(
    'ledgerId',
  );
  @override
  late final GeneratedColumn<String> ledgerId = GeneratedColumn<String>(
    'ledger_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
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
  static const VerificationMeta _upperMeta = const VerificationMeta('upper');
  @override
  late final GeneratedColumn<String> upper = GeneratedColumn<String>(
    'upper',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _signMeta = const VerificationMeta('sign');
  @override
  late final GeneratedColumn<String> sign = GeneratedColumn<String>(
    'sign',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _toneMeta = const VerificationMeta('tone');
  @override
  late final GeneratedColumn<int> tone = GeneratedColumn<int>(
    'tone',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _limitMinorMeta = const VerificationMeta(
    'limitMinor',
  );
  @override
  late final GeneratedColumn<int> limitMinor = GeneratedColumn<int>(
    'limit_minor',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hiddenMeta = const VerificationMeta('hidden');
  @override
  late final GeneratedColumn<bool> hidden = GeneratedColumn<bool>(
    'hidden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("hidden" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    ledgerId,
    key,
    name,
    upper,
    sign,
    tone,
    limitMinor,
    hidden,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedCategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ledger_id')) {
      context.handle(
        _ledgerIdMeta,
        ledgerId.isAcceptableOrUnknown(data['ledger_id']!, _ledgerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ledgerIdMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('upper')) {
      context.handle(
        _upperMeta,
        upper.isAcceptableOrUnknown(data['upper']!, _upperMeta),
      );
    }
    if (data.containsKey('sign')) {
      context.handle(
        _signMeta,
        sign.isAcceptableOrUnknown(data['sign']!, _signMeta),
      );
    }
    if (data.containsKey('tone')) {
      context.handle(
        _toneMeta,
        tone.isAcceptableOrUnknown(data['tone']!, _toneMeta),
      );
    } else if (isInserting) {
      context.missing(_toneMeta);
    }
    if (data.containsKey('limit_minor')) {
      context.handle(
        _limitMinorMeta,
        limitMinor.isAcceptableOrUnknown(data['limit_minor']!, _limitMinorMeta),
      );
    }
    if (data.containsKey('hidden')) {
      context.handle(
        _hiddenMeta,
        hidden.isAcceptableOrUnknown(data['hidden']!, _hiddenMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ledgerId, key};
  @override
  SavedCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedCategoryRow(
      ledgerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      upper: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upper'],
      ),
      sign: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sign'],
      ),
      tone: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tone'],
      )!,
      limitMinor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}limit_minor'],
      ),
      hidden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hidden'],
      )!,
    );
  }

  @override
  $SavedCategoriesTable createAlias(String alias) {
    return $SavedCategoriesTable(attachedDatabase, alias);
  }
}

class SavedCategoryRow extends DataClass
    implements Insertable<SavedCategoryRow> {
  final String ledgerId;

  /// The name in small letters, so that the same one is never there twice.
  final String key;
  final String name;
  final String? upper;
  final String? sign;
  final int tone;
  final int? limitMinor;

  /// Removed from the lists, though entries may still use it.
  final bool hidden;
  const SavedCategoryRow({
    required this.ledgerId,
    required this.key,
    required this.name,
    this.upper,
    this.sign,
    required this.tone,
    this.limitMinor,
    required this.hidden,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ledger_id'] = Variable<String>(ledgerId);
    map['key'] = Variable<String>(key);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || upper != null) {
      map['upper'] = Variable<String>(upper);
    }
    if (!nullToAbsent || sign != null) {
      map['sign'] = Variable<String>(sign);
    }
    map['tone'] = Variable<int>(tone);
    if (!nullToAbsent || limitMinor != null) {
      map['limit_minor'] = Variable<int>(limitMinor);
    }
    map['hidden'] = Variable<bool>(hidden);
    return map;
  }

  SavedCategoriesCompanion toCompanion(bool nullToAbsent) {
    return SavedCategoriesCompanion(
      ledgerId: Value(ledgerId),
      key: Value(key),
      name: Value(name),
      upper: upper == null && nullToAbsent
          ? const Value.absent()
          : Value(upper),
      sign: sign == null && nullToAbsent ? const Value.absent() : Value(sign),
      tone: Value(tone),
      limitMinor: limitMinor == null && nullToAbsent
          ? const Value.absent()
          : Value(limitMinor),
      hidden: Value(hidden),
    );
  }

  factory SavedCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedCategoryRow(
      ledgerId: serializer.fromJson<String>(json['ledgerId']),
      key: serializer.fromJson<String>(json['key']),
      name: serializer.fromJson<String>(json['name']),
      upper: serializer.fromJson<String?>(json['upper']),
      sign: serializer.fromJson<String?>(json['sign']),
      tone: serializer.fromJson<int>(json['tone']),
      limitMinor: serializer.fromJson<int?>(json['limitMinor']),
      hidden: serializer.fromJson<bool>(json['hidden']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ledgerId': serializer.toJson<String>(ledgerId),
      'key': serializer.toJson<String>(key),
      'name': serializer.toJson<String>(name),
      'upper': serializer.toJson<String?>(upper),
      'sign': serializer.toJson<String?>(sign),
      'tone': serializer.toJson<int>(tone),
      'limitMinor': serializer.toJson<int?>(limitMinor),
      'hidden': serializer.toJson<bool>(hidden),
    };
  }

  SavedCategoryRow copyWith({
    String? ledgerId,
    String? key,
    String? name,
    Value<String?> upper = const Value.absent(),
    Value<String?> sign = const Value.absent(),
    int? tone,
    Value<int?> limitMinor = const Value.absent(),
    bool? hidden,
  }) => SavedCategoryRow(
    ledgerId: ledgerId ?? this.ledgerId,
    key: key ?? this.key,
    name: name ?? this.name,
    upper: upper.present ? upper.value : this.upper,
    sign: sign.present ? sign.value : this.sign,
    tone: tone ?? this.tone,
    limitMinor: limitMinor.present ? limitMinor.value : this.limitMinor,
    hidden: hidden ?? this.hidden,
  );
  SavedCategoryRow copyWithCompanion(SavedCategoriesCompanion data) {
    return SavedCategoryRow(
      ledgerId: data.ledgerId.present ? data.ledgerId.value : this.ledgerId,
      key: data.key.present ? data.key.value : this.key,
      name: data.name.present ? data.name.value : this.name,
      upper: data.upper.present ? data.upper.value : this.upper,
      sign: data.sign.present ? data.sign.value : this.sign,
      tone: data.tone.present ? data.tone.value : this.tone,
      limitMinor: data.limitMinor.present
          ? data.limitMinor.value
          : this.limitMinor,
      hidden: data.hidden.present ? data.hidden.value : this.hidden,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedCategoryRow(')
          ..write('ledgerId: $ledgerId, ')
          ..write('key: $key, ')
          ..write('name: $name, ')
          ..write('upper: $upper, ')
          ..write('sign: $sign, ')
          ..write('tone: $tone, ')
          ..write('limitMinor: $limitMinor, ')
          ..write('hidden: $hidden')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(ledgerId, key, name, upper, sign, tone, limitMinor, hidden);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedCategoryRow &&
          other.ledgerId == this.ledgerId &&
          other.key == this.key &&
          other.name == this.name &&
          other.upper == this.upper &&
          other.sign == this.sign &&
          other.tone == this.tone &&
          other.limitMinor == this.limitMinor &&
          other.hidden == this.hidden);
}

class SavedCategoriesCompanion extends UpdateCompanion<SavedCategoryRow> {
  final Value<String> ledgerId;
  final Value<String> key;
  final Value<String> name;
  final Value<String?> upper;
  final Value<String?> sign;
  final Value<int> tone;
  final Value<int?> limitMinor;
  final Value<bool> hidden;
  final Value<int> rowid;
  const SavedCategoriesCompanion({
    this.ledgerId = const Value.absent(),
    this.key = const Value.absent(),
    this.name = const Value.absent(),
    this.upper = const Value.absent(),
    this.sign = const Value.absent(),
    this.tone = const Value.absent(),
    this.limitMinor = const Value.absent(),
    this.hidden = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedCategoriesCompanion.insert({
    required String ledgerId,
    required String key,
    required String name,
    this.upper = const Value.absent(),
    this.sign = const Value.absent(),
    required int tone,
    this.limitMinor = const Value.absent(),
    this.hidden = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : ledgerId = Value(ledgerId),
       key = Value(key),
       name = Value(name),
       tone = Value(tone);
  static Insertable<SavedCategoryRow> custom({
    Expression<String>? ledgerId,
    Expression<String>? key,
    Expression<String>? name,
    Expression<String>? upper,
    Expression<String>? sign,
    Expression<int>? tone,
    Expression<int>? limitMinor,
    Expression<bool>? hidden,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ledgerId != null) 'ledger_id': ledgerId,
      if (key != null) 'key': key,
      if (name != null) 'name': name,
      if (upper != null) 'upper': upper,
      if (sign != null) 'sign': sign,
      if (tone != null) 'tone': tone,
      if (limitMinor != null) 'limit_minor': limitMinor,
      if (hidden != null) 'hidden': hidden,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedCategoriesCompanion copyWith({
    Value<String>? ledgerId,
    Value<String>? key,
    Value<String>? name,
    Value<String?>? upper,
    Value<String?>? sign,
    Value<int>? tone,
    Value<int?>? limitMinor,
    Value<bool>? hidden,
    Value<int>? rowid,
  }) {
    return SavedCategoriesCompanion(
      ledgerId: ledgerId ?? this.ledgerId,
      key: key ?? this.key,
      name: name ?? this.name,
      upper: upper ?? this.upper,
      sign: sign ?? this.sign,
      tone: tone ?? this.tone,
      limitMinor: limitMinor ?? this.limitMinor,
      hidden: hidden ?? this.hidden,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ledgerId.present) {
      map['ledger_id'] = Variable<String>(ledgerId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (upper.present) {
      map['upper'] = Variable<String>(upper.value);
    }
    if (sign.present) {
      map['sign'] = Variable<String>(sign.value);
    }
    if (tone.present) {
      map['tone'] = Variable<int>(tone.value);
    }
    if (limitMinor.present) {
      map['limit_minor'] = Variable<int>(limitMinor.value);
    }
    if (hidden.present) {
      map['hidden'] = Variable<bool>(hidden.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedCategoriesCompanion(')
          ..write('ledgerId: $ledgerId, ')
          ..write('key: $key, ')
          ..write('name: $name, ')
          ..write('upper: $upper, ')
          ..write('sign: $sign, ')
          ..write('tone: $tone, ')
          ..write('limitMinor: $limitMinor, ')
          ..write('hidden: $hidden, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $BooksTable books = $BooksTable(this);
  late final $AcceptedEventsTable acceptedEvents = $AcceptedEventsTable(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $EntryViewsTable entryViews = $EntryViewsTable(this);
  late final $BookTotalsTable bookTotals = $BookTotalsTable(this);
  late final $SavedCategoriesTable savedCategories = $SavedCategoriesTable(
    this,
  );
  late final Index acceptedEventsByEntry = Index(
    'accepted_events_by_entry',
    'CREATE INDEX accepted_events_by_entry ON accepted_events (ledger_id, entry_id)',
  );
  late final Index outboxByState = Index(
    'outbox_by_state',
    'CREATE INDEX outbox_by_state ON outbox (state, sequence)',
  );
  late final Index entryViewsByTime = Index(
    'entry_views_by_time',
    'CREATE INDEX entry_views_by_time ON entry_views (ledger_id, occurred_at_micros, entry_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    books,
    acceptedEvents,
    outbox,
    entryViews,
    bookTotals,
    savedCategories,
    acceptedEventsByEntry,
    outboxByState,
    entryViewsByTime,
  ];
}

typedef $$BooksTableCreateCompanionBuilder = BooksCompanion Function({
  required String ledgerId,
  required String kind,
  required String name,
  required String ownerUid,
  required String role,
  required bool active,
  Value<bool> archived,
  Value<bool> downloadComplete,
  Value<bool> needsRepair,
  Value<int?> lastServerSyncMicros,
  Value<String?> scene,
  Value<Uint8List?> photo,
  Value<bool> withPlace,
  Value<String?> categoryOrder,
  Value<String?> settingsBase,
  Value<int> rowid,
});
typedef $$BooksTableUpdateCompanionBuilder = BooksCompanion Function({
  Value<String> ledgerId,
  Value<String> kind,
  Value<String> name,
  Value<String> ownerUid,
  Value<String> role,
  Value<bool> active,
  Value<bool> archived,
  Value<bool> downloadComplete,
  Value<bool> needsRepair,
  Value<int?> lastServerSyncMicros,
  Value<String?> scene,
  Value<Uint8List?> photo,
  Value<bool> withPlace,
  Value<String?> categoryOrder,
  Value<String?> settingsBase,
  Value<int> rowid,
});

class $$BooksTableFilterComposer extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get downloadComplete => $composableBuilder(
    column: $table.downloadComplete,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get needsRepair => $composableBuilder(
    column: $table.needsRepair,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastServerSyncMicros => $composableBuilder(
    column: $table.lastServerSyncMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scene => $composableBuilder(
    column: $table.scene,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get photo => $composableBuilder(
    column: $table.photo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get withPlace => $composableBuilder(
    column: $table.withPlace,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryOrder => $composableBuilder(
    column: $table.categoryOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settingsBase => $composableBuilder(
    column: $table.settingsBase,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BooksTableOrderingComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUid => $composableBuilder(
    column: $table.ownerUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get downloadComplete => $composableBuilder(
    column: $table.downloadComplete,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get needsRepair => $composableBuilder(
    column: $table.needsRepair,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastServerSyncMicros => $composableBuilder(
    column: $table.lastServerSyncMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scene => $composableBuilder(
    column: $table.scene,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get photo => $composableBuilder(
    column: $table.photo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get withPlace => $composableBuilder(
    column: $table.withPlace,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryOrder => $composableBuilder(
    column: $table.categoryOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settingsBase => $composableBuilder(
    column: $table.settingsBase,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ledgerId =>
      $composableBuilder(column: $table.ledgerId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get ownerUid =>
      $composableBuilder(column: $table.ownerUid, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<bool> get downloadComplete => $composableBuilder(
    column: $table.downloadComplete,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get needsRepair => $composableBuilder(
    column: $table.needsRepair,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastServerSyncMicros => $composableBuilder(
    column: $table.lastServerSyncMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scene =>
      $composableBuilder(column: $table.scene, builder: (column) => column);

  GeneratedColumn<Uint8List> get photo =>
      $composableBuilder(column: $table.photo, builder: (column) => column);

  GeneratedColumn<bool> get withPlace =>
      $composableBuilder(column: $table.withPlace, builder: (column) => column);

  GeneratedColumn<String> get categoryOrder => $composableBuilder(
    column: $table.categoryOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get settingsBase => $composableBuilder(
    column: $table.settingsBase,
    builder: (column) => column,
  );
}

class $$BooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BooksTable,
          BookRow,
          $$BooksTableFilterComposer,
          $$BooksTableOrderingComposer,
          $$BooksTableAnnotationComposer,
          $$BooksTableCreateCompanionBuilder,
          $$BooksTableUpdateCompanionBuilder,
          (BookRow, BaseReferences<_$AppDatabase, $BooksTable, BookRow>),
          BookRow,
          PrefetchHooks Function()
        > {
  $$BooksTableTableManager(_$AppDatabase db, $BooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ledgerId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> ownerUid = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<bool> downloadComplete = const Value.absent(),
                Value<bool> needsRepair = const Value.absent(),
                Value<int?> lastServerSyncMicros = const Value.absent(),
                Value<String?> scene = const Value.absent(),
                Value<Uint8List?> photo = const Value.absent(),
                Value<bool> withPlace = const Value.absent(),
                Value<String?> categoryOrder = const Value.absent(),
                Value<String?> settingsBase = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion(
                ledgerId: ledgerId,
                kind: kind,
                name: name,
                ownerUid: ownerUid,
                role: role,
                active: active,
                archived: archived,
                downloadComplete: downloadComplete,
                needsRepair: needsRepair,
                lastServerSyncMicros: lastServerSyncMicros,
                scene: scene,
                photo: photo,
                withPlace: withPlace,
                categoryOrder: categoryOrder,
                settingsBase: settingsBase,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ledgerId,
                required String kind,
                required String name,
                required String ownerUid,
                required String role,
                required bool active,
                Value<bool> archived = const Value.absent(),
                Value<bool> downloadComplete = const Value.absent(),
                Value<bool> needsRepair = const Value.absent(),
                Value<int?> lastServerSyncMicros = const Value.absent(),
                Value<String?> scene = const Value.absent(),
                Value<Uint8List?> photo = const Value.absent(),
                Value<bool> withPlace = const Value.absent(),
                Value<String?> categoryOrder = const Value.absent(),
                Value<String?> settingsBase = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion.insert(
                ledgerId: ledgerId,
                kind: kind,
                name: name,
                ownerUid: ownerUid,
                role: role,
                active: active,
                archived: archived,
                downloadComplete: downloadComplete,
                needsRepair: needsRepair,
                lastServerSyncMicros: lastServerSyncMicros,
                scene: scene,
                photo: photo,
                withPlace: withPlace,
                categoryOrder: categoryOrder,
                settingsBase: settingsBase,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BooksTable, BookRow>(table),
                  BaseReferences<_$AppDatabase, $BooksTable, BookRow>(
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

typedef $$BooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BooksTable,
      BookRow,
      $$BooksTableFilterComposer,
      $$BooksTableOrderingComposer,
      $$BooksTableAnnotationComposer,
      $$BooksTableCreateCompanionBuilder,
      $$BooksTableUpdateCompanionBuilder,
      (BookRow, BaseReferences<_$AppDatabase, $BooksTable, BookRow>),
      BookRow,
      PrefetchHooks Function()
    >;
typedef $$AcceptedEventsTableCreateCompanionBuilder =
    AcceptedEventsCompanion Function({
      required String ledgerId,
      required String opId,
      required String entryId,
      required String payload,
      required int updatedAtSeconds,
      required int updatedAtNanos,
      Value<int> rowid,
    });
typedef $$AcceptedEventsTableUpdateCompanionBuilder =
    AcceptedEventsCompanion Function({
      Value<String> ledgerId,
      Value<String> opId,
      Value<String> entryId,
      Value<String> payload,
      Value<int> updatedAtSeconds,
      Value<int> updatedAtNanos,
      Value<int> rowid,
    });

class $$AcceptedEventsTableFilterComposer
    extends Composer<_$AppDatabase, $AcceptedEventsTable> {
  $$AcceptedEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtSeconds => $composableBuilder(
    column: $table.updatedAtSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtNanos => $composableBuilder(
    column: $table.updatedAtNanos,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AcceptedEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $AcceptedEventsTable> {
  $$AcceptedEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtSeconds => $composableBuilder(
    column: $table.updatedAtSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtNanos => $composableBuilder(
    column: $table.updatedAtNanos,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AcceptedEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AcceptedEventsTable> {
  $$AcceptedEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ledgerId =>
      $composableBuilder(column: $table.ledgerId, builder: (column) => column);

  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get updatedAtSeconds => $composableBuilder(
    column: $table.updatedAtSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtNanos => $composableBuilder(
    column: $table.updatedAtNanos,
    builder: (column) => column,
  );
}

class $$AcceptedEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AcceptedEventsTable,
          AcceptedEventRow,
          $$AcceptedEventsTableFilterComposer,
          $$AcceptedEventsTableOrderingComposer,
          $$AcceptedEventsTableAnnotationComposer,
          $$AcceptedEventsTableCreateCompanionBuilder,
          $$AcceptedEventsTableUpdateCompanionBuilder,
          (
            AcceptedEventRow,
            BaseReferences<
              _$AppDatabase,
              $AcceptedEventsTable,
              AcceptedEventRow
            >,
          ),
          AcceptedEventRow,
          PrefetchHooks Function()
        > {
  $$AcceptedEventsTableTableManager(
    _$AppDatabase db,
    $AcceptedEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AcceptedEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AcceptedEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AcceptedEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ledgerId = const Value.absent(),
                Value<String> opId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> updatedAtSeconds = const Value.absent(),
                Value<int> updatedAtNanos = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AcceptedEventsCompanion(
                ledgerId: ledgerId,
                opId: opId,
                entryId: entryId,
                payload: payload,
                updatedAtSeconds: updatedAtSeconds,
                updatedAtNanos: updatedAtNanos,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ledgerId,
                required String opId,
                required String entryId,
                required String payload,
                required int updatedAtSeconds,
                required int updatedAtNanos,
                Value<int> rowid = const Value.absent(),
              }) => AcceptedEventsCompanion.insert(
                ledgerId: ledgerId,
                opId: opId,
                entryId: entryId,
                payload: payload,
                updatedAtSeconds: updatedAtSeconds,
                updatedAtNanos: updatedAtNanos,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AcceptedEventsTable, AcceptedEventRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AcceptedEventsTable,
                    AcceptedEventRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AcceptedEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AcceptedEventsTable,
      AcceptedEventRow,
      $$AcceptedEventsTableFilterComposer,
      $$AcceptedEventsTableOrderingComposer,
      $$AcceptedEventsTableAnnotationComposer,
      $$AcceptedEventsTableCreateCompanionBuilder,
      $$AcceptedEventsTableUpdateCompanionBuilder,
      (
        AcceptedEventRow,
        BaseReferences<_$AppDatabase, $AcceptedEventsTable, AcceptedEventRow>,
      ),
      AcceptedEventRow,
      PrefetchHooks Function()
    >;
typedef $$OutboxTableCreateCompanionBuilder = OutboxCompanion Function({
  Value<int> sequence,
  required String ledgerId,
  required String opId,
  required String entryId,
  required String originalUid,
  required String baseId,
  required String kind,
  required String payload,
  required String state,
  Value<int> attempts,
  Value<int?> nextRetryMicros,
  Value<String?> errorClass,
});
typedef $$OutboxTableUpdateCompanionBuilder = OutboxCompanion Function({
  Value<int> sequence,
  Value<String> ledgerId,
  Value<String> opId,
  Value<String> entryId,
  Value<String> originalUid,
  Value<String> baseId,
  Value<String> kind,
  Value<String> payload,
  Value<String> state,
  Value<int> attempts,
  Value<int?> nextRetryMicros,
  Value<String?> errorClass,
});

class $$OutboxTableFilterComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalUid => $composableBuilder(
    column: $table.originalUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseId => $composableBuilder(
    column: $table.baseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextRetryMicros => $composableBuilder(
    column: $table.nextRetryMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorClass => $composableBuilder(
    column: $table.errorClass,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalUid => $composableBuilder(
    column: $table.originalUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseId => $composableBuilder(
    column: $table.baseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextRetryMicros => $composableBuilder(
    column: $table.nextRetryMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorClass => $composableBuilder(
    column: $table.errorClass,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get ledgerId =>
      $composableBuilder(column: $table.ledgerId, builder: (column) => column);

  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get originalUid => $composableBuilder(
    column: $table.originalUid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get baseId =>
      $composableBuilder(column: $table.baseId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get nextRetryMicros => $composableBuilder(
    column: $table.nextRetryMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorClass => $composableBuilder(
    column: $table.errorClass,
    builder: (column) => column,
  );
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OutboxTable,
          OutboxRow,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (OutboxRow, BaseReferences<_$AppDatabase, $OutboxTable, OutboxRow>),
          OutboxRow,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$AppDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> sequence = const Value.absent(),
                Value<String> ledgerId = const Value.absent(),
                Value<String> opId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> originalUid = const Value.absent(),
                Value<String> baseId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int?> nextRetryMicros = const Value.absent(),
                Value<String?> errorClass = const Value.absent(),
              }) => OutboxCompanion(
                sequence: sequence,
                ledgerId: ledgerId,
                opId: opId,
                entryId: entryId,
                originalUid: originalUid,
                baseId: baseId,
                kind: kind,
                payload: payload,
                state: state,
                attempts: attempts,
                nextRetryMicros: nextRetryMicros,
                errorClass: errorClass,
              ),
          createCompanionCallback:
              ({
                Value<int> sequence = const Value.absent(),
                required String ledgerId,
                required String opId,
                required String entryId,
                required String originalUid,
                required String baseId,
                required String kind,
                required String payload,
                required String state,
                Value<int> attempts = const Value.absent(),
                Value<int?> nextRetryMicros = const Value.absent(),
                Value<String?> errorClass = const Value.absent(),
              }) => OutboxCompanion.insert(
                sequence: sequence,
                ledgerId: ledgerId,
                opId: opId,
                entryId: entryId,
                originalUid: originalUid,
                baseId: baseId,
                kind: kind,
                payload: payload,
                state: state,
                attempts: attempts,
                nextRetryMicros: nextRetryMicros,
                errorClass: errorClass,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTable, OutboxRow>(table),
                  BaseReferences<_$AppDatabase, $OutboxTable, OutboxRow>(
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

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OutboxTable,
      OutboxRow,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxRow, BaseReferences<_$AppDatabase, $OutboxTable, OutboxRow>),
      OutboxRow,
      PrefetchHooks Function()
    >;
typedef $$EntryViewsTableCreateCompanionBuilder = EntryViewsCompanion Function({
  required String ledgerId,
  required String entryId,
  required String direction,
  required int amountMinor,
  required String category,
  required String paymentMode,
  required String note,
  required int occurredAtMicros,
  Value<int?> placeLatE6,
  Value<int?> placeLngE6,
  Value<int?> placeAccuracyM,
  required String winners,
  required String latestBaseId,
  Value<bool> deleted,
  Value<int> pendingCount,
  Value<int> rowid,
});
typedef $$EntryViewsTableUpdateCompanionBuilder = EntryViewsCompanion Function({
  Value<String> ledgerId,
  Value<String> entryId,
  Value<String> direction,
  Value<int> amountMinor,
  Value<String> category,
  Value<String> paymentMode,
  Value<String> note,
  Value<int> occurredAtMicros,
  Value<int?> placeLatE6,
  Value<int?> placeLngE6,
  Value<int?> placeAccuracyM,
  Value<String> winners,
  Value<String> latestBaseId,
  Value<bool> deleted,
  Value<int> pendingCount,
  Value<int> rowid,
});

class $$EntryViewsTableFilterComposer
    extends Composer<_$AppDatabase, $EntryViewsTable> {
  $$EntryViewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paymentMode => $composableBuilder(
    column: $table.paymentMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAtMicros => $composableBuilder(
    column: $table.occurredAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get placeLatE6 => $composableBuilder(
    column: $table.placeLatE6,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get placeLngE6 => $composableBuilder(
    column: $table.placeLngE6,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get placeAccuracyM => $composableBuilder(
    column: $table.placeAccuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get winners => $composableBuilder(
    column: $table.winners,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestBaseId => $composableBuilder(
    column: $table.latestBaseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pendingCount => $composableBuilder(
    column: $table.pendingCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EntryViewsTableOrderingComposer
    extends Composer<_$AppDatabase, $EntryViewsTable> {
  $$EntryViewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paymentMode => $composableBuilder(
    column: $table.paymentMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAtMicros => $composableBuilder(
    column: $table.occurredAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get placeLatE6 => $composableBuilder(
    column: $table.placeLatE6,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get placeLngE6 => $composableBuilder(
    column: $table.placeLngE6,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get placeAccuracyM => $composableBuilder(
    column: $table.placeAccuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get winners => $composableBuilder(
    column: $table.winners,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestBaseId => $composableBuilder(
    column: $table.latestBaseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pendingCount => $composableBuilder(
    column: $table.pendingCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EntryViewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EntryViewsTable> {
  $$EntryViewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ledgerId =>
      $composableBuilder(column: $table.ledgerId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<int> get amountMinor => $composableBuilder(
    column: $table.amountMinor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get paymentMode => $composableBuilder(
    column: $table.paymentMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get occurredAtMicros => $composableBuilder(
    column: $table.occurredAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get placeLatE6 => $composableBuilder(
    column: $table.placeLatE6,
    builder: (column) => column,
  );

  GeneratedColumn<int> get placeLngE6 => $composableBuilder(
    column: $table.placeLngE6,
    builder: (column) => column,
  );

  GeneratedColumn<int> get placeAccuracyM => $composableBuilder(
    column: $table.placeAccuracyM,
    builder: (column) => column,
  );

  GeneratedColumn<String> get winners =>
      $composableBuilder(column: $table.winners, builder: (column) => column);

  GeneratedColumn<String> get latestBaseId => $composableBuilder(
    column: $table.latestBaseId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get pendingCount => $composableBuilder(
    column: $table.pendingCount,
    builder: (column) => column,
  );
}

class $$EntryViewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EntryViewsTable,
          EntryViewRow,
          $$EntryViewsTableFilterComposer,
          $$EntryViewsTableOrderingComposer,
          $$EntryViewsTableAnnotationComposer,
          $$EntryViewsTableCreateCompanionBuilder,
          $$EntryViewsTableUpdateCompanionBuilder,
          (
            EntryViewRow,
            BaseReferences<_$AppDatabase, $EntryViewsTable, EntryViewRow>,
          ),
          EntryViewRow,
          PrefetchHooks Function()
        > {
  $$EntryViewsTableTableManager(_$AppDatabase db, $EntryViewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EntryViewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EntryViewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntryViewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ledgerId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> direction = const Value.absent(),
                Value<int> amountMinor = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> paymentMode = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> occurredAtMicros = const Value.absent(),
                Value<int?> placeLatE6 = const Value.absent(),
                Value<int?> placeLngE6 = const Value.absent(),
                Value<int?> placeAccuracyM = const Value.absent(),
                Value<String> winners = const Value.absent(),
                Value<String> latestBaseId = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> pendingCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntryViewsCompanion(
                ledgerId: ledgerId,
                entryId: entryId,
                direction: direction,
                amountMinor: amountMinor,
                category: category,
                paymentMode: paymentMode,
                note: note,
                occurredAtMicros: occurredAtMicros,
                placeLatE6: placeLatE6,
                placeLngE6: placeLngE6,
                placeAccuracyM: placeAccuracyM,
                winners: winners,
                latestBaseId: latestBaseId,
                deleted: deleted,
                pendingCount: pendingCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ledgerId,
                required String entryId,
                required String direction,
                required int amountMinor,
                required String category,
                required String paymentMode,
                required String note,
                required int occurredAtMicros,
                Value<int?> placeLatE6 = const Value.absent(),
                Value<int?> placeLngE6 = const Value.absent(),
                Value<int?> placeAccuracyM = const Value.absent(),
                required String winners,
                required String latestBaseId,
                Value<bool> deleted = const Value.absent(),
                Value<int> pendingCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EntryViewsCompanion.insert(
                ledgerId: ledgerId,
                entryId: entryId,
                direction: direction,
                amountMinor: amountMinor,
                category: category,
                paymentMode: paymentMode,
                note: note,
                occurredAtMicros: occurredAtMicros,
                placeLatE6: placeLatE6,
                placeLngE6: placeLngE6,
                placeAccuracyM: placeAccuracyM,
                winners: winners,
                latestBaseId: latestBaseId,
                deleted: deleted,
                pendingCount: pendingCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EntryViewsTable, EntryViewRow>(table),
                  BaseReferences<_$AppDatabase, $EntryViewsTable, EntryViewRow>(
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

typedef $$EntryViewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EntryViewsTable,
      EntryViewRow,
      $$EntryViewsTableFilterComposer,
      $$EntryViewsTableOrderingComposer,
      $$EntryViewsTableAnnotationComposer,
      $$EntryViewsTableCreateCompanionBuilder,
      $$EntryViewsTableUpdateCompanionBuilder,
      (
        EntryViewRow,
        BaseReferences<_$AppDatabase, $EntryViewsTable, EntryViewRow>,
      ),
      EntryViewRow,
      PrefetchHooks Function()
    >;
typedef $$BookTotalsTableCreateCompanionBuilder = BookTotalsCompanion Function({
  required String ledgerId,
  Value<String> confirmedIncome,
  Value<String> confirmedExpense,
  Value<String> provisionalIncome,
  Value<String> provisionalExpense,
  Value<int> replicaGeneration,
  Value<int> rowid,
});
typedef $$BookTotalsTableUpdateCompanionBuilder = BookTotalsCompanion Function({
  Value<String> ledgerId,
  Value<String> confirmedIncome,
  Value<String> confirmedExpense,
  Value<String> provisionalIncome,
  Value<String> provisionalExpense,
  Value<int> replicaGeneration,
  Value<int> rowid,
});

class $$BookTotalsTableFilterComposer
    extends Composer<_$AppDatabase, $BookTotalsTable> {
  $$BookTotalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get confirmedIncome => $composableBuilder(
    column: $table.confirmedIncome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get confirmedExpense => $composableBuilder(
    column: $table.confirmedExpense,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get provisionalIncome => $composableBuilder(
    column: $table.provisionalIncome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get provisionalExpense => $composableBuilder(
    column: $table.provisionalExpense,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get replicaGeneration => $composableBuilder(
    column: $table.replicaGeneration,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookTotalsTableOrderingComposer
    extends Composer<_$AppDatabase, $BookTotalsTable> {
  $$BookTotalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get confirmedIncome => $composableBuilder(
    column: $table.confirmedIncome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get confirmedExpense => $composableBuilder(
    column: $table.confirmedExpense,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get provisionalIncome => $composableBuilder(
    column: $table.provisionalIncome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get provisionalExpense => $composableBuilder(
    column: $table.provisionalExpense,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get replicaGeneration => $composableBuilder(
    column: $table.replicaGeneration,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookTotalsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookTotalsTable> {
  $$BookTotalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ledgerId =>
      $composableBuilder(column: $table.ledgerId, builder: (column) => column);

  GeneratedColumn<String> get confirmedIncome => $composableBuilder(
    column: $table.confirmedIncome,
    builder: (column) => column,
  );

  GeneratedColumn<String> get confirmedExpense => $composableBuilder(
    column: $table.confirmedExpense,
    builder: (column) => column,
  );

  GeneratedColumn<String> get provisionalIncome => $composableBuilder(
    column: $table.provisionalIncome,
    builder: (column) => column,
  );

  GeneratedColumn<String> get provisionalExpense => $composableBuilder(
    column: $table.provisionalExpense,
    builder: (column) => column,
  );

  GeneratedColumn<int> get replicaGeneration => $composableBuilder(
    column: $table.replicaGeneration,
    builder: (column) => column,
  );
}

class $$BookTotalsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookTotalsTable,
          BookTotalRow,
          $$BookTotalsTableFilterComposer,
          $$BookTotalsTableOrderingComposer,
          $$BookTotalsTableAnnotationComposer,
          $$BookTotalsTableCreateCompanionBuilder,
          $$BookTotalsTableUpdateCompanionBuilder,
          (
            BookTotalRow,
            BaseReferences<_$AppDatabase, $BookTotalsTable, BookTotalRow>,
          ),
          BookTotalRow,
          PrefetchHooks Function()
        > {
  $$BookTotalsTableTableManager(_$AppDatabase db, $BookTotalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookTotalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookTotalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookTotalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ledgerId = const Value.absent(),
                Value<String> confirmedIncome = const Value.absent(),
                Value<String> confirmedExpense = const Value.absent(),
                Value<String> provisionalIncome = const Value.absent(),
                Value<String> provisionalExpense = const Value.absent(),
                Value<int> replicaGeneration = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookTotalsCompanion(
                ledgerId: ledgerId,
                confirmedIncome: confirmedIncome,
                confirmedExpense: confirmedExpense,
                provisionalIncome: provisionalIncome,
                provisionalExpense: provisionalExpense,
                replicaGeneration: replicaGeneration,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ledgerId,
                Value<String> confirmedIncome = const Value.absent(),
                Value<String> confirmedExpense = const Value.absent(),
                Value<String> provisionalIncome = const Value.absent(),
                Value<String> provisionalExpense = const Value.absent(),
                Value<int> replicaGeneration = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookTotalsCompanion.insert(
                ledgerId: ledgerId,
                confirmedIncome: confirmedIncome,
                confirmedExpense: confirmedExpense,
                provisionalIncome: provisionalIncome,
                provisionalExpense: provisionalExpense,
                replicaGeneration: replicaGeneration,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookTotalsTable, BookTotalRow>(table),
                  BaseReferences<_$AppDatabase, $BookTotalsTable, BookTotalRow>(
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

typedef $$BookTotalsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookTotalsTable,
      BookTotalRow,
      $$BookTotalsTableFilterComposer,
      $$BookTotalsTableOrderingComposer,
      $$BookTotalsTableAnnotationComposer,
      $$BookTotalsTableCreateCompanionBuilder,
      $$BookTotalsTableUpdateCompanionBuilder,
      (
        BookTotalRow,
        BaseReferences<_$AppDatabase, $BookTotalsTable, BookTotalRow>,
      ),
      BookTotalRow,
      PrefetchHooks Function()
    >;
typedef $$SavedCategoriesTableCreateCompanionBuilder =
    SavedCategoriesCompanion Function({
      required String ledgerId,
      required String key,
      required String name,
      Value<String?> upper,
      Value<String?> sign,
      required int tone,
      Value<int?> limitMinor,
      Value<bool> hidden,
      Value<int> rowid,
    });
typedef $$SavedCategoriesTableUpdateCompanionBuilder =
    SavedCategoriesCompanion Function({
      Value<String> ledgerId,
      Value<String> key,
      Value<String> name,
      Value<String?> upper,
      Value<String?> sign,
      Value<int> tone,
      Value<int?> limitMinor,
      Value<bool> hidden,
      Value<int> rowid,
    });

class $$SavedCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $SavedCategoriesTable> {
  $$SavedCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get upper => $composableBuilder(
    column: $table.upper,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sign => $composableBuilder(
    column: $table.sign,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tone => $composableBuilder(
    column: $table.tone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hidden => $composableBuilder(
    column: $table.hidden,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SavedCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SavedCategoriesTable> {
  $$SavedCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ledgerId => $composableBuilder(
    column: $table.ledgerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get upper => $composableBuilder(
    column: $table.upper,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sign => $composableBuilder(
    column: $table.sign,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tone => $composableBuilder(
    column: $table.tone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hidden => $composableBuilder(
    column: $table.hidden,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavedCategoriesTable> {
  $$SavedCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ledgerId =>
      $composableBuilder(column: $table.ledgerId, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get upper =>
      $composableBuilder(column: $table.upper, builder: (column) => column);

  GeneratedColumn<String> get sign =>
      $composableBuilder(column: $table.sign, builder: (column) => column);

  GeneratedColumn<int> get tone =>
      $composableBuilder(column: $table.tone, builder: (column) => column);

  GeneratedColumn<int> get limitMinor => $composableBuilder(
    column: $table.limitMinor,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hidden =>
      $composableBuilder(column: $table.hidden, builder: (column) => column);
}

class $$SavedCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavedCategoriesTable,
          SavedCategoryRow,
          $$SavedCategoriesTableFilterComposer,
          $$SavedCategoriesTableOrderingComposer,
          $$SavedCategoriesTableAnnotationComposer,
          $$SavedCategoriesTableCreateCompanionBuilder,
          $$SavedCategoriesTableUpdateCompanionBuilder,
          (
            SavedCategoryRow,
            BaseReferences<
              _$AppDatabase,
              $SavedCategoriesTable,
              SavedCategoryRow
            >,
          ),
          SavedCategoryRow,
          PrefetchHooks Function()
        > {
  $$SavedCategoriesTableTableManager(
    _$AppDatabase db,
    $SavedCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> ledgerId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> upper = const Value.absent(),
                Value<String?> sign = const Value.absent(),
                Value<int> tone = const Value.absent(),
                Value<int?> limitMinor = const Value.absent(),
                Value<bool> hidden = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedCategoriesCompanion(
                ledgerId: ledgerId,
                key: key,
                name: name,
                upper: upper,
                sign: sign,
                tone: tone,
                limitMinor: limitMinor,
                hidden: hidden,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String ledgerId,
                required String key,
                required String name,
                Value<String?> upper = const Value.absent(),
                Value<String?> sign = const Value.absent(),
                required int tone,
                Value<int?> limitMinor = const Value.absent(),
                Value<bool> hidden = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedCategoriesCompanion.insert(
                ledgerId: ledgerId,
                key: key,
                name: name,
                upper: upper,
                sign: sign,
                tone: tone,
                limitMinor: limitMinor,
                hidden: hidden,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavedCategoriesTable, SavedCategoryRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SavedCategoriesTable,
                    SavedCategoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavedCategoriesTable,
      SavedCategoryRow,
      $$SavedCategoriesTableFilterComposer,
      $$SavedCategoriesTableOrderingComposer,
      $$SavedCategoriesTableAnnotationComposer,
      $$SavedCategoriesTableCreateCompanionBuilder,
      $$SavedCategoriesTableUpdateCompanionBuilder,
      (
        SavedCategoryRow,
        BaseReferences<_$AppDatabase, $SavedCategoriesTable, SavedCategoryRow>,
      ),
      SavedCategoryRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db, _db.books);
  $$AcceptedEventsTableTableManager get acceptedEvents =>
      $$AcceptedEventsTableTableManager(_db, _db.acceptedEvents);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$EntryViewsTableTableManager get entryViews =>
      $$EntryViewsTableTableManager(_db, _db.entryViews);
  $$BookTotalsTableTableManager get bookTotals =>
      $$BookTotalsTableTableManager(_db, _db.bookTotals);
  $$SavedCategoriesTableTableManager get savedCategories =>
      $$SavedCategoriesTableTableManager(_db, _db.savedCategories);
}
