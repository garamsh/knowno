// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $DecksTable extends Decks with TableInfo<$DecksTable, DeckRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DecksTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _visibilityMeta = const VerificationMeta(
    'visibility',
  );
  @override
  late final GeneratedColumn<String> visibility = GeneratedColumn<String>(
    'visibility',
    aliasedName,
    false,
    check: () => const CustomExpression("visibility IN ('private', 'public')"),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('private'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, DateTime> publishedAt =
      GeneratedColumn<DateTime>(
        'published_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($DecksTable.$converterpublishedAtn);
  static const VerificationMeta _publicationMeta = const VerificationMeta(
    'publication',
  );
  @override
  late final GeneratedColumn<String> publication = GeneratedColumn<String>(
    'publication',
    aliasedName,
    false,
    check: () => const CustomExpression(
      "publication IN ('private', 'checking', 'held', 'refused', 'public')",
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('private'),
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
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
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageMediaIdMeta = const VerificationMeta(
    'imageMediaId',
  );
  @override
  late final GeneratedColumn<String> imageMediaId = GeneratedColumn<String>(
    'image_media_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAt =
      GeneratedColumn<DateTime>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($DecksTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($DecksTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, DateTime> deletedAt =
      GeneratedColumn<DateTime>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($DecksTable.$converterdeletedAtn);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    visibility,
    publishedAt,
    publication,
    description,
    icon,
    color,
    imageMediaId,
    createdAt,
    updatedAt,
    deletedAt,
    dirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'decks';
  @override
  VerificationContext validateIntegrity(
    Insertable<DeckRow> instance, {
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
    if (data.containsKey('visibility')) {
      context.handle(
        _visibilityMeta,
        visibility.isAcceptableOrUnknown(data['visibility']!, _visibilityMeta),
      );
    }
    if (data.containsKey('publication')) {
      context.handle(
        _publicationMeta,
        publication.isAcceptableOrUnknown(
          data['publication']!,
          _publicationMeta,
        ),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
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
    if (data.containsKey('image_media_id')) {
      context.handle(
        _imageMediaIdMeta,
        imageMediaId.isAcceptableOrUnknown(
          data['image_media_id']!,
          _imageMediaIdMeta,
        ),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DeckRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeckRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      visibility: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}visibility'],
      )!,
      publishedAt: $DecksTable.$converterpublishedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}published_at'],
        ),
      ),
      publication: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publication'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color'],
      ),
      imageMediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_media_id'],
      ),
      createdAt: $DecksTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at'],
        )!,
      ),
      updatedAt: $DecksTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $DecksTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $DecksTable createAlias(String alias) {
    return $DecksTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterpublishedAt =
      const StoredTime();
  static TypeConverter<DateTime?, DateTime?> $converterpublishedAtn =
      NullAwareTypeConverter.wrap($converterpublishedAt);
  static TypeConverter<DateTime, DateTime> $convertercreatedAt =
      const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterdeletedAt =
      const StoredTime();
  static TypeConverter<DateTime?, DateTime?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class DeckRow extends DataClass implements Insertable<DeckRow> {
  final String id;
  final String name;
  final String visibility;

  /// When the deck was last published; null while it never was, or once it
  /// was made private again.
  final DateTime? publishedAt;

  /// Where the server's screening has the deck (ADR 0238): a deck the
  /// device made public is `checking`, `held` or `public` there.
  final String publication;
  final String? description;

  /// The key of the icon the owner chose for the deck's tile; null, or a key
  /// this build does not know, draws the default.
  final String? icon;

  /// The key of the colour the owner chose for the deck's tile; null, or a
  /// key this build does not know, draws the colour the deck's id selects.
  final String? color;

  /// The media id of the image the owner chose for the deck's tile; null
  /// draws its icon (ADR 0107).
  final String? imageMediaId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final bool dirty;
  const DeckRow({
    required this.id,
    required this.name,
    required this.visibility,
    this.publishedAt,
    required this.publication,
    this.description,
    this.icon,
    this.color,
    this.imageMediaId,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['visibility'] = Variable<String>(visibility);
    if (!nullToAbsent || publishedAt != null) {
      map['published_at'] = Variable<DateTime>(
        $DecksTable.$converterpublishedAtn.toSql(publishedAt),
      );
    }
    map['publication'] = Variable<String>(publication);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<String>(color);
    }
    if (!nullToAbsent || imageMediaId != null) {
      map['image_media_id'] = Variable<String>(imageMediaId);
    }
    {
      map['created_at'] = Variable<DateTime>(
        $DecksTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    {
      map['updated_at'] = Variable<DateTime>(
        $DecksTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(
        $DecksTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  DecksCompanion toCompanion(bool nullToAbsent) {
    return DecksCompanion(
      id: Value(id),
      name: Value(name),
      visibility: Value(visibility),
      publishedAt: publishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(publishedAt),
      publication: Value(publication),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      imageMediaId: imageMediaId == null && nullToAbsent
          ? const Value.absent()
          : Value(imageMediaId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      dirty: Value(dirty),
    );
  }

  factory DeckRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeckRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      visibility: serializer.fromJson<String>(json['visibility']),
      publishedAt: serializer.fromJson<DateTime?>(json['publishedAt']),
      publication: serializer.fromJson<String>(json['publication']),
      description: serializer.fromJson<String?>(json['description']),
      icon: serializer.fromJson<String?>(json['icon']),
      color: serializer.fromJson<String?>(json['color']),
      imageMediaId: serializer.fromJson<String?>(json['imageMediaId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'visibility': serializer.toJson<String>(visibility),
      'publishedAt': serializer.toJson<DateTime?>(publishedAt),
      'publication': serializer.toJson<String>(publication),
      'description': serializer.toJson<String?>(description),
      'icon': serializer.toJson<String?>(icon),
      'color': serializer.toJson<String?>(color),
      'imageMediaId': serializer.toJson<String?>(imageMediaId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  DeckRow copyWith({
    String? id,
    String? name,
    String? visibility,
    Value<DateTime?> publishedAt = const Value.absent(),
    String? publication,
    Value<String?> description = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    Value<String?> color = const Value.absent(),
    Value<String?> imageMediaId = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    bool? dirty,
  }) => DeckRow(
    id: id ?? this.id,
    name: name ?? this.name,
    visibility: visibility ?? this.visibility,
    publishedAt: publishedAt.present ? publishedAt.value : this.publishedAt,
    publication: publication ?? this.publication,
    description: description.present ? description.value : this.description,
    icon: icon.present ? icon.value : this.icon,
    color: color.present ? color.value : this.color,
    imageMediaId: imageMediaId.present ? imageMediaId.value : this.imageMediaId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    dirty: dirty ?? this.dirty,
  );
  DeckRow copyWithCompanion(DecksCompanion data) {
    return DeckRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      visibility: data.visibility.present
          ? data.visibility.value
          : this.visibility,
      publishedAt: data.publishedAt.present
          ? data.publishedAt.value
          : this.publishedAt,
      publication: data.publication.present
          ? data.publication.value
          : this.publication,
      description: data.description.present
          ? data.description.value
          : this.description,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      imageMediaId: data.imageMediaId.present
          ? data.imageMediaId.value
          : this.imageMediaId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeckRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('visibility: $visibility, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('publication: $publication, ')
          ..write('description: $description, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('imageMediaId: $imageMediaId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    visibility,
    publishedAt,
    publication,
    description,
    icon,
    color,
    imageMediaId,
    createdAt,
    updatedAt,
    deletedAt,
    dirty,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeckRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.visibility == this.visibility &&
          other.publishedAt == this.publishedAt &&
          other.publication == this.publication &&
          other.description == this.description &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.imageMediaId == this.imageMediaId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.dirty == this.dirty);
}

class DecksCompanion extends UpdateCompanion<DeckRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> visibility;
  final Value<DateTime?> publishedAt;
  final Value<String> publication;
  final Value<String?> description;
  final Value<String?> icon;
  final Value<String?> color;
  final Value<String?> imageMediaId;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<bool> dirty;
  final Value<int> rowid;
  const DecksCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.visibility = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.publication = const Value.absent(),
    this.description = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.imageMediaId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DecksCompanion.insert({
    required String id,
    required String name,
    this.visibility = const Value.absent(),
    this.publishedAt = const Value.absent(),
    this.publication = const Value.absent(),
    this.description = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.imageMediaId = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<DeckRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? visibility,
    Expression<DateTime>? publishedAt,
    Expression<String>? publication,
    Expression<String>? description,
    Expression<String>? icon,
    Expression<String>? color,
    Expression<String>? imageMediaId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<bool>? dirty,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (visibility != null) 'visibility': visibility,
      if (publishedAt != null) 'published_at': publishedAt,
      if (publication != null) 'publication': publication,
      if (description != null) 'description': description,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (imageMediaId != null) 'image_media_id': imageMediaId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (dirty != null) 'dirty': dirty,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DecksCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? visibility,
    Value<DateTime?>? publishedAt,
    Value<String>? publication,
    Value<String?>? description,
    Value<String?>? icon,
    Value<String?>? color,
    Value<String?>? imageMediaId,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<bool>? dirty,
    Value<int>? rowid,
  }) {
    return DecksCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      visibility: visibility ?? this.visibility,
      publishedAt: publishedAt ?? this.publishedAt,
      publication: publication ?? this.publication,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      imageMediaId: imageMediaId ?? this.imageMediaId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      dirty: dirty ?? this.dirty,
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
    if (visibility.present) {
      map['visibility'] = Variable<String>(visibility.value);
    }
    if (publishedAt.present) {
      map['published_at'] = Variable<DateTime>(
        $DecksTable.$converterpublishedAtn.toSql(publishedAt.value),
      );
    }
    if (publication.present) {
      map['publication'] = Variable<String>(publication.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (imageMediaId.present) {
      map['image_media_id'] = Variable<String>(imageMediaId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(
        $DecksTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $DecksTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(
        $DecksTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DecksCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('visibility: $visibility, ')
          ..write('publishedAt: $publishedAt, ')
          ..write('publication: $publication, ')
          ..write('description: $description, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('imageMediaId: $imageMediaId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('dirty: $dirty, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CardsTable extends Cards with TableInfo<$CardsTable, CardRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deckIdMeta = const VerificationMeta('deckId');
  @override
  late final GeneratedColumn<String> deckId = GeneratedColumn<String>(
    'deck_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES decks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _frontMeta = const VerificationMeta('front');
  @override
  late final GeneratedColumn<String> front = GeneratedColumn<String>(
    'front',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _backMeta = const VerificationMeta('back');
  @override
  late final GeneratedColumn<String> back = GeneratedColumn<String>(
    'back',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardKeyMeta = const VerificationMeta(
    'cardKey',
  );
  @override
  late final GeneratedColumn<String> cardKey = GeneratedColumn<String>(
    'card_key',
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
    check: () =>
        const CustomExpression("source IN ('manual', 'import', 'copy')"),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originDeckIdMeta = const VerificationMeta(
    'originDeckId',
  );
  @override
  late final GeneratedColumn<String> originDeckId = GeneratedColumn<String>(
    'origin_deck_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _templateMeta = const VerificationMeta(
    'template',
  );
  @override
  late final GeneratedColumn<String> template = GeneratedColumn<String>(
    'template',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _templateVersionMeta = const VerificationMeta(
    'templateVersion',
  );
  @override
  late final GeneratedColumn<int> templateVersion = GeneratedColumn<int>(
    'template_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAt =
      GeneratedColumn<DateTime>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CardsTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CardsTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, DateTime> deletedAt =
      GeneratedColumn<DateTime>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($CardsTable.$converterdeletedAtn);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    deckId,
    front,
    back,
    cardKey,
    source,
    originDeckId,
    template,
    templateVersion,
    createdAt,
    updatedAt,
    deletedAt,
    dirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<CardRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('deck_id')) {
      context.handle(
        _deckIdMeta,
        deckId.isAcceptableOrUnknown(data['deck_id']!, _deckIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deckIdMeta);
    }
    if (data.containsKey('front')) {
      context.handle(
        _frontMeta,
        front.isAcceptableOrUnknown(data['front']!, _frontMeta),
      );
    } else if (isInserting) {
      context.missing(_frontMeta);
    }
    if (data.containsKey('back')) {
      context.handle(
        _backMeta,
        back.isAcceptableOrUnknown(data['back']!, _backMeta),
      );
    } else if (isInserting) {
      context.missing(_backMeta);
    }
    if (data.containsKey('card_key')) {
      context.handle(
        _cardKeyMeta,
        cardKey.isAcceptableOrUnknown(data['card_key']!, _cardKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cardKeyMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('origin_deck_id')) {
      context.handle(
        _originDeckIdMeta,
        originDeckId.isAcceptableOrUnknown(
          data['origin_deck_id']!,
          _originDeckIdMeta,
        ),
      );
    }
    if (data.containsKey('template')) {
      context.handle(
        _templateMeta,
        template.isAcceptableOrUnknown(data['template']!, _templateMeta),
      );
    }
    if (data.containsKey('template_version')) {
      context.handle(
        _templateVersionMeta,
        templateVersion.isAcceptableOrUnknown(
          data['template_version']!,
          _templateVersionMeta,
        ),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CardRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      deckId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deck_id'],
      )!,
      front: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}front'],
      )!,
      back: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}back'],
      )!,
      cardKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_key'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      originDeckId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_deck_id'],
      ),
      template: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template'],
      ),
      templateVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}template_version'],
      ),
      createdAt: $CardsTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at'],
        )!,
      ),
      updatedAt: $CardsTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $CardsTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $CardsTable createAlias(String alias) {
    return $CardsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAt =
      const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterdeletedAt =
      const StoredTime();
  static TypeConverter<DateTime?, DateTime?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class CardRow extends DataClass implements Insertable<CardRow> {
  final String id;
  final String deckId;
  final String front;
  final String back;
  final String cardKey;
  final String source;

  /// The public deck a copied card came from; null for any other card.
  final String? originDeckId;

  /// The template the card was made from and its version, null until its
  /// first write in a build that records them; never checked against a list,
  /// so a later build's template is kept (ADR 0106).
  final String? template;
  final int? templateVersion;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final bool dirty;
  const CardRow({
    required this.id,
    required this.deckId,
    required this.front,
    required this.back,
    required this.cardKey,
    required this.source,
    this.originDeckId,
    this.template,
    this.templateVersion,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['deck_id'] = Variable<String>(deckId);
    map['front'] = Variable<String>(front);
    map['back'] = Variable<String>(back);
    map['card_key'] = Variable<String>(cardKey);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || originDeckId != null) {
      map['origin_deck_id'] = Variable<String>(originDeckId);
    }
    if (!nullToAbsent || template != null) {
      map['template'] = Variable<String>(template);
    }
    if (!nullToAbsent || templateVersion != null) {
      map['template_version'] = Variable<int>(templateVersion);
    }
    {
      map['created_at'] = Variable<DateTime>(
        $CardsTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    {
      map['updated_at'] = Variable<DateTime>(
        $CardsTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(
        $CardsTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  CardsCompanion toCompanion(bool nullToAbsent) {
    return CardsCompanion(
      id: Value(id),
      deckId: Value(deckId),
      front: Value(front),
      back: Value(back),
      cardKey: Value(cardKey),
      source: Value(source),
      originDeckId: originDeckId == null && nullToAbsent
          ? const Value.absent()
          : Value(originDeckId),
      template: template == null && nullToAbsent
          ? const Value.absent()
          : Value(template),
      templateVersion: templateVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(templateVersion),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      dirty: Value(dirty),
    );
  }

  factory CardRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardRow(
      id: serializer.fromJson<String>(json['id']),
      deckId: serializer.fromJson<String>(json['deckId']),
      front: serializer.fromJson<String>(json['front']),
      back: serializer.fromJson<String>(json['back']),
      cardKey: serializer.fromJson<String>(json['cardKey']),
      source: serializer.fromJson<String>(json['source']),
      originDeckId: serializer.fromJson<String?>(json['originDeckId']),
      template: serializer.fromJson<String?>(json['template']),
      templateVersion: serializer.fromJson<int?>(json['templateVersion']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'deckId': serializer.toJson<String>(deckId),
      'front': serializer.toJson<String>(front),
      'back': serializer.toJson<String>(back),
      'cardKey': serializer.toJson<String>(cardKey),
      'source': serializer.toJson<String>(source),
      'originDeckId': serializer.toJson<String?>(originDeckId),
      'template': serializer.toJson<String?>(template),
      'templateVersion': serializer.toJson<int?>(templateVersion),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  CardRow copyWith({
    String? id,
    String? deckId,
    String? front,
    String? back,
    String? cardKey,
    String? source,
    Value<String?> originDeckId = const Value.absent(),
    Value<String?> template = const Value.absent(),
    Value<int?> templateVersion = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    bool? dirty,
  }) => CardRow(
    id: id ?? this.id,
    deckId: deckId ?? this.deckId,
    front: front ?? this.front,
    back: back ?? this.back,
    cardKey: cardKey ?? this.cardKey,
    source: source ?? this.source,
    originDeckId: originDeckId.present ? originDeckId.value : this.originDeckId,
    template: template.present ? template.value : this.template,
    templateVersion: templateVersion.present
        ? templateVersion.value
        : this.templateVersion,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    dirty: dirty ?? this.dirty,
  );
  CardRow copyWithCompanion(CardsCompanion data) {
    return CardRow(
      id: data.id.present ? data.id.value : this.id,
      deckId: data.deckId.present ? data.deckId.value : this.deckId,
      front: data.front.present ? data.front.value : this.front,
      back: data.back.present ? data.back.value : this.back,
      cardKey: data.cardKey.present ? data.cardKey.value : this.cardKey,
      source: data.source.present ? data.source.value : this.source,
      originDeckId: data.originDeckId.present
          ? data.originDeckId.value
          : this.originDeckId,
      template: data.template.present ? data.template.value : this.template,
      templateVersion: data.templateVersion.present
          ? data.templateVersion.value
          : this.templateVersion,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardRow(')
          ..write('id: $id, ')
          ..write('deckId: $deckId, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('cardKey: $cardKey, ')
          ..write('source: $source, ')
          ..write('originDeckId: $originDeckId, ')
          ..write('template: $template, ')
          ..write('templateVersion: $templateVersion, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    deckId,
    front,
    back,
    cardKey,
    source,
    originDeckId,
    template,
    templateVersion,
    createdAt,
    updatedAt,
    deletedAt,
    dirty,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardRow &&
          other.id == this.id &&
          other.deckId == this.deckId &&
          other.front == this.front &&
          other.back == this.back &&
          other.cardKey == this.cardKey &&
          other.source == this.source &&
          other.originDeckId == this.originDeckId &&
          other.template == this.template &&
          other.templateVersion == this.templateVersion &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.dirty == this.dirty);
}

class CardsCompanion extends UpdateCompanion<CardRow> {
  final Value<String> id;
  final Value<String> deckId;
  final Value<String> front;
  final Value<String> back;
  final Value<String> cardKey;
  final Value<String> source;
  final Value<String?> originDeckId;
  final Value<String?> template;
  final Value<int?> templateVersion;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<bool> dirty;
  final Value<int> rowid;
  const CardsCompanion({
    this.id = const Value.absent(),
    this.deckId = const Value.absent(),
    this.front = const Value.absent(),
    this.back = const Value.absent(),
    this.cardKey = const Value.absent(),
    this.source = const Value.absent(),
    this.originDeckId = const Value.absent(),
    this.template = const Value.absent(),
    this.templateVersion = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CardsCompanion.insert({
    required String id,
    required String deckId,
    required String front,
    required String back,
    required String cardKey,
    required String source,
    this.originDeckId = const Value.absent(),
    this.template = const Value.absent(),
    this.templateVersion = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       deckId = Value(deckId),
       front = Value(front),
       back = Value(back),
       cardKey = Value(cardKey),
       source = Value(source),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CardRow> custom({
    Expression<String>? id,
    Expression<String>? deckId,
    Expression<String>? front,
    Expression<String>? back,
    Expression<String>? cardKey,
    Expression<String>? source,
    Expression<String>? originDeckId,
    Expression<String>? template,
    Expression<int>? templateVersion,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<bool>? dirty,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deckId != null) 'deck_id': deckId,
      if (front != null) 'front': front,
      if (back != null) 'back': back,
      if (cardKey != null) 'card_key': cardKey,
      if (source != null) 'source': source,
      if (originDeckId != null) 'origin_deck_id': originDeckId,
      if (template != null) 'template': template,
      if (templateVersion != null) 'template_version': templateVersion,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (dirty != null) 'dirty': dirty,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CardsCompanion copyWith({
    Value<String>? id,
    Value<String>? deckId,
    Value<String>? front,
    Value<String>? back,
    Value<String>? cardKey,
    Value<String>? source,
    Value<String?>? originDeckId,
    Value<String?>? template,
    Value<int?>? templateVersion,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<bool>? dirty,
    Value<int>? rowid,
  }) {
    return CardsCompanion(
      id: id ?? this.id,
      deckId: deckId ?? this.deckId,
      front: front ?? this.front,
      back: back ?? this.back,
      cardKey: cardKey ?? this.cardKey,
      source: source ?? this.source,
      originDeckId: originDeckId ?? this.originDeckId,
      template: template ?? this.template,
      templateVersion: templateVersion ?? this.templateVersion,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      dirty: dirty ?? this.dirty,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (deckId.present) {
      map['deck_id'] = Variable<String>(deckId.value);
    }
    if (front.present) {
      map['front'] = Variable<String>(front.value);
    }
    if (back.present) {
      map['back'] = Variable<String>(back.value);
    }
    if (cardKey.present) {
      map['card_key'] = Variable<String>(cardKey.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (originDeckId.present) {
      map['origin_deck_id'] = Variable<String>(originDeckId.value);
    }
    if (template.present) {
      map['template'] = Variable<String>(template.value);
    }
    if (templateVersion.present) {
      map['template_version'] = Variable<int>(templateVersion.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(
        $CardsTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $CardsTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(
        $CardsTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardsCompanion(')
          ..write('id: $id, ')
          ..write('deckId: $deckId, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('cardKey: $cardKey, ')
          ..write('source: $source, ')
          ..write('originDeckId: $originDeckId, ')
          ..write('template: $template, ')
          ..write('templateVersion: $templateVersion, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('dirty: $dirty, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReviewsTable extends Reviews with TableInfo<$ReviewsTable, ReviewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES cards (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<String> rating = GeneratedColumn<String>(
    'rating',
    aliasedName,
    false,
    check: () => const CustomExpression("rating IN ('again', 'good')"),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> reviewedAt =
      GeneratedColumn<DateTime>(
        'reviewed_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ReviewsTable.$converterreviewedAt);
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fuzzFactorMeta = const VerificationMeta(
    'fuzzFactor',
  );
  @override
  late final GeneratedColumn<double> fuzzFactor = GeneratedColumn<double>(
    'fuzz_factor',
    aliasedName,
    true,
    check: () => const CustomExpression('fuzz_factor >= 0 AND fuzz_factor < 1'),
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ReviewsTable.$converterupdatedAt);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    cardId,
    rating,
    reviewedAt,
    durationMs,
    fuzzFactor,
    updatedAt,
    dirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReviewRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    } else if (isInserting) {
      context.missing(_ratingMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('fuzz_factor')) {
      context.handle(
        _fuzzFactorMeta,
        fuzzFactor.isAcceptableOrUnknown(data['fuzz_factor']!, _fuzzFactorMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReviewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReviewRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_id'],
      )!,
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rating'],
      )!,
      reviewedAt: $ReviewsTable.$converterreviewedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}reviewed_at'],
        )!,
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      fuzzFactor: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}fuzz_factor'],
      ),
      updatedAt: $ReviewsTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $ReviewsTable createAlias(String alias) {
    return $ReviewsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterreviewedAt =
      const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
}

class ReviewRow extends DataClass implements Insertable<ReviewRow> {
  final String id;
  final String cardId;
  final String rating;
  final DateTime reviewedAt;
  final int durationMs;

  /// The fuzz factor the review was scheduled with; null for a review written
  /// before schema v3, which was scheduled without fuzz.
  final double? fuzzFactor;
  final DateTime updatedAt;
  final bool dirty;
  const ReviewRow({
    required this.id,
    required this.cardId,
    required this.rating,
    required this.reviewedAt,
    required this.durationMs,
    this.fuzzFactor,
    required this.updatedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['card_id'] = Variable<String>(cardId);
    map['rating'] = Variable<String>(rating);
    {
      map['reviewed_at'] = Variable<DateTime>(
        $ReviewsTable.$converterreviewedAt.toSql(reviewedAt),
      );
    }
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || fuzzFactor != null) {
      map['fuzz_factor'] = Variable<double>(fuzzFactor);
    }
    {
      map['updated_at'] = Variable<DateTime>(
        $ReviewsTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  ReviewsCompanion toCompanion(bool nullToAbsent) {
    return ReviewsCompanion(
      id: Value(id),
      cardId: Value(cardId),
      rating: Value(rating),
      reviewedAt: Value(reviewedAt),
      durationMs: Value(durationMs),
      fuzzFactor: fuzzFactor == null && nullToAbsent
          ? const Value.absent()
          : Value(fuzzFactor),
      updatedAt: Value(updatedAt),
      dirty: Value(dirty),
    );
  }

  factory ReviewRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReviewRow(
      id: serializer.fromJson<String>(json['id']),
      cardId: serializer.fromJson<String>(json['cardId']),
      rating: serializer.fromJson<String>(json['rating']),
      reviewedAt: serializer.fromJson<DateTime>(json['reviewedAt']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      fuzzFactor: serializer.fromJson<double?>(json['fuzzFactor']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'cardId': serializer.toJson<String>(cardId),
      'rating': serializer.toJson<String>(rating),
      'reviewedAt': serializer.toJson<DateTime>(reviewedAt),
      'durationMs': serializer.toJson<int>(durationMs),
      'fuzzFactor': serializer.toJson<double?>(fuzzFactor),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  ReviewRow copyWith({
    String? id,
    String? cardId,
    String? rating,
    DateTime? reviewedAt,
    int? durationMs,
    Value<double?> fuzzFactor = const Value.absent(),
    DateTime? updatedAt,
    bool? dirty,
  }) => ReviewRow(
    id: id ?? this.id,
    cardId: cardId ?? this.cardId,
    rating: rating ?? this.rating,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    durationMs: durationMs ?? this.durationMs,
    fuzzFactor: fuzzFactor.present ? fuzzFactor.value : this.fuzzFactor,
    updatedAt: updatedAt ?? this.updatedAt,
    dirty: dirty ?? this.dirty,
  );
  ReviewRow copyWithCompanion(ReviewsCompanion data) {
    return ReviewRow(
      id: data.id.present ? data.id.value : this.id,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      rating: data.rating.present ? data.rating.value : this.rating,
      reviewedAt: data.reviewedAt.present
          ? data.reviewedAt.value
          : this.reviewedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      fuzzFactor: data.fuzzFactor.present
          ? data.fuzzFactor.value
          : this.fuzzFactor,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReviewRow(')
          ..write('id: $id, ')
          ..write('cardId: $cardId, ')
          ..write('rating: $rating, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('fuzzFactor: $fuzzFactor, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    cardId,
    rating,
    reviewedAt,
    durationMs,
    fuzzFactor,
    updatedAt,
    dirty,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReviewRow &&
          other.id == this.id &&
          other.cardId == this.cardId &&
          other.rating == this.rating &&
          other.reviewedAt == this.reviewedAt &&
          other.durationMs == this.durationMs &&
          other.fuzzFactor == this.fuzzFactor &&
          other.updatedAt == this.updatedAt &&
          other.dirty == this.dirty);
}

class ReviewsCompanion extends UpdateCompanion<ReviewRow> {
  final Value<String> id;
  final Value<String> cardId;
  final Value<String> rating;
  final Value<DateTime> reviewedAt;
  final Value<int> durationMs;
  final Value<double?> fuzzFactor;
  final Value<DateTime> updatedAt;
  final Value<bool> dirty;
  final Value<int> rowid;
  const ReviewsCompanion({
    this.id = const Value.absent(),
    this.cardId = const Value.absent(),
    this.rating = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.fuzzFactor = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReviewsCompanion.insert({
    required String id,
    required String cardId,
    required String rating,
    required DateTime reviewedAt,
    required int durationMs,
    this.fuzzFactor = const Value.absent(),
    required DateTime updatedAt,
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       cardId = Value(cardId),
       rating = Value(rating),
       reviewedAt = Value(reviewedAt),
       durationMs = Value(durationMs),
       updatedAt = Value(updatedAt);
  static Insertable<ReviewRow> custom({
    Expression<String>? id,
    Expression<String>? cardId,
    Expression<String>? rating,
    Expression<DateTime>? reviewedAt,
    Expression<int>? durationMs,
    Expression<double>? fuzzFactor,
    Expression<DateTime>? updatedAt,
    Expression<bool>? dirty,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (cardId != null) 'card_id': cardId,
      if (rating != null) 'rating': rating,
      if (reviewedAt != null) 'reviewed_at': reviewedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (fuzzFactor != null) 'fuzz_factor': fuzzFactor,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (dirty != null) 'dirty': dirty,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReviewsCompanion copyWith({
    Value<String>? id,
    Value<String>? cardId,
    Value<String>? rating,
    Value<DateTime>? reviewedAt,
    Value<int>? durationMs,
    Value<double?>? fuzzFactor,
    Value<DateTime>? updatedAt,
    Value<bool>? dirty,
    Value<int>? rowid,
  }) {
    return ReviewsCompanion(
      id: id ?? this.id,
      cardId: cardId ?? this.cardId,
      rating: rating ?? this.rating,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      durationMs: durationMs ?? this.durationMs,
      fuzzFactor: fuzzFactor ?? this.fuzzFactor,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (rating.present) {
      map['rating'] = Variable<String>(rating.value);
    }
    if (reviewedAt.present) {
      map['reviewed_at'] = Variable<DateTime>(
        $ReviewsTable.$converterreviewedAt.toSql(reviewedAt.value),
      );
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (fuzzFactor.present) {
      map['fuzz_factor'] = Variable<double>(fuzzFactor.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $ReviewsTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewsCompanion(')
          ..write('id: $id, ')
          ..write('cardId: $cardId, ')
          ..write('rating: $rating, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('fuzzFactor: $fuzzFactor, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CardMemoriesTable extends CardMemories
    with TableInfo<$CardMemoriesTable, CardMemoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardMemoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES cards (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<int> model = GeneratedColumn<int>(
    'model',
    aliasedName,
    false,
    check: () => const CustomExpression('model IN (6, 7)'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stabilityMeta = const VerificationMeta(
    'stability',
  );
  @override
  late final GeneratedColumn<double> stability = GeneratedColumn<double>(
    'stability',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stabilityFastMeta = const VerificationMeta(
    'stabilityFast',
  );
  @override
  late final GeneratedColumn<double> stabilityFast = GeneratedColumn<double>(
    'stability_fast',
    aliasedName,
    true,
    check: () =>
        const CustomExpression('(stability_fast IS NOT NULL) = (model = 7)'),
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<double> difficulty = GeneratedColumn<double>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> lastReview =
      GeneratedColumn<DateTime>(
        'last_review',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CardMemoriesTable.$converterlastReview);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> due =
      GeneratedColumn<DateTime>(
        'due',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CardMemoriesTable.$converterdue);
  static const VerificationMeta _reviewCountMeta = const VerificationMeta(
    'reviewCount',
  );
  @override
  late final GeneratedColumn<int> reviewCount = GeneratedColumn<int>(
    'review_count',
    aliasedName,
    false,
    check: () => const CustomExpression('review_count >= 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CardMemoriesTable.$converterupdatedAt);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    cardId,
    model,
    stability,
    stabilityFast,
    difficulty,
    lastReview,
    due,
    reviewCount,
    updatedAt,
    dirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'card_memories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CardMemoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('stability')) {
      context.handle(
        _stabilityMeta,
        stability.isAcceptableOrUnknown(data['stability']!, _stabilityMeta),
      );
    } else if (isInserting) {
      context.missing(_stabilityMeta);
    }
    if (data.containsKey('stability_fast')) {
      context.handle(
        _stabilityFastMeta,
        stabilityFast.isAcceptableOrUnknown(
          data['stability_fast']!,
          _stabilityFastMeta,
        ),
      );
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    } else if (isInserting) {
      context.missing(_difficultyMeta);
    }
    if (data.containsKey('review_count')) {
      context.handle(
        _reviewCountMeta,
        reviewCount.isAcceptableOrUnknown(
          data['review_count']!,
          _reviewCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reviewCountMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cardId};
  @override
  CardMemoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardMemoryRow(
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_id'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}model'],
      )!,
      stability: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}stability'],
      )!,
      stabilityFast: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}stability_fast'],
      ),
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}difficulty'],
      )!,
      lastReview: $CardMemoriesTable.$converterlastReview.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}last_review'],
        )!,
      ),
      due: $CardMemoriesTable.$converterdue.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}due'],
        )!,
      ),
      reviewCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}review_count'],
      )!,
      updatedAt: $CardMemoriesTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $CardMemoriesTable createAlias(String alias) {
    return $CardMemoriesTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterlastReview =
      const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterdue = const StoredTime();
  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
}

class CardMemoryRow extends DataClass implements Insertable<CardMemoryRow> {
  final String cardId;

  /// The version of FSRS that computed the row.
  final int model;
  final double stability;

  /// FSRS-7's fast stability; null in a row of FSRS-6, which has one.
  final double? stabilityFast;
  final double difficulty;
  final DateTime lastReview;
  final DateTime due;

  /// How many reviews the row was computed from; 0 in one to compute again.
  final int reviewCount;
  final DateTime updatedAt;
  final bool dirty;
  const CardMemoryRow({
    required this.cardId,
    required this.model,
    required this.stability,
    this.stabilityFast,
    required this.difficulty,
    required this.lastReview,
    required this.due,
    required this.reviewCount,
    required this.updatedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['card_id'] = Variable<String>(cardId);
    map['model'] = Variable<int>(model);
    map['stability'] = Variable<double>(stability);
    if (!nullToAbsent || stabilityFast != null) {
      map['stability_fast'] = Variable<double>(stabilityFast);
    }
    map['difficulty'] = Variable<double>(difficulty);
    {
      map['last_review'] = Variable<DateTime>(
        $CardMemoriesTable.$converterlastReview.toSql(lastReview),
      );
    }
    {
      map['due'] = Variable<DateTime>(
        $CardMemoriesTable.$converterdue.toSql(due),
      );
    }
    map['review_count'] = Variable<int>(reviewCount);
    {
      map['updated_at'] = Variable<DateTime>(
        $CardMemoriesTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  CardMemoriesCompanion toCompanion(bool nullToAbsent) {
    return CardMemoriesCompanion(
      cardId: Value(cardId),
      model: Value(model),
      stability: Value(stability),
      stabilityFast: stabilityFast == null && nullToAbsent
          ? const Value.absent()
          : Value(stabilityFast),
      difficulty: Value(difficulty),
      lastReview: Value(lastReview),
      due: Value(due),
      reviewCount: Value(reviewCount),
      updatedAt: Value(updatedAt),
      dirty: Value(dirty),
    );
  }

  factory CardMemoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardMemoryRow(
      cardId: serializer.fromJson<String>(json['cardId']),
      model: serializer.fromJson<int>(json['model']),
      stability: serializer.fromJson<double>(json['stability']),
      stabilityFast: serializer.fromJson<double?>(json['stabilityFast']),
      difficulty: serializer.fromJson<double>(json['difficulty']),
      lastReview: serializer.fromJson<DateTime>(json['lastReview']),
      due: serializer.fromJson<DateTime>(json['due']),
      reviewCount: serializer.fromJson<int>(json['reviewCount']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cardId': serializer.toJson<String>(cardId),
      'model': serializer.toJson<int>(model),
      'stability': serializer.toJson<double>(stability),
      'stabilityFast': serializer.toJson<double?>(stabilityFast),
      'difficulty': serializer.toJson<double>(difficulty),
      'lastReview': serializer.toJson<DateTime>(lastReview),
      'due': serializer.toJson<DateTime>(due),
      'reviewCount': serializer.toJson<int>(reviewCount),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  CardMemoryRow copyWith({
    String? cardId,
    int? model,
    double? stability,
    Value<double?> stabilityFast = const Value.absent(),
    double? difficulty,
    DateTime? lastReview,
    DateTime? due,
    int? reviewCount,
    DateTime? updatedAt,
    bool? dirty,
  }) => CardMemoryRow(
    cardId: cardId ?? this.cardId,
    model: model ?? this.model,
    stability: stability ?? this.stability,
    stabilityFast: stabilityFast.present
        ? stabilityFast.value
        : this.stabilityFast,
    difficulty: difficulty ?? this.difficulty,
    lastReview: lastReview ?? this.lastReview,
    due: due ?? this.due,
    reviewCount: reviewCount ?? this.reviewCount,
    updatedAt: updatedAt ?? this.updatedAt,
    dirty: dirty ?? this.dirty,
  );
  CardMemoryRow copyWithCompanion(CardMemoriesCompanion data) {
    return CardMemoryRow(
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      model: data.model.present ? data.model.value : this.model,
      stability: data.stability.present ? data.stability.value : this.stability,
      stabilityFast: data.stabilityFast.present
          ? data.stabilityFast.value
          : this.stabilityFast,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      lastReview: data.lastReview.present
          ? data.lastReview.value
          : this.lastReview,
      due: data.due.present ? data.due.value : this.due,
      reviewCount: data.reviewCount.present
          ? data.reviewCount.value
          : this.reviewCount,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardMemoryRow(')
          ..write('cardId: $cardId, ')
          ..write('model: $model, ')
          ..write('stability: $stability, ')
          ..write('stabilityFast: $stabilityFast, ')
          ..write('difficulty: $difficulty, ')
          ..write('lastReview: $lastReview, ')
          ..write('due: $due, ')
          ..write('reviewCount: $reviewCount, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    cardId,
    model,
    stability,
    stabilityFast,
    difficulty,
    lastReview,
    due,
    reviewCount,
    updatedAt,
    dirty,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardMemoryRow &&
          other.cardId == this.cardId &&
          other.model == this.model &&
          other.stability == this.stability &&
          other.stabilityFast == this.stabilityFast &&
          other.difficulty == this.difficulty &&
          other.lastReview == this.lastReview &&
          other.due == this.due &&
          other.reviewCount == this.reviewCount &&
          other.updatedAt == this.updatedAt &&
          other.dirty == this.dirty);
}

class CardMemoriesCompanion extends UpdateCompanion<CardMemoryRow> {
  final Value<String> cardId;
  final Value<int> model;
  final Value<double> stability;
  final Value<double?> stabilityFast;
  final Value<double> difficulty;
  final Value<DateTime> lastReview;
  final Value<DateTime> due;
  final Value<int> reviewCount;
  final Value<DateTime> updatedAt;
  final Value<bool> dirty;
  final Value<int> rowid;
  const CardMemoriesCompanion({
    this.cardId = const Value.absent(),
    this.model = const Value.absent(),
    this.stability = const Value.absent(),
    this.stabilityFast = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.lastReview = const Value.absent(),
    this.due = const Value.absent(),
    this.reviewCount = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CardMemoriesCompanion.insert({
    required String cardId,
    required int model,
    required double stability,
    this.stabilityFast = const Value.absent(),
    required double difficulty,
    required DateTime lastReview,
    required DateTime due,
    required int reviewCount,
    required DateTime updatedAt,
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : cardId = Value(cardId),
       model = Value(model),
       stability = Value(stability),
       difficulty = Value(difficulty),
       lastReview = Value(lastReview),
       due = Value(due),
       reviewCount = Value(reviewCount),
       updatedAt = Value(updatedAt);
  static Insertable<CardMemoryRow> custom({
    Expression<String>? cardId,
    Expression<int>? model,
    Expression<double>? stability,
    Expression<double>? stabilityFast,
    Expression<double>? difficulty,
    Expression<DateTime>? lastReview,
    Expression<DateTime>? due,
    Expression<int>? reviewCount,
    Expression<DateTime>? updatedAt,
    Expression<bool>? dirty,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cardId != null) 'card_id': cardId,
      if (model != null) 'model': model,
      if (stability != null) 'stability': stability,
      if (stabilityFast != null) 'stability_fast': stabilityFast,
      if (difficulty != null) 'difficulty': difficulty,
      if (lastReview != null) 'last_review': lastReview,
      if (due != null) 'due': due,
      if (reviewCount != null) 'review_count': reviewCount,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (dirty != null) 'dirty': dirty,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CardMemoriesCompanion copyWith({
    Value<String>? cardId,
    Value<int>? model,
    Value<double>? stability,
    Value<double?>? stabilityFast,
    Value<double>? difficulty,
    Value<DateTime>? lastReview,
    Value<DateTime>? due,
    Value<int>? reviewCount,
    Value<DateTime>? updatedAt,
    Value<bool>? dirty,
    Value<int>? rowid,
  }) {
    return CardMemoriesCompanion(
      cardId: cardId ?? this.cardId,
      model: model ?? this.model,
      stability: stability ?? this.stability,
      stabilityFast: stabilityFast ?? this.stabilityFast,
      difficulty: difficulty ?? this.difficulty,
      lastReview: lastReview ?? this.lastReview,
      due: due ?? this.due,
      reviewCount: reviewCount ?? this.reviewCount,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (model.present) {
      map['model'] = Variable<int>(model.value);
    }
    if (stability.present) {
      map['stability'] = Variable<double>(stability.value);
    }
    if (stabilityFast.present) {
      map['stability_fast'] = Variable<double>(stabilityFast.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<double>(difficulty.value);
    }
    if (lastReview.present) {
      map['last_review'] = Variable<DateTime>(
        $CardMemoriesTable.$converterlastReview.toSql(lastReview.value),
      );
    }
    if (due.present) {
      map['due'] = Variable<DateTime>(
        $CardMemoriesTable.$converterdue.toSql(due.value),
      );
    }
    if (reviewCount.present) {
      map['review_count'] = Variable<int>(reviewCount.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $CardMemoriesTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardMemoriesCompanion(')
          ..write('cardId: $cardId, ')
          ..write('model: $model, ')
          ..write('stability: $stability, ')
          ..write('stabilityFast: $stabilityFast, ')
          ..write('difficulty: $difficulty, ')
          ..write('lastReview: $lastReview, ')
          ..write('due: $due, ')
          ..write('reviewCount: $reviewCount, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScheduleModelsTable extends ScheduleModels
    with TableInfo<$ScheduleModelsTable, ScheduleModelRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduleModelsTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> since =
      GeneratedColumn<DateTime>(
        'since',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ScheduleModelsTable.$convertersince);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<int> model = GeneratedColumn<int>(
    'model',
    aliasedName,
    false,
    check: () => const CustomExpression('model IN (6, 7)'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [since, model];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schedule_models';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScheduleModelRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {since};
  @override
  ScheduleModelRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduleModelRow(
      since: $ScheduleModelsTable.$convertersince.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}since'],
        )!,
      ),
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}model'],
      )!,
    );
  }

  @override
  $ScheduleModelsTable createAlias(String alias) {
    return $ScheduleModelsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertersince = const StoredTime();
}

class ScheduleModelRow extends DataClass
    implements Insertable<ScheduleModelRow> {
  final DateTime since;
  final int model;
  const ScheduleModelRow({required this.since, required this.model});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['since'] = Variable<DateTime>(
        $ScheduleModelsTable.$convertersince.toSql(since),
      );
    }
    map['model'] = Variable<int>(model);
    return map;
  }

  ScheduleModelsCompanion toCompanion(bool nullToAbsent) {
    return ScheduleModelsCompanion(since: Value(since), model: Value(model));
  }

  factory ScheduleModelRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduleModelRow(
      since: serializer.fromJson<DateTime>(json['since']),
      model: serializer.fromJson<int>(json['model']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'since': serializer.toJson<DateTime>(since),
      'model': serializer.toJson<int>(model),
    };
  }

  ScheduleModelRow copyWith({DateTime? since, int? model}) =>
      ScheduleModelRow(since: since ?? this.since, model: model ?? this.model);
  ScheduleModelRow copyWithCompanion(ScheduleModelsCompanion data) {
    return ScheduleModelRow(
      since: data.since.present ? data.since.value : this.since,
      model: data.model.present ? data.model.value : this.model,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleModelRow(')
          ..write('since: $since, ')
          ..write('model: $model')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(since, model);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduleModelRow &&
          other.since == this.since &&
          other.model == this.model);
}

class ScheduleModelsCompanion extends UpdateCompanion<ScheduleModelRow> {
  final Value<DateTime> since;
  final Value<int> model;
  final Value<int> rowid;
  const ScheduleModelsCompanion({
    this.since = const Value.absent(),
    this.model = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScheduleModelsCompanion.insert({
    required DateTime since,
    required int model,
    this.rowid = const Value.absent(),
  }) : since = Value(since),
       model = Value(model);
  static Insertable<ScheduleModelRow> custom({
    Expression<DateTime>? since,
    Expression<int>? model,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (since != null) 'since': since,
      if (model != null) 'model': model,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScheduleModelsCompanion copyWith({
    Value<DateTime>? since,
    Value<int>? model,
    Value<int>? rowid,
  }) {
    return ScheduleModelsCompanion(
      since: since ?? this.since,
      model: model ?? this.model,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (since.present) {
      map['since'] = Variable<DateTime>(
        $ScheduleModelsTable.$convertersince.toSql(since.value),
      );
    }
    if (model.present) {
      map['model'] = Variable<int>(model.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleModelsCompanion(')
          ..write('since: $since, ')
          ..write('model: $model, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncStateTable extends SyncState
    with TableInfo<$SyncStateTable, SyncStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => const CustomExpression('id = 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerMeta = const VerificationMeta('owner');
  @override
  late final GeneratedColumn<String> owner = GeneratedColumn<String>(
    'owner',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _decksRevisionMeta = const VerificationMeta(
    'decksRevision',
  );
  @override
  late final GeneratedColumn<int> decksRevision = GeneratedColumn<int>(
    'decks_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cardsRevisionMeta = const VerificationMeta(
    'cardsRevision',
  );
  @override
  late final GeneratedColumn<int> cardsRevision = GeneratedColumn<int>(
    'cards_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewsRevisionMeta = const VerificationMeta(
    'reviewsRevision',
  );
  @override
  late final GeneratedColumn<int> reviewsRevision = GeneratedColumn<int>(
    'reviews_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _studyGoalsRevisionMeta =
      const VerificationMeta('studyGoalsRevision');
  @override
  late final GeneratedColumn<int> studyGoalsRevision = GeneratedColumn<int>(
    'study_goals_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    owner,
    decksRevision,
    cardsRevision,
    reviewsRevision,
    studyGoalsRevision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('owner')) {
      context.handle(
        _ownerMeta,
        owner.isAcceptableOrUnknown(data['owner']!, _ownerMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerMeta);
    }
    if (data.containsKey('decks_revision')) {
      context.handle(
        _decksRevisionMeta,
        decksRevision.isAcceptableOrUnknown(
          data['decks_revision']!,
          _decksRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_decksRevisionMeta);
    }
    if (data.containsKey('cards_revision')) {
      context.handle(
        _cardsRevisionMeta,
        cardsRevision.isAcceptableOrUnknown(
          data['cards_revision']!,
          _cardsRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_cardsRevisionMeta);
    }
    if (data.containsKey('reviews_revision')) {
      context.handle(
        _reviewsRevisionMeta,
        reviewsRevision.isAcceptableOrUnknown(
          data['reviews_revision']!,
          _reviewsRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_reviewsRevisionMeta);
    }
    if (data.containsKey('study_goals_revision')) {
      context.handle(
        _studyGoalsRevisionMeta,
        studyGoalsRevision.isAcceptableOrUnknown(
          data['study_goals_revision']!,
          _studyGoalsRevisionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncStateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      owner: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner'],
      )!,
      decksRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}decks_revision'],
      )!,
      cardsRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cards_revision'],
      )!,
      reviewsRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reviews_revision'],
      )!,
      studyGoalsRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}study_goals_revision'],
      )!,
    );
  }

  @override
  $SyncStateTable createAlias(String alias) {
    return $SyncStateTable(attachedDatabase, alias);
  }
}

class SyncStateRow extends DataClass implements Insertable<SyncStateRow> {
  final int id;
  final String owner;
  final int decksRevision;
  final int cardsRevision;
  final int reviewsRevision;
  final int studyGoalsRevision;
  const SyncStateRow({
    required this.id,
    required this.owner,
    required this.decksRevision,
    required this.cardsRevision,
    required this.reviewsRevision,
    required this.studyGoalsRevision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['owner'] = Variable<String>(owner);
    map['decks_revision'] = Variable<int>(decksRevision);
    map['cards_revision'] = Variable<int>(cardsRevision);
    map['reviews_revision'] = Variable<int>(reviewsRevision);
    map['study_goals_revision'] = Variable<int>(studyGoalsRevision);
    return map;
  }

  SyncStateCompanion toCompanion(bool nullToAbsent) {
    return SyncStateCompanion(
      id: Value(id),
      owner: Value(owner),
      decksRevision: Value(decksRevision),
      cardsRevision: Value(cardsRevision),
      reviewsRevision: Value(reviewsRevision),
      studyGoalsRevision: Value(studyGoalsRevision),
    );
  }

  factory SyncStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncStateRow(
      id: serializer.fromJson<int>(json['id']),
      owner: serializer.fromJson<String>(json['owner']),
      decksRevision: serializer.fromJson<int>(json['decksRevision']),
      cardsRevision: serializer.fromJson<int>(json['cardsRevision']),
      reviewsRevision: serializer.fromJson<int>(json['reviewsRevision']),
      studyGoalsRevision: serializer.fromJson<int>(json['studyGoalsRevision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'owner': serializer.toJson<String>(owner),
      'decksRevision': serializer.toJson<int>(decksRevision),
      'cardsRevision': serializer.toJson<int>(cardsRevision),
      'reviewsRevision': serializer.toJson<int>(reviewsRevision),
      'studyGoalsRevision': serializer.toJson<int>(studyGoalsRevision),
    };
  }

  SyncStateRow copyWith({
    int? id,
    String? owner,
    int? decksRevision,
    int? cardsRevision,
    int? reviewsRevision,
    int? studyGoalsRevision,
  }) => SyncStateRow(
    id: id ?? this.id,
    owner: owner ?? this.owner,
    decksRevision: decksRevision ?? this.decksRevision,
    cardsRevision: cardsRevision ?? this.cardsRevision,
    reviewsRevision: reviewsRevision ?? this.reviewsRevision,
    studyGoalsRevision: studyGoalsRevision ?? this.studyGoalsRevision,
  );
  SyncStateRow copyWithCompanion(SyncStateCompanion data) {
    return SyncStateRow(
      id: data.id.present ? data.id.value : this.id,
      owner: data.owner.present ? data.owner.value : this.owner,
      decksRevision: data.decksRevision.present
          ? data.decksRevision.value
          : this.decksRevision,
      cardsRevision: data.cardsRevision.present
          ? data.cardsRevision.value
          : this.cardsRevision,
      reviewsRevision: data.reviewsRevision.present
          ? data.reviewsRevision.value
          : this.reviewsRevision,
      studyGoalsRevision: data.studyGoalsRevision.present
          ? data.studyGoalsRevision.value
          : this.studyGoalsRevision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateRow(')
          ..write('id: $id, ')
          ..write('owner: $owner, ')
          ..write('decksRevision: $decksRevision, ')
          ..write('cardsRevision: $cardsRevision, ')
          ..write('reviewsRevision: $reviewsRevision, ')
          ..write('studyGoalsRevision: $studyGoalsRevision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    owner,
    decksRevision,
    cardsRevision,
    reviewsRevision,
    studyGoalsRevision,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncStateRow &&
          other.id == this.id &&
          other.owner == this.owner &&
          other.decksRevision == this.decksRevision &&
          other.cardsRevision == this.cardsRevision &&
          other.reviewsRevision == this.reviewsRevision &&
          other.studyGoalsRevision == this.studyGoalsRevision);
}

class SyncStateCompanion extends UpdateCompanion<SyncStateRow> {
  final Value<int> id;
  final Value<String> owner;
  final Value<int> decksRevision;
  final Value<int> cardsRevision;
  final Value<int> reviewsRevision;
  final Value<int> studyGoalsRevision;
  const SyncStateCompanion({
    this.id = const Value.absent(),
    this.owner = const Value.absent(),
    this.decksRevision = const Value.absent(),
    this.cardsRevision = const Value.absent(),
    this.reviewsRevision = const Value.absent(),
    this.studyGoalsRevision = const Value.absent(),
  });
  SyncStateCompanion.insert({
    this.id = const Value.absent(),
    required String owner,
    required int decksRevision,
    required int cardsRevision,
    required int reviewsRevision,
    this.studyGoalsRevision = const Value.absent(),
  }) : owner = Value(owner),
       decksRevision = Value(decksRevision),
       cardsRevision = Value(cardsRevision),
       reviewsRevision = Value(reviewsRevision);
  static Insertable<SyncStateRow> custom({
    Expression<int>? id,
    Expression<String>? owner,
    Expression<int>? decksRevision,
    Expression<int>? cardsRevision,
    Expression<int>? reviewsRevision,
    Expression<int>? studyGoalsRevision,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (owner != null) 'owner': owner,
      if (decksRevision != null) 'decks_revision': decksRevision,
      if (cardsRevision != null) 'cards_revision': cardsRevision,
      if (reviewsRevision != null) 'reviews_revision': reviewsRevision,
      if (studyGoalsRevision != null)
        'study_goals_revision': studyGoalsRevision,
    });
  }

  SyncStateCompanion copyWith({
    Value<int>? id,
    Value<String>? owner,
    Value<int>? decksRevision,
    Value<int>? cardsRevision,
    Value<int>? reviewsRevision,
    Value<int>? studyGoalsRevision,
  }) {
    return SyncStateCompanion(
      id: id ?? this.id,
      owner: owner ?? this.owner,
      decksRevision: decksRevision ?? this.decksRevision,
      cardsRevision: cardsRevision ?? this.cardsRevision,
      reviewsRevision: reviewsRevision ?? this.reviewsRevision,
      studyGoalsRevision: studyGoalsRevision ?? this.studyGoalsRevision,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (owner.present) {
      map['owner'] = Variable<String>(owner.value);
    }
    if (decksRevision.present) {
      map['decks_revision'] = Variable<int>(decksRevision.value);
    }
    if (cardsRevision.present) {
      map['cards_revision'] = Variable<int>(cardsRevision.value);
    }
    if (reviewsRevision.present) {
      map['reviews_revision'] = Variable<int>(reviewsRevision.value);
    }
    if (studyGoalsRevision.present) {
      map['study_goals_revision'] = Variable<int>(studyGoalsRevision.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateCompanion(')
          ..write('id: $id, ')
          ..write('owner: $owner, ')
          ..write('decksRevision: $decksRevision, ')
          ..write('cardsRevision: $cardsRevision, ')
          ..write('reviewsRevision: $reviewsRevision, ')
          ..write('studyGoalsRevision: $studyGoalsRevision')
          ..write(')'))
        .toString();
  }
}

class $StudySettingsTable extends StudySettings
    with TableInfo<$StudySettingsTable, StudySettingsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StudySettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => const CustomExpression('id = 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dailyMinutesMeta = const VerificationMeta(
    'dailyMinutes',
  );
  @override
  late final GeneratedColumn<int> dailyMinutes = GeneratedColumn<int>(
    'daily_minutes',
    aliasedName,
    false,
    check: () => const CustomExpression('daily_minutes BETWEEN 5 AND 180'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($StudySettingsTable.$converterupdatedAt);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [id, dailyMinutes, updatedAt, dirty];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'study_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<StudySettingsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('daily_minutes')) {
      context.handle(
        _dailyMinutesMeta,
        dailyMinutes.isAcceptableOrUnknown(
          data['daily_minutes']!,
          _dailyMinutesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dailyMinutesMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StudySettingsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StudySettingsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      dailyMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}daily_minutes'],
      )!,
      updatedAt: $StudySettingsTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $StudySettingsTable createAlias(String alias) {
    return $StudySettingsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
}

class StudySettingsRow extends DataClass
    implements Insertable<StudySettingsRow> {
  final int id;
  final int dailyMinutes;
  final DateTime updatedAt;
  final bool dirty;
  const StudySettingsRow({
    required this.id,
    required this.dailyMinutes,
    required this.updatedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['daily_minutes'] = Variable<int>(dailyMinutes);
    {
      map['updated_at'] = Variable<DateTime>(
        $StudySettingsTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  StudySettingsCompanion toCompanion(bool nullToAbsent) {
    return StudySettingsCompanion(
      id: Value(id),
      dailyMinutes: Value(dailyMinutes),
      updatedAt: Value(updatedAt),
      dirty: Value(dirty),
    );
  }

  factory StudySettingsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StudySettingsRow(
      id: serializer.fromJson<int>(json['id']),
      dailyMinutes: serializer.fromJson<int>(json['dailyMinutes']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'dailyMinutes': serializer.toJson<int>(dailyMinutes),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  StudySettingsRow copyWith({
    int? id,
    int? dailyMinutes,
    DateTime? updatedAt,
    bool? dirty,
  }) => StudySettingsRow(
    id: id ?? this.id,
    dailyMinutes: dailyMinutes ?? this.dailyMinutes,
    updatedAt: updatedAt ?? this.updatedAt,
    dirty: dirty ?? this.dirty,
  );
  StudySettingsRow copyWithCompanion(StudySettingsCompanion data) {
    return StudySettingsRow(
      id: data.id.present ? data.id.value : this.id,
      dailyMinutes: data.dailyMinutes.present
          ? data.dailyMinutes.value
          : this.dailyMinutes,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StudySettingsRow(')
          ..write('id: $id, ')
          ..write('dailyMinutes: $dailyMinutes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, dailyMinutes, updatedAt, dirty);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StudySettingsRow &&
          other.id == this.id &&
          other.dailyMinutes == this.dailyMinutes &&
          other.updatedAt == this.updatedAt &&
          other.dirty == this.dirty);
}

class StudySettingsCompanion extends UpdateCompanion<StudySettingsRow> {
  final Value<int> id;
  final Value<int> dailyMinutes;
  final Value<DateTime> updatedAt;
  final Value<bool> dirty;
  const StudySettingsCompanion({
    this.id = const Value.absent(),
    this.dailyMinutes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.dirty = const Value.absent(),
  });
  StudySettingsCompanion.insert({
    this.id = const Value.absent(),
    required int dailyMinutes,
    required DateTime updatedAt,
    this.dirty = const Value.absent(),
  }) : dailyMinutes = Value(dailyMinutes),
       updatedAt = Value(updatedAt);
  static Insertable<StudySettingsRow> custom({
    Expression<int>? id,
    Expression<int>? dailyMinutes,
    Expression<DateTime>? updatedAt,
    Expression<bool>? dirty,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dailyMinutes != null) 'daily_minutes': dailyMinutes,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (dirty != null) 'dirty': dirty,
    });
  }

  StudySettingsCompanion copyWith({
    Value<int>? id,
    Value<int>? dailyMinutes,
    Value<DateTime>? updatedAt,
    Value<bool>? dirty,
  }) {
    return StudySettingsCompanion(
      id: id ?? this.id,
      dailyMinutes: dailyMinutes ?? this.dailyMinutes,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (dailyMinutes.present) {
      map['daily_minutes'] = Variable<int>(dailyMinutes.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $StudySettingsTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StudySettingsCompanion(')
          ..write('id: $id, ')
          ..write('dailyMinutes: $dailyMinutes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }
}

class $StudyGoalsTable extends StudyGoals
    with TableInfo<$StudyGoalsTable, StudyGoalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StudyGoalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goalMeta = const VerificationMeta('goal');
  @override
  late final GeneratedColumn<int> goal = GeneratedColumn<int>(
    'goal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedMeta = const VerificationMeta(
    'finished',
  );
  @override
  late final GeneratedColumn<int> finished = GeneratedColumn<int>(
    'finished',
    aliasedName,
    false,
    check: () => const CustomExpression('finished BETWEEN 0 AND goal'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metMeta = const VerificationMeta('met');
  @override
  late final GeneratedColumn<bool> met = GeneratedColumn<bool>(
    'met',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("met" IN (0, 1))',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($StudyGoalsTable.$converterupdatedAt);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    day,
    goal,
    finished,
    met,
    updatedAt,
    dirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'study_goals';
  @override
  VerificationContext validateIntegrity(
    Insertable<StudyGoalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('goal')) {
      context.handle(
        _goalMeta,
        goal.isAcceptableOrUnknown(data['goal']!, _goalMeta),
      );
    } else if (isInserting) {
      context.missing(_goalMeta);
    }
    if (data.containsKey('finished')) {
      context.handle(
        _finishedMeta,
        finished.isAcceptableOrUnknown(data['finished']!, _finishedMeta),
      );
    } else if (isInserting) {
      context.missing(_finishedMeta);
    }
    if (data.containsKey('met')) {
      context.handle(
        _metMeta,
        met.isAcceptableOrUnknown(data['met']!, _metMeta),
      );
    } else if (isInserting) {
      context.missing(_metMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  StudyGoalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StudyGoalRow(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      goal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}goal'],
      )!,
      finished: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}finished'],
      )!,
      met: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}met'],
      )!,
      updatedAt: $StudyGoalsTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $StudyGoalsTable createAlias(String alias) {
    return $StudyGoalsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
}

class StudyGoalRow extends DataClass implements Insertable<StudyGoalRow> {
  /// The day's date where the user was, as `2027-01-04`.
  final String day;
  final int goal;
  final int finished;
  final bool met;
  final DateTime updatedAt;
  final bool dirty;
  const StudyGoalRow({
    required this.day,
    required this.goal,
    required this.finished,
    required this.met,
    required this.updatedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['goal'] = Variable<int>(goal);
    map['finished'] = Variable<int>(finished);
    map['met'] = Variable<bool>(met);
    {
      map['updated_at'] = Variable<DateTime>(
        $StudyGoalsTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  StudyGoalsCompanion toCompanion(bool nullToAbsent) {
    return StudyGoalsCompanion(
      day: Value(day),
      goal: Value(goal),
      finished: Value(finished),
      met: Value(met),
      updatedAt: Value(updatedAt),
      dirty: Value(dirty),
    );
  }

  factory StudyGoalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StudyGoalRow(
      day: serializer.fromJson<String>(json['day']),
      goal: serializer.fromJson<int>(json['goal']),
      finished: serializer.fromJson<int>(json['finished']),
      met: serializer.fromJson<bool>(json['met']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'goal': serializer.toJson<int>(goal),
      'finished': serializer.toJson<int>(finished),
      'met': serializer.toJson<bool>(met),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  StudyGoalRow copyWith({
    String? day,
    int? goal,
    int? finished,
    bool? met,
    DateTime? updatedAt,
    bool? dirty,
  }) => StudyGoalRow(
    day: day ?? this.day,
    goal: goal ?? this.goal,
    finished: finished ?? this.finished,
    met: met ?? this.met,
    updatedAt: updatedAt ?? this.updatedAt,
    dirty: dirty ?? this.dirty,
  );
  StudyGoalRow copyWithCompanion(StudyGoalsCompanion data) {
    return StudyGoalRow(
      day: data.day.present ? data.day.value : this.day,
      goal: data.goal.present ? data.goal.value : this.goal,
      finished: data.finished.present ? data.finished.value : this.finished,
      met: data.met.present ? data.met.value : this.met,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StudyGoalRow(')
          ..write('day: $day, ')
          ..write('goal: $goal, ')
          ..write('finished: $finished, ')
          ..write('met: $met, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, goal, finished, met, updatedAt, dirty);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StudyGoalRow &&
          other.day == this.day &&
          other.goal == this.goal &&
          other.finished == this.finished &&
          other.met == this.met &&
          other.updatedAt == this.updatedAt &&
          other.dirty == this.dirty);
}

class StudyGoalsCompanion extends UpdateCompanion<StudyGoalRow> {
  final Value<String> day;
  final Value<int> goal;
  final Value<int> finished;
  final Value<bool> met;
  final Value<DateTime> updatedAt;
  final Value<bool> dirty;
  final Value<int> rowid;
  const StudyGoalsCompanion({
    this.day = const Value.absent(),
    this.goal = const Value.absent(),
    this.finished = const Value.absent(),
    this.met = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StudyGoalsCompanion.insert({
    required String day,
    required int goal,
    required int finished,
    required bool met,
    required DateTime updatedAt,
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day),
       goal = Value(goal),
       finished = Value(finished),
       met = Value(met),
       updatedAt = Value(updatedAt);
  static Insertable<StudyGoalRow> custom({
    Expression<String>? day,
    Expression<int>? goal,
    Expression<int>? finished,
    Expression<bool>? met,
    Expression<DateTime>? updatedAt,
    Expression<bool>? dirty,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (goal != null) 'goal': goal,
      if (finished != null) 'finished': finished,
      if (met != null) 'met': met,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (dirty != null) 'dirty': dirty,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StudyGoalsCompanion copyWith({
    Value<String>? day,
    Value<int>? goal,
    Value<int>? finished,
    Value<bool>? met,
    Value<DateTime>? updatedAt,
    Value<bool>? dirty,
    Value<int>? rowid,
  }) {
    return StudyGoalsCompanion(
      day: day ?? this.day,
      goal: goal ?? this.goal,
      finished: finished ?? this.finished,
      met: met ?? this.met,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (goal.present) {
      map['goal'] = Variable<int>(goal.value);
    }
    if (finished.present) {
      map['finished'] = Variable<int>(finished.value);
    }
    if (met.present) {
      map['met'] = Variable<bool>(met.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $StudyGoalsTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StudyGoalsCompanion(')
          ..write('day: $day, ')
          ..write('goal: $goal, ')
          ..write('finished: $finished, ')
          ..write('met: $met, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExamsTable extends Exams with TableInfo<$ExamsTable, ExamRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => const CustomExpression('id = 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _examDateMeta = const VerificationMeta(
    'examDate',
  );
  @override
  late final GeneratedColumn<String> examDate = GeneratedColumn<String>(
    'exam_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deckIdsMeta = const VerificationMeta(
    'deckIds',
  );
  @override
  late final GeneratedColumn<String> deckIds = GeneratedColumn<String>(
    'deck_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ExamsTable.$converterupdatedAt);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    examDate,
    deckIds,
    updatedAt,
    dirty,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exams';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExamRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('exam_date')) {
      context.handle(
        _examDateMeta,
        examDate.isAcceptableOrUnknown(data['exam_date']!, _examDateMeta),
      );
    }
    if (data.containsKey('deck_ids')) {
      context.handle(
        _deckIdsMeta,
        deckIds.isAcceptableOrUnknown(data['deck_ids']!, _deckIdsMeta),
      );
    } else if (isInserting) {
      context.missing(_deckIdsMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExamRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      examDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exam_date'],
      ),
      deckIds: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deck_ids'],
      )!,
      updatedAt: $ExamsTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $ExamsTable createAlias(String alias) {
    return $ExamsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
}

class ExamRow extends DataClass implements Insertable<ExamRow> {
  final int id;

  /// The exam's day where the user was, as `2027-01-31`; null while off.
  final String? examDate;

  /// The chosen notes' ids, joined by commas; empty while off.
  final String deckIds;
  final DateTime updatedAt;
  final bool dirty;
  const ExamRow({
    required this.id,
    this.examDate,
    required this.deckIds,
    required this.updatedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || examDate != null) {
      map['exam_date'] = Variable<String>(examDate);
    }
    map['deck_ids'] = Variable<String>(deckIds);
    {
      map['updated_at'] = Variable<DateTime>(
        $ExamsTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  ExamsCompanion toCompanion(bool nullToAbsent) {
    return ExamsCompanion(
      id: Value(id),
      examDate: examDate == null && nullToAbsent
          ? const Value.absent()
          : Value(examDate),
      deckIds: Value(deckIds),
      updatedAt: Value(updatedAt),
      dirty: Value(dirty),
    );
  }

  factory ExamRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamRow(
      id: serializer.fromJson<int>(json['id']),
      examDate: serializer.fromJson<String?>(json['examDate']),
      deckIds: serializer.fromJson<String>(json['deckIds']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'examDate': serializer.toJson<String?>(examDate),
      'deckIds': serializer.toJson<String>(deckIds),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  ExamRow copyWith({
    int? id,
    Value<String?> examDate = const Value.absent(),
    String? deckIds,
    DateTime? updatedAt,
    bool? dirty,
  }) => ExamRow(
    id: id ?? this.id,
    examDate: examDate.present ? examDate.value : this.examDate,
    deckIds: deckIds ?? this.deckIds,
    updatedAt: updatedAt ?? this.updatedAt,
    dirty: dirty ?? this.dirty,
  );
  ExamRow copyWithCompanion(ExamsCompanion data) {
    return ExamRow(
      id: data.id.present ? data.id.value : this.id,
      examDate: data.examDate.present ? data.examDate.value : this.examDate,
      deckIds: data.deckIds.present ? data.deckIds.value : this.deckIds,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamRow(')
          ..write('id: $id, ')
          ..write('examDate: $examDate, ')
          ..write('deckIds: $deckIds, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, examDate, deckIds, updatedAt, dirty);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamRow &&
          other.id == this.id &&
          other.examDate == this.examDate &&
          other.deckIds == this.deckIds &&
          other.updatedAt == this.updatedAt &&
          other.dirty == this.dirty);
}

class ExamsCompanion extends UpdateCompanion<ExamRow> {
  final Value<int> id;
  final Value<String?> examDate;
  final Value<String> deckIds;
  final Value<DateTime> updatedAt;
  final Value<bool> dirty;
  const ExamsCompanion({
    this.id = const Value.absent(),
    this.examDate = const Value.absent(),
    this.deckIds = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.dirty = const Value.absent(),
  });
  ExamsCompanion.insert({
    this.id = const Value.absent(),
    this.examDate = const Value.absent(),
    required String deckIds,
    required DateTime updatedAt,
    this.dirty = const Value.absent(),
  }) : deckIds = Value(deckIds),
       updatedAt = Value(updatedAt);
  static Insertable<ExamRow> custom({
    Expression<int>? id,
    Expression<String>? examDate,
    Expression<String>? deckIds,
    Expression<DateTime>? updatedAt,
    Expression<bool>? dirty,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (examDate != null) 'exam_date': examDate,
      if (deckIds != null) 'deck_ids': deckIds,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (dirty != null) 'dirty': dirty,
    });
  }

  ExamsCompanion copyWith({
    Value<int>? id,
    Value<String?>? examDate,
    Value<String>? deckIds,
    Value<DateTime>? updatedAt,
    Value<bool>? dirty,
  }) {
    return ExamsCompanion(
      id: id ?? this.id,
      examDate: examDate ?? this.examDate,
      deckIds: deckIds ?? this.deckIds,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (examDate.present) {
      map['exam_date'] = Variable<String>(examDate.value);
    }
    if (deckIds.present) {
      map['deck_ids'] = Variable<String>(deckIds.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $ExamsTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamsCompanion(')
          ..write('id: $id, ')
          ..write('examDate: $examDate, ')
          ..write('deckIds: $deckIds, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }
}

class $ExamAccessTable extends ExamAccess
    with TableInfo<$ExamAccessTable, ExamAccessRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExamAccessTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => const CustomExpression('id = 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _openEarlyMeta = const VerificationMeta(
    'openEarly',
  );
  @override
  late final GeneratedColumn<bool> openEarly = GeneratedColumn<bool>(
    'open_early',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("open_early" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _plusMeta = const VerificationMeta('plus');
  @override
  late final GeneratedColumn<bool> plus = GeneratedColumn<bool>(
    'plus',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("plus" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [id, openEarly, plus];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exam_access';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExamAccessRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('open_early')) {
      context.handle(
        _openEarlyMeta,
        openEarly.isAcceptableOrUnknown(data['open_early']!, _openEarlyMeta),
      );
    }
    if (data.containsKey('plus')) {
      context.handle(
        _plusMeta,
        plus.isAcceptableOrUnknown(data['plus']!, _plusMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExamAccessRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExamAccessRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      openEarly: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}open_early'],
      )!,
      plus: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}plus'],
      )!,
    );
  }

  @override
  $ExamAccessTable createAlias(String alias) {
    return $ExamAccessTable(attachedDatabase, alias);
  }
}

class ExamAccessRow extends DataClass implements Insertable<ExamAccessRow> {
  final int id;
  final bool openEarly;
  final bool plus;
  const ExamAccessRow({
    required this.id,
    required this.openEarly,
    required this.plus,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['open_early'] = Variable<bool>(openEarly);
    map['plus'] = Variable<bool>(plus);
    return map;
  }

  ExamAccessCompanion toCompanion(bool nullToAbsent) {
    return ExamAccessCompanion(
      id: Value(id),
      openEarly: Value(openEarly),
      plus: Value(plus),
    );
  }

  factory ExamAccessRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExamAccessRow(
      id: serializer.fromJson<int>(json['id']),
      openEarly: serializer.fromJson<bool>(json['openEarly']),
      plus: serializer.fromJson<bool>(json['plus']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'openEarly': serializer.toJson<bool>(openEarly),
      'plus': serializer.toJson<bool>(plus),
    };
  }

  ExamAccessRow copyWith({int? id, bool? openEarly, bool? plus}) =>
      ExamAccessRow(
        id: id ?? this.id,
        openEarly: openEarly ?? this.openEarly,
        plus: plus ?? this.plus,
      );
  ExamAccessRow copyWithCompanion(ExamAccessCompanion data) {
    return ExamAccessRow(
      id: data.id.present ? data.id.value : this.id,
      openEarly: data.openEarly.present ? data.openEarly.value : this.openEarly,
      plus: data.plus.present ? data.plus.value : this.plus,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExamAccessRow(')
          ..write('id: $id, ')
          ..write('openEarly: $openEarly, ')
          ..write('plus: $plus')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, openEarly, plus);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamAccessRow &&
          other.id == this.id &&
          other.openEarly == this.openEarly &&
          other.plus == this.plus);
}

class ExamAccessCompanion extends UpdateCompanion<ExamAccessRow> {
  final Value<int> id;
  final Value<bool> openEarly;
  final Value<bool> plus;
  const ExamAccessCompanion({
    this.id = const Value.absent(),
    this.openEarly = const Value.absent(),
    this.plus = const Value.absent(),
  });
  ExamAccessCompanion.insert({
    this.id = const Value.absent(),
    this.openEarly = const Value.absent(),
    this.plus = const Value.absent(),
  });
  static Insertable<ExamAccessRow> custom({
    Expression<int>? id,
    Expression<bool>? openEarly,
    Expression<bool>? plus,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (openEarly != null) 'open_early': openEarly,
      if (plus != null) 'plus': plus,
    });
  }

  ExamAccessCompanion copyWith({
    Value<int>? id,
    Value<bool>? openEarly,
    Value<bool>? plus,
  }) {
    return ExamAccessCompanion(
      id: id ?? this.id,
      openEarly: openEarly ?? this.openEarly,
      plus: plus ?? this.plus,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (openEarly.present) {
      map['open_early'] = Variable<bool>(openEarly.value);
    }
    if (plus.present) {
      map['plus'] = Variable<bool>(plus.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExamAccessCompanion(')
          ..write('id: $id, ')
          ..write('openEarly: $openEarly, ')
          ..write('plus: $plus')
          ..write(')'))
        .toString();
  }
}

class $StudyTimeChoicesTable extends StudyTimeChoices
    with TableInfo<$StudyTimeChoicesTable, StudyTimeChoiceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StudyTimeChoicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    check: () => const CustomExpression('id = 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minutesMeta = const VerificationMeta(
    'minutes',
  );
  @override
  late final GeneratedColumn<int> minutes = GeneratedColumn<int>(
    'minutes',
    aliasedName,
    false,
    check: () => const CustomExpression(
      'minutes BETWEEN 10 AND 1440 AND minutes % 5 = 0',
    ),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> updatedAt =
      GeneratedColumn<DateTime>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($StudyTimeChoicesTable.$converterupdatedAt);
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [id, minutes, updatedAt, dirty];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'study_time_choices';
  @override
  VerificationContext validateIntegrity(
    Insertable<StudyTimeChoiceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('minutes')) {
      context.handle(
        _minutesMeta,
        minutes.isAcceptableOrUnknown(data['minutes']!, _minutesMeta),
      );
    } else if (isInserting) {
      context.missing(_minutesMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StudyTimeChoiceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StudyTimeChoiceRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      minutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minutes'],
      )!,
      updatedAt: $StudyTimeChoicesTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  $StudyTimeChoicesTable createAlias(String alias) {
    return $StudyTimeChoicesTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $converterupdatedAt =
      const StoredTime();
}

class StudyTimeChoiceRow extends DataClass
    implements Insertable<StudyTimeChoiceRow> {
  final int id;
  final int minutes;
  final DateTime updatedAt;
  final bool dirty;
  const StudyTimeChoiceRow({
    required this.id,
    required this.minutes,
    required this.updatedAt,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['minutes'] = Variable<int>(minutes);
    {
      map['updated_at'] = Variable<DateTime>(
        $StudyTimeChoicesTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  StudyTimeChoicesCompanion toCompanion(bool nullToAbsent) {
    return StudyTimeChoicesCompanion(
      id: Value(id),
      minutes: Value(minutes),
      updatedAt: Value(updatedAt),
      dirty: Value(dirty),
    );
  }

  factory StudyTimeChoiceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StudyTimeChoiceRow(
      id: serializer.fromJson<int>(json['id']),
      minutes: serializer.fromJson<int>(json['minutes']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'minutes': serializer.toJson<int>(minutes),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  StudyTimeChoiceRow copyWith({
    int? id,
    int? minutes,
    DateTime? updatedAt,
    bool? dirty,
  }) => StudyTimeChoiceRow(
    id: id ?? this.id,
    minutes: minutes ?? this.minutes,
    updatedAt: updatedAt ?? this.updatedAt,
    dirty: dirty ?? this.dirty,
  );
  StudyTimeChoiceRow copyWithCompanion(StudyTimeChoicesCompanion data) {
    return StudyTimeChoiceRow(
      id: data.id.present ? data.id.value : this.id,
      minutes: data.minutes.present ? data.minutes.value : this.minutes,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StudyTimeChoiceRow(')
          ..write('id: $id, ')
          ..write('minutes: $minutes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, minutes, updatedAt, dirty);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StudyTimeChoiceRow &&
          other.id == this.id &&
          other.minutes == this.minutes &&
          other.updatedAt == this.updatedAt &&
          other.dirty == this.dirty);
}

class StudyTimeChoicesCompanion extends UpdateCompanion<StudyTimeChoiceRow> {
  final Value<int> id;
  final Value<int> minutes;
  final Value<DateTime> updatedAt;
  final Value<bool> dirty;
  const StudyTimeChoicesCompanion({
    this.id = const Value.absent(),
    this.minutes = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.dirty = const Value.absent(),
  });
  StudyTimeChoicesCompanion.insert({
    this.id = const Value.absent(),
    required int minutes,
    required DateTime updatedAt,
    this.dirty = const Value.absent(),
  }) : minutes = Value(minutes),
       updatedAt = Value(updatedAt);
  static Insertable<StudyTimeChoiceRow> custom({
    Expression<int>? id,
    Expression<int>? minutes,
    Expression<DateTime>? updatedAt,
    Expression<bool>? dirty,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (minutes != null) 'minutes': minutes,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (dirty != null) 'dirty': dirty,
    });
  }

  StudyTimeChoicesCompanion copyWith({
    Value<int>? id,
    Value<int>? minutes,
    Value<DateTime>? updatedAt,
    Value<bool>? dirty,
  }) {
    return StudyTimeChoicesCompanion(
      id: id ?? this.id,
      minutes: minutes ?? this.minutes,
      updatedAt: updatedAt ?? this.updatedAt,
      dirty: dirty ?? this.dirty,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (minutes.present) {
      map['minutes'] = Variable<int>(minutes.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(
        $StudyTimeChoicesTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StudyTimeChoicesCompanion(')
          ..write('id: $id, ')
          ..write('minutes: $minutes, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }
}

class $MediaUploadsTable extends MediaUploads
    with TableInfo<$MediaUploadsTable, MediaUploadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaUploadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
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
    check: () => const CustomExpression("kind IN ('image', 'audio')"),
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
  static const VerificationMeta _byteSizeMeta = const VerificationMeta(
    'byteSize',
  );
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
    'byte_size',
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
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, DateTime> createdAt =
      GeneratedColumn<DateTime>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($MediaUploadsTable.$convertercreatedAt);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    mimeType,
    byteSize,
    sha256,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_uploads';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaUploadRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('byte_size')) {
      context.handle(
        _byteSizeMeta,
        byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_byteSizeMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MediaUploadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaUploadRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      byteSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_size'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      createdAt: $MediaUploadsTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime,
          data['${effectivePrefix}created_at'],
        )!,
      ),
    );
  }

  @override
  $MediaUploadsTable createAlias(String alias) {
    return $MediaUploadsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, DateTime> $convertercreatedAt =
      const StoredTime();
}

class MediaUploadRow extends DataClass implements Insertable<MediaUploadRow> {
  final String id;
  final String kind;
  final String mimeType;
  final int byteSize;
  final String sha256;
  final DateTime createdAt;
  const MediaUploadRow({
    required this.id,
    required this.kind,
    required this.mimeType,
    required this.byteSize,
    required this.sha256,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['mime_type'] = Variable<String>(mimeType);
    map['byte_size'] = Variable<int>(byteSize);
    map['sha256'] = Variable<String>(sha256);
    {
      map['created_at'] = Variable<DateTime>(
        $MediaUploadsTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    return map;
  }

  MediaUploadsCompanion toCompanion(bool nullToAbsent) {
    return MediaUploadsCompanion(
      id: Value(id),
      kind: Value(kind),
      mimeType: Value(mimeType),
      byteSize: Value(byteSize),
      sha256: Value(sha256),
      createdAt: Value(createdAt),
    );
  }

  factory MediaUploadRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaUploadRow(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      byteSize: serializer.fromJson<int>(json['byteSize']),
      sha256: serializer.fromJson<String>(json['sha256']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'mimeType': serializer.toJson<String>(mimeType),
      'byteSize': serializer.toJson<int>(byteSize),
      'sha256': serializer.toJson<String>(sha256),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  MediaUploadRow copyWith({
    String? id,
    String? kind,
    String? mimeType,
    int? byteSize,
    String? sha256,
    DateTime? createdAt,
  }) => MediaUploadRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    mimeType: mimeType ?? this.mimeType,
    byteSize: byteSize ?? this.byteSize,
    sha256: sha256 ?? this.sha256,
    createdAt: createdAt ?? this.createdAt,
  );
  MediaUploadRow copyWithCompanion(MediaUploadsCompanion data) {
    return MediaUploadRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      byteSize: data.byteSize.present ? data.byteSize.value : this.byteSize,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MediaUploadRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('mimeType: $mimeType, ')
          ..write('byteSize: $byteSize, ')
          ..write('sha256: $sha256, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, kind, mimeType, byteSize, sha256, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaUploadRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.mimeType == this.mimeType &&
          other.byteSize == this.byteSize &&
          other.sha256 == this.sha256 &&
          other.createdAt == this.createdAt);
}

class MediaUploadsCompanion extends UpdateCompanion<MediaUploadRow> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> mimeType;
  final Value<int> byteSize;
  final Value<String> sha256;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const MediaUploadsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaUploadsCompanion.insert({
    required String id,
    required String kind,
    required String mimeType,
    required int byteSize,
    required String sha256,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       mimeType = Value(mimeType),
       byteSize = Value(byteSize),
       sha256 = Value(sha256),
       createdAt = Value(createdAt);
  static Insertable<MediaUploadRow> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? mimeType,
    Expression<int>? byteSize,
    Expression<String>? sha256,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (mimeType != null) 'mime_type': mimeType,
      if (byteSize != null) 'byte_size': byteSize,
      if (sha256 != null) 'sha256': sha256,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaUploadsCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? mimeType,
    Value<int>? byteSize,
    Value<String>? sha256,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return MediaUploadsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      mimeType: mimeType ?? this.mimeType,
      byteSize: byteSize ?? this.byteSize,
      sha256: sha256 ?? this.sha256,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(
        $MediaUploadsTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MediaUploadsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('mimeType: $mimeType, ')
          ..write('byteSize: $byteSize, ')
          ..write('sha256: $sha256, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MediaDeletionsTable extends MediaDeletions
    with TableInfo<$MediaDeletionsTable, MediaDeletionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaDeletionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_deletions';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaDeletionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MediaDeletionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaDeletionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
    );
  }

  @override
  $MediaDeletionsTable createAlias(String alias) {
    return $MediaDeletionsTable(attachedDatabase, alias);
  }
}

class MediaDeletionRow extends DataClass
    implements Insertable<MediaDeletionRow> {
  final String id;
  const MediaDeletionRow({required this.id});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    return map;
  }

  MediaDeletionsCompanion toCompanion(bool nullToAbsent) {
    return MediaDeletionsCompanion(id: Value(id));
  }

  factory MediaDeletionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaDeletionRow(id: serializer.fromJson<String>(json['id']));
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'id': serializer.toJson<String>(id)};
  }

  MediaDeletionRow copyWith({String? id}) =>
      MediaDeletionRow(id: id ?? this.id);
  MediaDeletionRow copyWithCompanion(MediaDeletionsCompanion data) {
    return MediaDeletionRow(id: data.id.present ? data.id.value : this.id);
  }

  @override
  String toString() {
    return (StringBuffer('MediaDeletionRow(')
          ..write('id: $id')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => id.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaDeletionRow && other.id == this.id);
}

class MediaDeletionsCompanion extends UpdateCompanion<MediaDeletionRow> {
  final Value<String> id;
  final Value<int> rowid;
  const MediaDeletionsCompanion({
    this.id = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaDeletionsCompanion.insert({
    required String id,
    this.rowid = const Value.absent(),
  }) : id = Value(id);
  static Insertable<MediaDeletionRow> custom({
    Expression<String>? id,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaDeletionsCompanion copyWith({Value<String>? id, Value<int>? rowid}) {
    return MediaDeletionsCompanion(
      id: id ?? this.id,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MediaDeletionsCompanion(')
          ..write('id: $id, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $DecksTable decks = $DecksTable(this);
  late final $CardsTable cards = $CardsTable(this);
  late final $ReviewsTable reviews = $ReviewsTable(this);
  late final $CardMemoriesTable cardMemories = $CardMemoriesTable(this);
  late final $ScheduleModelsTable scheduleModels = $ScheduleModelsTable(this);
  late final $SyncStateTable syncState = $SyncStateTable(this);
  late final $StudySettingsTable studySettings = $StudySettingsTable(this);
  late final $StudyGoalsTable studyGoals = $StudyGoalsTable(this);
  late final $ExamsTable exams = $ExamsTable(this);
  late final $ExamAccessTable examAccess = $ExamAccessTable(this);
  late final $StudyTimeChoicesTable studyTimeChoices = $StudyTimeChoicesTable(
    this,
  );
  late final $MediaUploadsTable mediaUploads = $MediaUploadsTable(this);
  late final $MediaDeletionsTable mediaDeletions = $MediaDeletionsTable(this);
  late final Index decksUnsynced = Index(
    'decks_unsynced',
    'CREATE INDEX decks_unsynced ON decks (id) WHERE dirty',
  );
  late final Index cardsDeckIdCardKey = Index(
    'cards_deck_id_card_key',
    'CREATE INDEX cards_deck_id_card_key ON cards (deck_id, card_key) WHERE deleted_at IS NULL',
  );
  late final Index cardsDeckIdCreatedAt = Index(
    'cards_deck_id_created_at',
    'CREATE INDEX cards_deck_id_created_at ON cards (deck_id, created_at)',
  );
  late final Index cardsUnsynced = Index(
    'cards_unsynced',
    'CREATE INDEX cards_unsynced ON cards (id) WHERE dirty',
  );
  late final Index reviewsCardIdReviewedAt = Index(
    'reviews_card_id_reviewed_at',
    'CREATE INDEX reviews_card_id_reviewed_at ON reviews (card_id, reviewed_at)',
  );
  late final Index reviewsReviewedAt = Index(
    'reviews_reviewed_at',
    'CREATE INDEX reviews_reviewed_at ON reviews (reviewed_at)',
  );
  late final Index reviewsUnsynced = Index(
    'reviews_unsynced',
    'CREATE INDEX reviews_unsynced ON reviews (id) WHERE dirty',
  );
  late final Index cardMemoriesUnsynced = Index(
    'card_memories_unsynced',
    'CREATE INDEX card_memories_unsynced ON card_memories (card_id) WHERE dirty',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    decks,
    cards,
    reviews,
    cardMemories,
    scheduleModels,
    syncState,
    studySettings,
    studyGoals,
    exams,
    examAccess,
    studyTimeChoices,
    mediaUploads,
    mediaDeletions,
    decksUnsynced,
    cardsDeckIdCardKey,
    cardsDeckIdCreatedAt,
    cardsUnsynced,
    reviewsCardIdReviewedAt,
    reviewsReviewedAt,
    reviewsUnsynced,
    cardMemoriesUnsynced,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'decks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('cards', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'cards',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reviews', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'cards',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('card_memories', kind: UpdateKind.delete)],
    ),
  ]);
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$DecksTableCreateCompanionBuilder = DecksCompanion Function({
  required String id,
  required String name,
  Value<String> visibility,
  Value<DateTime?> publishedAt,
  Value<String> publication,
  Value<String?> description,
  Value<String?> icon,
  Value<String?> color,
  Value<String?> imageMediaId,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<bool> dirty,
  Value<int> rowid,
});
typedef $$DecksTableUpdateCompanionBuilder = DecksCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> visibility,
  Value<DateTime?> publishedAt,
  Value<String> publication,
  Value<String?> description,
  Value<String?> icon,
  Value<String?> color,
  Value<String?> imageMediaId,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<bool> dirty,
  Value<int> rowid,
});

final class $$DecksTableReferences
    extends BaseReferences<_$AppDatabase, $DecksTable, DeckRow> {
  $$DecksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CardsTable, List<CardRow>> _cardsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.cards,
    aliasName: 'decks__id__cards__deck_id',
  );

  $$CardsTableProcessedTableManager get cardsRefs {
    final manager = $$CardsTableTableManager(
      $_db,
      $_db.cards,
    ).filter((f) => f.deckId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_cardsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DecksTableFilterComposer extends Composer<_$AppDatabase, $DecksTable> {
  $$DecksTableFilterComposer({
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

  ColumnFilters<String> get visibility => $composableBuilder(
    column: $table.visibility,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, DateTime>
  get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get publication => $composableBuilder(
    column: $table.publication,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageMediaId => $composableBuilder(
    column: $table.imageMediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, DateTime> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> cardsRefs(
    Expression<bool> Function($$CardsTableFilterComposer f) f,
  ) {
    final $$CardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.deckId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableFilterComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DecksTableOrderingComposer
    extends Composer<_$AppDatabase, $DecksTable> {
  $$DecksTableOrderingComposer({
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

  ColumnOrderings<String> get visibility => $composableBuilder(
    column: $table.visibility,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get publishedAt => $composableBuilder(
    column: $table.publishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publication => $composableBuilder(
    column: $table.publication,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageMediaId => $composableBuilder(
    column: $table.imageMediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DecksTableAnnotationComposer
    extends Composer<_$AppDatabase, $DecksTable> {
  $$DecksTableAnnotationComposer({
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

  GeneratedColumn<String> get visibility => $composableBuilder(
    column: $table.visibility,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, DateTime> get publishedAt =>
      $composableBuilder(
        column: $table.publishedAt,
        builder: (column) => column,
      );

  GeneratedColumn<String> get publication => $composableBuilder(
    column: $table.publication,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get imageMediaId => $composableBuilder(
    column: $table.imageMediaId,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  Expression<T> cardsRefs<T extends Object>(
    Expression<T> Function($$CardsTableAnnotationComposer a) f,
  ) {
    final $$CardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.deckId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableAnnotationComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DecksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DecksTable,
          DeckRow,
          $$DecksTableFilterComposer,
          $$DecksTableOrderingComposer,
          $$DecksTableAnnotationComposer,
          $$DecksTableCreateCompanionBuilder,
          $$DecksTableUpdateCompanionBuilder,
          (DeckRow, $$DecksTableReferences),
          DeckRow,
          PrefetchHooks Function({bool cardsRefs})
        > {
  $$DecksTableTableManager(_$AppDatabase db, $DecksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DecksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DecksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DecksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> visibility = const Value.absent(),
                Value<DateTime?> publishedAt = const Value.absent(),
                Value<String> publication = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<String?> imageMediaId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DecksCompanion(
                id: id,
                name: name,
                visibility: visibility,
                publishedAt: publishedAt,
                publication: publication,
                description: description,
                icon: icon,
                color: color,
                imageMediaId: imageMediaId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> visibility = const Value.absent(),
                Value<DateTime?> publishedAt = const Value.absent(),
                Value<String> publication = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<String?> color = const Value.absent(),
                Value<String?> imageMediaId = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DecksCompanion.insert(
                id: id,
                name: name,
                visibility: visibility,
                publishedAt: publishedAt,
                publication: publication,
                description: description,
                icon: icon,
                color: color,
                imageMediaId: imageMediaId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DecksTable, DeckRow>(table),
                  $$DecksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({cardsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (cardsRefs) db.cards],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (cardsRefs)
                    await $_getPrefetchedDataByColumns<
                      DeckRow,
                      $DecksTable,
                      CardRow,
                      $CardsTable
                    >(
                      currentTable: table,
                      referencedTable: $$DecksTableReferences._cardsRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $$DecksTableReferences(db, table, p0).cardsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'deck_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$DecksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DecksTable,
      DeckRow,
      $$DecksTableFilterComposer,
      $$DecksTableOrderingComposer,
      $$DecksTableAnnotationComposer,
      $$DecksTableCreateCompanionBuilder,
      $$DecksTableUpdateCompanionBuilder,
      (DeckRow, $$DecksTableReferences),
      DeckRow,
      PrefetchHooks Function({bool cardsRefs})
    >;
typedef $$CardsTableCreateCompanionBuilder = CardsCompanion Function({
  required String id,
  required String deckId,
  required String front,
  required String back,
  required String cardKey,
  required String source,
  Value<String?> originDeckId,
  Value<String?> template,
  Value<int?> templateVersion,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<bool> dirty,
  Value<int> rowid,
});
typedef $$CardsTableUpdateCompanionBuilder = CardsCompanion Function({
  Value<String> id,
  Value<String> deckId,
  Value<String> front,
  Value<String> back,
  Value<String> cardKey,
  Value<String> source,
  Value<String?> originDeckId,
  Value<String?> template,
  Value<int?> templateVersion,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<bool> dirty,
  Value<int> rowid,
});

final class $$CardsTableReferences
    extends BaseReferences<_$AppDatabase, $CardsTable, CardRow> {
  $$CardsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DecksTable _deckIdTable(_$AppDatabase db) =>
      db.decks.createAlias('cards__deck_id__decks__id');

  $$DecksTableProcessedTableManager get deckId {
    final $_column = $_itemColumn<String>('deck_id')!;

    final manager = $$DecksTableTableManager(
      $_db,
      $_db.decks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_deckIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ReviewsTable, List<ReviewRow>> _reviewsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.reviews,
    aliasName: 'cards__id__reviews__card_id',
  );

  $$ReviewsTableProcessedTableManager get reviewsRefs {
    final manager = $$ReviewsTableTableManager(
      $_db,
      $_db.reviews,
    ).filter((f) => f.cardId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_reviewsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CardMemoriesTable, List<CardMemoryRow>>
  _cardMemoriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.cardMemories,
    aliasName: 'cards__id__card_memories__card_id',
  );

  $$CardMemoriesTableProcessedTableManager get cardMemoriesRefs {
    final manager = $$CardMemoriesTableTableManager(
      $_db,
      $_db.cardMemories,
    ).filter((f) => f.cardId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_cardMemoriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CardsTableFilterComposer extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableFilterComposer({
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

  ColumnFilters<String> get front => $composableBuilder(
    column: $table.front,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get back => $composableBuilder(
    column: $table.back,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardKey => $composableBuilder(
    column: $table.cardKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originDeckId => $composableBuilder(
    column: $table.originDeckId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get template => $composableBuilder(
    column: $table.template,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get templateVersion => $composableBuilder(
    column: $table.templateVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, DateTime> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  $$DecksTableFilterComposer get deckId {
    final $$DecksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.deckId,
      referencedTable: $db.decks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecksTableFilterComposer(
            $db: $db,
            $table: $db.decks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> reviewsRefs(
    Expression<bool> Function($$ReviewsTableFilterComposer f) f,
  ) {
    final $$ReviewsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reviews,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReviewsTableFilterComposer(
            $db: $db,
            $table: $db.reviews,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> cardMemoriesRefs(
    Expression<bool> Function($$CardMemoriesTableFilterComposer f) f,
  ) {
    final $$CardMemoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.cardMemories,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardMemoriesTableFilterComposer(
            $db: $db,
            $table: $db.cardMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CardsTableOrderingComposer
    extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableOrderingComposer({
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

  ColumnOrderings<String> get front => $composableBuilder(
    column: $table.front,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get back => $composableBuilder(
    column: $table.back,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardKey => $composableBuilder(
    column: $table.cardKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originDeckId => $composableBuilder(
    column: $table.originDeckId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get template => $composableBuilder(
    column: $table.template,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get templateVersion => $composableBuilder(
    column: $table.templateVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  $$DecksTableOrderingComposer get deckId {
    final $$DecksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.deckId,
      referencedTable: $db.decks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecksTableOrderingComposer(
            $db: $db,
            $table: $db.decks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CardsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get front =>
      $composableBuilder(column: $table.front, builder: (column) => column);

  GeneratedColumn<String> get back =>
      $composableBuilder(column: $table.back, builder: (column) => column);

  GeneratedColumn<String> get cardKey =>
      $composableBuilder(column: $table.cardKey, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get originDeckId => $composableBuilder(
    column: $table.originDeckId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get template =>
      $composableBuilder(column: $table.template, builder: (column) => column);

  GeneratedColumn<int> get templateVersion => $composableBuilder(
    column: $table.templateVersion,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  $$DecksTableAnnotationComposer get deckId {
    final $$DecksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.deckId,
      referencedTable: $db.decks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecksTableAnnotationComposer(
            $db: $db,
            $table: $db.decks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> reviewsRefs<T extends Object>(
    Expression<T> Function($$ReviewsTableAnnotationComposer a) f,
  ) {
    final $$ReviewsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reviews,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReviewsTableAnnotationComposer(
            $db: $db,
            $table: $db.reviews,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> cardMemoriesRefs<T extends Object>(
    Expression<T> Function($$CardMemoriesTableAnnotationComposer a) f,
  ) {
    final $$CardMemoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.cardMemories,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardMemoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.cardMemories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardsTable,
          CardRow,
          $$CardsTableFilterComposer,
          $$CardsTableOrderingComposer,
          $$CardsTableAnnotationComposer,
          $$CardsTableCreateCompanionBuilder,
          $$CardsTableUpdateCompanionBuilder,
          (CardRow, $$CardsTableReferences),
          CardRow,
          PrefetchHooks Function({
            bool deckId,
            bool reviewsRefs,
            bool cardMemoriesRefs,
          })
        > {
  $$CardsTableTableManager(_$AppDatabase db, $CardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> deckId = const Value.absent(),
                Value<String> front = const Value.absent(),
                Value<String> back = const Value.absent(),
                Value<String> cardKey = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> originDeckId = const Value.absent(),
                Value<String?> template = const Value.absent(),
                Value<int?> templateVersion = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardsCompanion(
                id: id,
                deckId: deckId,
                front: front,
                back: back,
                cardKey: cardKey,
                source: source,
                originDeckId: originDeckId,
                template: template,
                templateVersion: templateVersion,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String deckId,
                required String front,
                required String back,
                required String cardKey,
                required String source,
                Value<String?> originDeckId = const Value.absent(),
                Value<String?> template = const Value.absent(),
                Value<int?> templateVersion = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardsCompanion.insert(
                id: id,
                deckId: deckId,
                front: front,
                back: back,
                cardKey: cardKey,
                source: source,
                originDeckId: originDeckId,
                template: template,
                templateVersion: templateVersion,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardsTable, CardRow>(table),
                  $$CardsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                deckId = false,
                reviewsRefs = false,
                cardMemoriesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (reviewsRefs) db.reviews,
                    if (cardMemoriesRefs) db.cardMemories,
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
                        if (deckId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.deckId,
                            referencedTable: $$CardsTableReferences
                                ._deckIdTable(db),
                            referencedColumn: $$CardsTableReferences
                                ._deckIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (reviewsRefs)
                        await $_getPrefetchedDataByColumns<
                          CardRow,
                          $CardsTable,
                          ReviewRow,
                          $ReviewsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CardsTableReferences
                              ._reviewsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CardsTableReferences(db, table, p0).reviewsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'card_id',
                          typedResults: items,
                        ),
                      if (cardMemoriesRefs)
                        await $_getPrefetchedDataByColumns<
                          CardRow,
                          $CardsTable,
                          CardMemoryRow,
                          $CardMemoriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$CardsTableReferences
                              ._cardMemoriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CardsTableReferences(
                                db,
                                table,
                                p0,
                              ).cardMemoriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'card_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardsTable,
      CardRow,
      $$CardsTableFilterComposer,
      $$CardsTableOrderingComposer,
      $$CardsTableAnnotationComposer,
      $$CardsTableCreateCompanionBuilder,
      $$CardsTableUpdateCompanionBuilder,
      (CardRow, $$CardsTableReferences),
      CardRow,
      PrefetchHooks Function({
        bool deckId,
        bool reviewsRefs,
        bool cardMemoriesRefs,
      })
    >;
typedef $$ReviewsTableCreateCompanionBuilder = ReviewsCompanion Function({
  required String id,
  required String cardId,
  required String rating,
  required DateTime reviewedAt,
  required int durationMs,
  Value<double?> fuzzFactor,
  required DateTime updatedAt,
  Value<bool> dirty,
  Value<int> rowid,
});
typedef $$ReviewsTableUpdateCompanionBuilder = ReviewsCompanion Function({
  Value<String> id,
  Value<String> cardId,
  Value<String> rating,
  Value<DateTime> reviewedAt,
  Value<int> durationMs,
  Value<double?> fuzzFactor,
  Value<DateTime> updatedAt,
  Value<bool> dirty,
  Value<int> rowid,
});

final class $$ReviewsTableReferences
    extends BaseReferences<_$AppDatabase, $ReviewsTable, ReviewRow> {
  $$ReviewsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CardsTable _cardIdTable(_$AppDatabase db) =>
      db.cards.createAlias('reviews__card_id__cards__id');

  $$CardsTableProcessedTableManager get cardId {
    final $_column = $_itemColumn<String>('card_id')!;

    final manager = $$CardsTableTableManager(
      $_db,
      $_db.cards,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_cardIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReviewsTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableFilterComposer({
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

  ColumnFilters<String> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get reviewedAt =>
      $composableBuilder(
        column: $table.reviewedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fuzzFactor => $composableBuilder(
    column: $table.fuzzFactor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  $$CardsTableFilterComposer get cardId {
    final $$CardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableFilterComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableOrderingComposer({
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

  ColumnOrderings<String> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fuzzFactor => $composableBuilder(
    column: $table.fuzzFactor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  $$CardsTableOrderingComposer get cardId {
    final $$CardsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableOrderingComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get reviewedAt =>
      $composableBuilder(
        column: $table.reviewedAt,
        builder: (column) => column,
      );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get fuzzFactor => $composableBuilder(
    column: $table.fuzzFactor,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  $$CardsTableAnnotationComposer get cardId {
    final $$CardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableAnnotationComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewsTable,
          ReviewRow,
          $$ReviewsTableFilterComposer,
          $$ReviewsTableOrderingComposer,
          $$ReviewsTableAnnotationComposer,
          $$ReviewsTableCreateCompanionBuilder,
          $$ReviewsTableUpdateCompanionBuilder,
          (ReviewRow, $$ReviewsTableReferences),
          ReviewRow,
          PrefetchHooks Function({bool cardId})
        > {
  $$ReviewsTableTableManager(_$AppDatabase db, $ReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> cardId = const Value.absent(),
                Value<String> rating = const Value.absent(),
                Value<DateTime> reviewedAt = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<double?> fuzzFactor = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion(
                id: id,
                cardId: cardId,
                rating: rating,
                reviewedAt: reviewedAt,
                durationMs: durationMs,
                fuzzFactor: fuzzFactor,
                updatedAt: updatedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String cardId,
                required String rating,
                required DateTime reviewedAt,
                required int durationMs,
                Value<double?> fuzzFactor = const Value.absent(),
                required DateTime updatedAt,
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion.insert(
                id: id,
                cardId: cardId,
                rating: rating,
                reviewedAt: reviewedAt,
                durationMs: durationMs,
                fuzzFactor: fuzzFactor,
                updatedAt: updatedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReviewsTable, ReviewRow>(table),
                  $$ReviewsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({cardId = false}) {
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
                    if (cardId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.cardId,
                        referencedTable: $$ReviewsTableReferences._cardIdTable(
                          db,
                        ),
                        referencedColumn: $$ReviewsTableReferences
                            ._cardIdTable(db)
                            .id,
                      ) as T;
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

typedef $$ReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewsTable,
      ReviewRow,
      $$ReviewsTableFilterComposer,
      $$ReviewsTableOrderingComposer,
      $$ReviewsTableAnnotationComposer,
      $$ReviewsTableCreateCompanionBuilder,
      $$ReviewsTableUpdateCompanionBuilder,
      (ReviewRow, $$ReviewsTableReferences),
      ReviewRow,
      PrefetchHooks Function({bool cardId})
    >;
typedef $$CardMemoriesTableCreateCompanionBuilder =
    CardMemoriesCompanion Function({
      required String cardId,
      required int model,
      required double stability,
      Value<double?> stabilityFast,
      required double difficulty,
      required DateTime lastReview,
      required DateTime due,
      required int reviewCount,
      required DateTime updatedAt,
      Value<bool> dirty,
      Value<int> rowid,
    });
typedef $$CardMemoriesTableUpdateCompanionBuilder =
    CardMemoriesCompanion Function({
      Value<String> cardId,
      Value<int> model,
      Value<double> stability,
      Value<double?> stabilityFast,
      Value<double> difficulty,
      Value<DateTime> lastReview,
      Value<DateTime> due,
      Value<int> reviewCount,
      Value<DateTime> updatedAt,
      Value<bool> dirty,
      Value<int> rowid,
    });

final class $$CardMemoriesTableReferences
    extends BaseReferences<_$AppDatabase, $CardMemoriesTable, CardMemoryRow> {
  $$CardMemoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CardsTable _cardIdTable(_$AppDatabase db) =>
      db.cards.createAlias('card_memories__card_id__cards__id');

  $$CardsTableProcessedTableManager get cardId {
    final $_column = $_itemColumn<String>('card_id')!;

    final manager = $$CardsTableTableManager(
      $_db,
      $_db.cards,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_cardIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CardMemoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CardMemoriesTable> {
  $$CardMemoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get stability => $composableBuilder(
    column: $table.stability,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get stabilityFast => $composableBuilder(
    column: $table.stabilityFast,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get lastReview =>
      $composableBuilder(
        column: $table.lastReview,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get due =>
      $composableBuilder(
        column: $table.due,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get reviewCount => $composableBuilder(
    column: $table.reviewCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  $$CardsTableFilterComposer get cardId {
    final $$CardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableFilterComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CardMemoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CardMemoriesTable> {
  $$CardMemoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get stability => $composableBuilder(
    column: $table.stability,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get stabilityFast => $composableBuilder(
    column: $table.stabilityFast,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastReview => $composableBuilder(
    column: $table.lastReview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get due => $composableBuilder(
    column: $table.due,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reviewCount => $composableBuilder(
    column: $table.reviewCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  $$CardsTableOrderingComposer get cardId {
    final $$CardsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableOrderingComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CardMemoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CardMemoriesTable> {
  $$CardMemoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<double> get stability =>
      $composableBuilder(column: $table.stability, builder: (column) => column);

  GeneratedColumn<double> get stabilityFast => $composableBuilder(
    column: $table.stabilityFast,
    builder: (column) => column,
  );

  GeneratedColumn<double> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get lastReview =>
      $composableBuilder(
        column: $table.lastReview,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get due =>
      $composableBuilder(column: $table.due, builder: (column) => column);

  GeneratedColumn<int> get reviewCount => $composableBuilder(
    column: $table.reviewCount,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  $$CardsTableAnnotationComposer get cardId {
    final $$CardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableAnnotationComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CardMemoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardMemoriesTable,
          CardMemoryRow,
          $$CardMemoriesTableFilterComposer,
          $$CardMemoriesTableOrderingComposer,
          $$CardMemoriesTableAnnotationComposer,
          $$CardMemoriesTableCreateCompanionBuilder,
          $$CardMemoriesTableUpdateCompanionBuilder,
          (CardMemoryRow, $$CardMemoriesTableReferences),
          CardMemoryRow,
          PrefetchHooks Function({bool cardId})
        > {
  $$CardMemoriesTableTableManager(_$AppDatabase db, $CardMemoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CardMemoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CardMemoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CardMemoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cardId = const Value.absent(),
                Value<int> model = const Value.absent(),
                Value<double> stability = const Value.absent(),
                Value<double?> stabilityFast = const Value.absent(),
                Value<double> difficulty = const Value.absent(),
                Value<DateTime> lastReview = const Value.absent(),
                Value<DateTime> due = const Value.absent(),
                Value<int> reviewCount = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardMemoriesCompanion(
                cardId: cardId,
                model: model,
                stability: stability,
                stabilityFast: stabilityFast,
                difficulty: difficulty,
                lastReview: lastReview,
                due: due,
                reviewCount: reviewCount,
                updatedAt: updatedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cardId,
                required int model,
                required double stability,
                Value<double?> stabilityFast = const Value.absent(),
                required double difficulty,
                required DateTime lastReview,
                required DateTime due,
                required int reviewCount,
                required DateTime updatedAt,
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardMemoriesCompanion.insert(
                cardId: cardId,
                model: model,
                stability: stability,
                stabilityFast: stabilityFast,
                difficulty: difficulty,
                lastReview: lastReview,
                due: due,
                reviewCount: reviewCount,
                updatedAt: updatedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardMemoriesTable, CardMemoryRow>(table),
                  $$CardMemoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({cardId = false}) {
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
                    if (cardId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.cardId,
                        referencedTable: $$CardMemoriesTableReferences
                            ._cardIdTable(db),
                        referencedColumn: $$CardMemoriesTableReferences
                            ._cardIdTable(db)
                            .id,
                      ) as T;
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

typedef $$CardMemoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardMemoriesTable,
      CardMemoryRow,
      $$CardMemoriesTableFilterComposer,
      $$CardMemoriesTableOrderingComposer,
      $$CardMemoriesTableAnnotationComposer,
      $$CardMemoriesTableCreateCompanionBuilder,
      $$CardMemoriesTableUpdateCompanionBuilder,
      (CardMemoryRow, $$CardMemoriesTableReferences),
      CardMemoryRow,
      PrefetchHooks Function({bool cardId})
    >;
typedef $$ScheduleModelsTableCreateCompanionBuilder =
    ScheduleModelsCompanion Function({
      required DateTime since,
      required int model,
      Value<int> rowid,
    });
typedef $$ScheduleModelsTableUpdateCompanionBuilder =
    ScheduleModelsCompanion Function({
      Value<DateTime> since,
      Value<int> model,
      Value<int> rowid,
    });

class $$ScheduleModelsTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduleModelsTable> {
  $$ScheduleModelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get since =>
      $composableBuilder(
        column: $table.since,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScheduleModelsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduleModelsTable> {
  $$ScheduleModelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get since => $composableBuilder(
    column: $table.since,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScheduleModelsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduleModelsTable> {
  $$ScheduleModelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<DateTime, DateTime> get since =>
      $composableBuilder(column: $table.since, builder: (column) => column);

  GeneratedColumn<int> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);
}

class $$ScheduleModelsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScheduleModelsTable,
          ScheduleModelRow,
          $$ScheduleModelsTableFilterComposer,
          $$ScheduleModelsTableOrderingComposer,
          $$ScheduleModelsTableAnnotationComposer,
          $$ScheduleModelsTableCreateCompanionBuilder,
          $$ScheduleModelsTableUpdateCompanionBuilder,
          (
            ScheduleModelRow,
            BaseReferences<
              _$AppDatabase,
              $ScheduleModelsTable,
              ScheduleModelRow
            >,
          ),
          ScheduleModelRow,
          PrefetchHooks Function()
        > {
  $$ScheduleModelsTableTableManager(
    _$AppDatabase db,
    $ScheduleModelsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduleModelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScheduleModelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScheduleModelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<DateTime> since = const Value.absent(),
                Value<int> model = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScheduleModelsCompanion(
                since: since,
                model: model,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime since,
                required int model,
                Value<int> rowid = const Value.absent(),
              }) => ScheduleModelsCompanion.insert(
                since: since,
                model: model,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScheduleModelsTable, ScheduleModelRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ScheduleModelsTable,
                    ScheduleModelRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScheduleModelsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScheduleModelsTable,
      ScheduleModelRow,
      $$ScheduleModelsTableFilterComposer,
      $$ScheduleModelsTableOrderingComposer,
      $$ScheduleModelsTableAnnotationComposer,
      $$ScheduleModelsTableCreateCompanionBuilder,
      $$ScheduleModelsTableUpdateCompanionBuilder,
      (
        ScheduleModelRow,
        BaseReferences<_$AppDatabase, $ScheduleModelsTable, ScheduleModelRow>,
      ),
      ScheduleModelRow,
      PrefetchHooks Function()
    >;
typedef $$SyncStateTableCreateCompanionBuilder = SyncStateCompanion Function({
  Value<int> id,
  required String owner,
  required int decksRevision,
  required int cardsRevision,
  required int reviewsRevision,
  Value<int> studyGoalsRevision,
});
typedef $$SyncStateTableUpdateCompanionBuilder = SyncStateCompanion Function({
  Value<int> id,
  Value<String> owner,
  Value<int> decksRevision,
  Value<int> cardsRevision,
  Value<int> reviewsRevision,
  Value<int> studyGoalsRevision,
});

class $$SyncStateTableFilterComposer
    extends Composer<_$AppDatabase, $SyncStateTable> {
  $$SyncStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get owner => $composableBuilder(
    column: $table.owner,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get decksRevision => $composableBuilder(
    column: $table.decksRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cardsRevision => $composableBuilder(
    column: $table.cardsRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reviewsRevision => $composableBuilder(
    column: $table.reviewsRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get studyGoalsRevision => $composableBuilder(
    column: $table.studyGoalsRevision,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncStateTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncStateTable> {
  $$SyncStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get owner => $composableBuilder(
    column: $table.owner,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get decksRevision => $composableBuilder(
    column: $table.decksRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cardsRevision => $composableBuilder(
    column: $table.cardsRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reviewsRevision => $composableBuilder(
    column: $table.reviewsRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get studyGoalsRevision => $composableBuilder(
    column: $table.studyGoalsRevision,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncStateTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncStateTable> {
  $$SyncStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get owner =>
      $composableBuilder(column: $table.owner, builder: (column) => column);

  GeneratedColumn<int> get decksRevision => $composableBuilder(
    column: $table.decksRevision,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cardsRevision => $composableBuilder(
    column: $table.cardsRevision,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reviewsRevision => $composableBuilder(
    column: $table.reviewsRevision,
    builder: (column) => column,
  );

  GeneratedColumn<int> get studyGoalsRevision => $composableBuilder(
    column: $table.studyGoalsRevision,
    builder: (column) => column,
  );
}

class $$SyncStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncStateTable,
          SyncStateRow,
          $$SyncStateTableFilterComposer,
          $$SyncStateTableOrderingComposer,
          $$SyncStateTableAnnotationComposer,
          $$SyncStateTableCreateCompanionBuilder,
          $$SyncStateTableUpdateCompanionBuilder,
          (
            SyncStateRow,
            BaseReferences<_$AppDatabase, $SyncStateTable, SyncStateRow>,
          ),
          SyncStateRow,
          PrefetchHooks Function()
        > {
  $$SyncStateTableTableManager(_$AppDatabase db, $SyncStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> owner = const Value.absent(),
                Value<int> decksRevision = const Value.absent(),
                Value<int> cardsRevision = const Value.absent(),
                Value<int> reviewsRevision = const Value.absent(),
                Value<int> studyGoalsRevision = const Value.absent(),
              }) => SyncStateCompanion(
                id: id,
                owner: owner,
                decksRevision: decksRevision,
                cardsRevision: cardsRevision,
                reviewsRevision: reviewsRevision,
                studyGoalsRevision: studyGoalsRevision,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String owner,
                required int decksRevision,
                required int cardsRevision,
                required int reviewsRevision,
                Value<int> studyGoalsRevision = const Value.absent(),
              }) => SyncStateCompanion.insert(
                id: id,
                owner: owner,
                decksRevision: decksRevision,
                cardsRevision: cardsRevision,
                reviewsRevision: reviewsRevision,
                studyGoalsRevision: studyGoalsRevision,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncStateTable, SyncStateRow>(table),
                  BaseReferences<_$AppDatabase, $SyncStateTable, SyncStateRow>(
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

typedef $$SyncStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncStateTable,
      SyncStateRow,
      $$SyncStateTableFilterComposer,
      $$SyncStateTableOrderingComposer,
      $$SyncStateTableAnnotationComposer,
      $$SyncStateTableCreateCompanionBuilder,
      $$SyncStateTableUpdateCompanionBuilder,
      (
        SyncStateRow,
        BaseReferences<_$AppDatabase, $SyncStateTable, SyncStateRow>,
      ),
      SyncStateRow,
      PrefetchHooks Function()
    >;
typedef $$StudySettingsTableCreateCompanionBuilder =
    StudySettingsCompanion Function({
      Value<int> id,
      required int dailyMinutes,
      required DateTime updatedAt,
      Value<bool> dirty,
    });
typedef $$StudySettingsTableUpdateCompanionBuilder =
    StudySettingsCompanion Function({
      Value<int> id,
      Value<int> dailyMinutes,
      Value<DateTime> updatedAt,
      Value<bool> dirty,
    });

class $$StudySettingsTableFilterComposer
    extends Composer<_$AppDatabase, $StudySettingsTable> {
  $$StudySettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dailyMinutes => $composableBuilder(
    column: $table.dailyMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StudySettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $StudySettingsTable> {
  $$StudySettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dailyMinutes => $composableBuilder(
    column: $table.dailyMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StudySettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $StudySettingsTable> {
  $$StudySettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get dailyMinutes => $composableBuilder(
    column: $table.dailyMinutes,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);
}

class $$StudySettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StudySettingsTable,
          StudySettingsRow,
          $$StudySettingsTableFilterComposer,
          $$StudySettingsTableOrderingComposer,
          $$StudySettingsTableAnnotationComposer,
          $$StudySettingsTableCreateCompanionBuilder,
          $$StudySettingsTableUpdateCompanionBuilder,
          (
            StudySettingsRow,
            BaseReferences<
              _$AppDatabase,
              $StudySettingsTable,
              StudySettingsRow
            >,
          ),
          StudySettingsRow,
          PrefetchHooks Function()
        > {
  $$StudySettingsTableTableManager(_$AppDatabase db, $StudySettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StudySettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StudySettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StudySettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> dailyMinutes = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
              }) => StudySettingsCompanion(
                id: id,
                dailyMinutes: dailyMinutes,
                updatedAt: updatedAt,
                dirty: dirty,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int dailyMinutes,
                required DateTime updatedAt,
                Value<bool> dirty = const Value.absent(),
              }) => StudySettingsCompanion.insert(
                id: id,
                dailyMinutes: dailyMinutes,
                updatedAt: updatedAt,
                dirty: dirty,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StudySettingsTable, StudySettingsRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $StudySettingsTable,
                    StudySettingsRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StudySettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StudySettingsTable,
      StudySettingsRow,
      $$StudySettingsTableFilterComposer,
      $$StudySettingsTableOrderingComposer,
      $$StudySettingsTableAnnotationComposer,
      $$StudySettingsTableCreateCompanionBuilder,
      $$StudySettingsTableUpdateCompanionBuilder,
      (
        StudySettingsRow,
        BaseReferences<_$AppDatabase, $StudySettingsTable, StudySettingsRow>,
      ),
      StudySettingsRow,
      PrefetchHooks Function()
    >;
typedef $$StudyGoalsTableCreateCompanionBuilder = StudyGoalsCompanion Function({
  required String day,
  required int goal,
  required int finished,
  required bool met,
  required DateTime updatedAt,
  Value<bool> dirty,
  Value<int> rowid,
});
typedef $$StudyGoalsTableUpdateCompanionBuilder = StudyGoalsCompanion Function({
  Value<String> day,
  Value<int> goal,
  Value<int> finished,
  Value<bool> met,
  Value<DateTime> updatedAt,
  Value<bool> dirty,
  Value<int> rowid,
});

class $$StudyGoalsTableFilterComposer
    extends Composer<_$AppDatabase, $StudyGoalsTable> {
  $$StudyGoalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get goal => $composableBuilder(
    column: $table.goal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get finished => $composableBuilder(
    column: $table.finished,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get met => $composableBuilder(
    column: $table.met,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StudyGoalsTableOrderingComposer
    extends Composer<_$AppDatabase, $StudyGoalsTable> {
  $$StudyGoalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get goal => $composableBuilder(
    column: $table.goal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get finished => $composableBuilder(
    column: $table.finished,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get met => $composableBuilder(
    column: $table.met,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StudyGoalsTableAnnotationComposer
    extends Composer<_$AppDatabase, $StudyGoalsTable> {
  $$StudyGoalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get goal =>
      $composableBuilder(column: $table.goal, builder: (column) => column);

  GeneratedColumn<int> get finished =>
      $composableBuilder(column: $table.finished, builder: (column) => column);

  GeneratedColumn<bool> get met =>
      $composableBuilder(column: $table.met, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);
}

class $$StudyGoalsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StudyGoalsTable,
          StudyGoalRow,
          $$StudyGoalsTableFilterComposer,
          $$StudyGoalsTableOrderingComposer,
          $$StudyGoalsTableAnnotationComposer,
          $$StudyGoalsTableCreateCompanionBuilder,
          $$StudyGoalsTableUpdateCompanionBuilder,
          (
            StudyGoalRow,
            BaseReferences<_$AppDatabase, $StudyGoalsTable, StudyGoalRow>,
          ),
          StudyGoalRow,
          PrefetchHooks Function()
        > {
  $$StudyGoalsTableTableManager(_$AppDatabase db, $StudyGoalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StudyGoalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StudyGoalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StudyGoalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<int> goal = const Value.absent(),
                Value<int> finished = const Value.absent(),
                Value<bool> met = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StudyGoalsCompanion(
                day: day,
                goal: goal,
                finished: finished,
                met: met,
                updatedAt: updatedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                required int goal,
                required int finished,
                required bool met,
                required DateTime updatedAt,
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StudyGoalsCompanion.insert(
                day: day,
                goal: goal,
                finished: finished,
                met: met,
                updatedAt: updatedAt,
                dirty: dirty,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StudyGoalsTable, StudyGoalRow>(table),
                  BaseReferences<_$AppDatabase, $StudyGoalsTable, StudyGoalRow>(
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

typedef $$StudyGoalsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StudyGoalsTable,
      StudyGoalRow,
      $$StudyGoalsTableFilterComposer,
      $$StudyGoalsTableOrderingComposer,
      $$StudyGoalsTableAnnotationComposer,
      $$StudyGoalsTableCreateCompanionBuilder,
      $$StudyGoalsTableUpdateCompanionBuilder,
      (
        StudyGoalRow,
        BaseReferences<_$AppDatabase, $StudyGoalsTable, StudyGoalRow>,
      ),
      StudyGoalRow,
      PrefetchHooks Function()
    >;
typedef $$ExamsTableCreateCompanionBuilder = ExamsCompanion Function({
  Value<int> id,
  Value<String?> examDate,
  required String deckIds,
  required DateTime updatedAt,
  Value<bool> dirty,
});
typedef $$ExamsTableUpdateCompanionBuilder = ExamsCompanion Function({
  Value<int> id,
  Value<String?> examDate,
  Value<String> deckIds,
  Value<DateTime> updatedAt,
  Value<bool> dirty,
});

class $$ExamsTableFilterComposer extends Composer<_$AppDatabase, $ExamsTable> {
  $$ExamsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get examDate => $composableBuilder(
    column: $table.examDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deckIds => $composableBuilder(
    column: $table.deckIds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExamsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamsTable> {
  $$ExamsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get examDate => $composableBuilder(
    column: $table.examDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deckIds => $composableBuilder(
    column: $table.deckIds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExamsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamsTable> {
  $$ExamsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get examDate =>
      $composableBuilder(column: $table.examDate, builder: (column) => column);

  GeneratedColumn<String> get deckIds =>
      $composableBuilder(column: $table.deckIds, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);
}

class $$ExamsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExamsTable,
          ExamRow,
          $$ExamsTableFilterComposer,
          $$ExamsTableOrderingComposer,
          $$ExamsTableAnnotationComposer,
          $$ExamsTableCreateCompanionBuilder,
          $$ExamsTableUpdateCompanionBuilder,
          (ExamRow, BaseReferences<_$AppDatabase, $ExamsTable, ExamRow>),
          ExamRow,
          PrefetchHooks Function()
        > {
  $$ExamsTableTableManager(_$AppDatabase db, $ExamsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> examDate = const Value.absent(),
                Value<String> deckIds = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
              }) => ExamsCompanion(
                id: id,
                examDate: examDate,
                deckIds: deckIds,
                updatedAt: updatedAt,
                dirty: dirty,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> examDate = const Value.absent(),
                required String deckIds,
                required DateTime updatedAt,
                Value<bool> dirty = const Value.absent(),
              }) => ExamsCompanion.insert(
                id: id,
                examDate: examDate,
                deckIds: deckIds,
                updatedAt: updatedAt,
                dirty: dirty,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExamsTable, ExamRow>(table),
                  BaseReferences<_$AppDatabase, $ExamsTable, ExamRow>(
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

typedef $$ExamsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExamsTable,
      ExamRow,
      $$ExamsTableFilterComposer,
      $$ExamsTableOrderingComposer,
      $$ExamsTableAnnotationComposer,
      $$ExamsTableCreateCompanionBuilder,
      $$ExamsTableUpdateCompanionBuilder,
      (ExamRow, BaseReferences<_$AppDatabase, $ExamsTable, ExamRow>),
      ExamRow,
      PrefetchHooks Function()
    >;
typedef $$ExamAccessTableCreateCompanionBuilder = ExamAccessCompanion Function({
  Value<int> id,
  Value<bool> openEarly,
  Value<bool> plus,
});
typedef $$ExamAccessTableUpdateCompanionBuilder = ExamAccessCompanion Function({
  Value<int> id,
  Value<bool> openEarly,
  Value<bool> plus,
});

class $$ExamAccessTableFilterComposer
    extends Composer<_$AppDatabase, $ExamAccessTable> {
  $$ExamAccessTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get openEarly => $composableBuilder(
    column: $table.openEarly,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get plus => $composableBuilder(
    column: $table.plus,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExamAccessTableOrderingComposer
    extends Composer<_$AppDatabase, $ExamAccessTable> {
  $$ExamAccessTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get openEarly => $composableBuilder(
    column: $table.openEarly,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get plus => $composableBuilder(
    column: $table.plus,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExamAccessTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExamAccessTable> {
  $$ExamAccessTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get openEarly =>
      $composableBuilder(column: $table.openEarly, builder: (column) => column);

  GeneratedColumn<bool> get plus =>
      $composableBuilder(column: $table.plus, builder: (column) => column);
}

class $$ExamAccessTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExamAccessTable,
          ExamAccessRow,
          $$ExamAccessTableFilterComposer,
          $$ExamAccessTableOrderingComposer,
          $$ExamAccessTableAnnotationComposer,
          $$ExamAccessTableCreateCompanionBuilder,
          $$ExamAccessTableUpdateCompanionBuilder,
          (
            ExamAccessRow,
            BaseReferences<_$AppDatabase, $ExamAccessTable, ExamAccessRow>,
          ),
          ExamAccessRow,
          PrefetchHooks Function()
        > {
  $$ExamAccessTableTableManager(_$AppDatabase db, $ExamAccessTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExamAccessTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExamAccessTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExamAccessTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<bool> openEarly = const Value.absent(),
            Value<bool> plus = const Value.absent(),
          }) => ExamAccessCompanion(id: id, openEarly: openEarly, plus: plus),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> openEarly = const Value.absent(),
                Value<bool> plus = const Value.absent(),
              }) => ExamAccessCompanion.insert(
                id: id,
                openEarly: openEarly,
                plus: plus,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExamAccessTable, ExamAccessRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ExamAccessTable,
                    ExamAccessRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExamAccessTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExamAccessTable,
      ExamAccessRow,
      $$ExamAccessTableFilterComposer,
      $$ExamAccessTableOrderingComposer,
      $$ExamAccessTableAnnotationComposer,
      $$ExamAccessTableCreateCompanionBuilder,
      $$ExamAccessTableUpdateCompanionBuilder,
      (
        ExamAccessRow,
        BaseReferences<_$AppDatabase, $ExamAccessTable, ExamAccessRow>,
      ),
      ExamAccessRow,
      PrefetchHooks Function()
    >;
typedef $$StudyTimeChoicesTableCreateCompanionBuilder =
    StudyTimeChoicesCompanion Function({
      Value<int> id,
      required int minutes,
      required DateTime updatedAt,
      Value<bool> dirty,
    });
typedef $$StudyTimeChoicesTableUpdateCompanionBuilder =
    StudyTimeChoicesCompanion Function({
      Value<int> id,
      Value<int> minutes,
      Value<DateTime> updatedAt,
      Value<bool> dirty,
    });

class $$StudyTimeChoicesTableFilterComposer
    extends Composer<_$AppDatabase, $StudyTimeChoicesTable> {
  $$StudyTimeChoicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minutes => $composableBuilder(
    column: $table.minutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StudyTimeChoicesTableOrderingComposer
    extends Composer<_$AppDatabase, $StudyTimeChoicesTable> {
  $$StudyTimeChoicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minutes => $composableBuilder(
    column: $table.minutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StudyTimeChoicesTableAnnotationComposer
    extends Composer<_$AppDatabase, $StudyTimeChoicesTable> {
  $$StudyTimeChoicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get minutes =>
      $composableBuilder(column: $table.minutes, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);
}

class $$StudyTimeChoicesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StudyTimeChoicesTable,
          StudyTimeChoiceRow,
          $$StudyTimeChoicesTableFilterComposer,
          $$StudyTimeChoicesTableOrderingComposer,
          $$StudyTimeChoicesTableAnnotationComposer,
          $$StudyTimeChoicesTableCreateCompanionBuilder,
          $$StudyTimeChoicesTableUpdateCompanionBuilder,
          (
            StudyTimeChoiceRow,
            BaseReferences<
              _$AppDatabase,
              $StudyTimeChoicesTable,
              StudyTimeChoiceRow
            >,
          ),
          StudyTimeChoiceRow,
          PrefetchHooks Function()
        > {
  $$StudyTimeChoicesTableTableManager(
    _$AppDatabase db,
    $StudyTimeChoicesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StudyTimeChoicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StudyTimeChoicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StudyTimeChoicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> minutes = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
              }) => StudyTimeChoicesCompanion(
                id: id,
                minutes: minutes,
                updatedAt: updatedAt,
                dirty: dirty,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int minutes,
                required DateTime updatedAt,
                Value<bool> dirty = const Value.absent(),
              }) => StudyTimeChoicesCompanion.insert(
                id: id,
                minutes: minutes,
                updatedAt: updatedAt,
                dirty: dirty,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StudyTimeChoicesTable, StudyTimeChoiceRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $StudyTimeChoicesTable,
                    StudyTimeChoiceRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StudyTimeChoicesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StudyTimeChoicesTable,
      StudyTimeChoiceRow,
      $$StudyTimeChoicesTableFilterComposer,
      $$StudyTimeChoicesTableOrderingComposer,
      $$StudyTimeChoicesTableAnnotationComposer,
      $$StudyTimeChoicesTableCreateCompanionBuilder,
      $$StudyTimeChoicesTableUpdateCompanionBuilder,
      (
        StudyTimeChoiceRow,
        BaseReferences<
          _$AppDatabase,
          $StudyTimeChoicesTable,
          StudyTimeChoiceRow
        >,
      ),
      StudyTimeChoiceRow,
      PrefetchHooks Function()
    >;
typedef $$MediaUploadsTableCreateCompanionBuilder =
    MediaUploadsCompanion Function({
      required String id,
      required String kind,
      required String mimeType,
      required int byteSize,
      required String sha256,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$MediaUploadsTableUpdateCompanionBuilder =
    MediaUploadsCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String> mimeType,
      Value<int> byteSize,
      Value<String> sha256,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$MediaUploadsTableFilterComposer
    extends Composer<_$AppDatabase, $MediaUploadsTable> {
  $$MediaUploadsTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, DateTime> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$MediaUploadsTableOrderingComposer
    extends Composer<_$AppDatabase, $MediaUploadsTable> {
  $$MediaUploadsTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MediaUploadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MediaUploadsTable> {
  $$MediaUploadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get byteSize =>
      $composableBuilder(column: $table.byteSize, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$MediaUploadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MediaUploadsTable,
          MediaUploadRow,
          $$MediaUploadsTableFilterComposer,
          $$MediaUploadsTableOrderingComposer,
          $$MediaUploadsTableAnnotationComposer,
          $$MediaUploadsTableCreateCompanionBuilder,
          $$MediaUploadsTableUpdateCompanionBuilder,
          (
            MediaUploadRow,
            BaseReferences<_$AppDatabase, $MediaUploadsTable, MediaUploadRow>,
          ),
          MediaUploadRow,
          PrefetchHooks Function()
        > {
  $$MediaUploadsTableTableManager(_$AppDatabase db, $MediaUploadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaUploadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaUploadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaUploadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> byteSize = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaUploadsCompanion(
                id: id,
                kind: kind,
                mimeType: mimeType,
                byteSize: byteSize,
                sha256: sha256,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String mimeType,
                required int byteSize,
                required String sha256,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => MediaUploadsCompanion.insert(
                id: id,
                kind: kind,
                mimeType: mimeType,
                byteSize: byteSize,
                sha256: sha256,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MediaUploadsTable, MediaUploadRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MediaUploadsTable,
                    MediaUploadRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MediaUploadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MediaUploadsTable,
      MediaUploadRow,
      $$MediaUploadsTableFilterComposer,
      $$MediaUploadsTableOrderingComposer,
      $$MediaUploadsTableAnnotationComposer,
      $$MediaUploadsTableCreateCompanionBuilder,
      $$MediaUploadsTableUpdateCompanionBuilder,
      (
        MediaUploadRow,
        BaseReferences<_$AppDatabase, $MediaUploadsTable, MediaUploadRow>,
      ),
      MediaUploadRow,
      PrefetchHooks Function()
    >;
typedef $$MediaDeletionsTableCreateCompanionBuilder =
    MediaDeletionsCompanion Function({required String id, Value<int> rowid});
typedef $$MediaDeletionsTableUpdateCompanionBuilder =
    MediaDeletionsCompanion Function({Value<String> id, Value<int> rowid});

class $$MediaDeletionsTableFilterComposer
    extends Composer<_$AppDatabase, $MediaDeletionsTable> {
  $$MediaDeletionsTableFilterComposer({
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
}

class $$MediaDeletionsTableOrderingComposer
    extends Composer<_$AppDatabase, $MediaDeletionsTable> {
  $$MediaDeletionsTableOrderingComposer({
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
}

class $$MediaDeletionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MediaDeletionsTable> {
  $$MediaDeletionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);
}

class $$MediaDeletionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MediaDeletionsTable,
          MediaDeletionRow,
          $$MediaDeletionsTableFilterComposer,
          $$MediaDeletionsTableOrderingComposer,
          $$MediaDeletionsTableAnnotationComposer,
          $$MediaDeletionsTableCreateCompanionBuilder,
          $$MediaDeletionsTableUpdateCompanionBuilder,
          (
            MediaDeletionRow,
            BaseReferences<
              _$AppDatabase,
              $MediaDeletionsTable,
              MediaDeletionRow
            >,
          ),
          MediaDeletionRow,
          PrefetchHooks Function()
        > {
  $$MediaDeletionsTableTableManager(
    _$AppDatabase db,
    $MediaDeletionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaDeletionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaDeletionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaDeletionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => MediaDeletionsCompanion(id: id, rowid: rowid),
          createCompanionCallback: ({
            required String id,
            Value<int> rowid = const Value.absent(),
          }) => MediaDeletionsCompanion.insert(id: id, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MediaDeletionsTable, MediaDeletionRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MediaDeletionsTable,
                    MediaDeletionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MediaDeletionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MediaDeletionsTable,
      MediaDeletionRow,
      $$MediaDeletionsTableFilterComposer,
      $$MediaDeletionsTableOrderingComposer,
      $$MediaDeletionsTableAnnotationComposer,
      $$MediaDeletionsTableCreateCompanionBuilder,
      $$MediaDeletionsTableUpdateCompanionBuilder,
      (
        MediaDeletionRow,
        BaseReferences<_$AppDatabase, $MediaDeletionsTable, MediaDeletionRow>,
      ),
      MediaDeletionRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$DecksTableTableManager get decks =>
      $$DecksTableTableManager(_db, _db.decks);
  $$CardsTableTableManager get cards =>
      $$CardsTableTableManager(_db, _db.cards);
  $$ReviewsTableTableManager get reviews =>
      $$ReviewsTableTableManager(_db, _db.reviews);
  $$CardMemoriesTableTableManager get cardMemories =>
      $$CardMemoriesTableTableManager(_db, _db.cardMemories);
  $$ScheduleModelsTableTableManager get scheduleModels =>
      $$ScheduleModelsTableTableManager(_db, _db.scheduleModels);
  $$SyncStateTableTableManager get syncState =>
      $$SyncStateTableTableManager(_db, _db.syncState);
  $$StudySettingsTableTableManager get studySettings =>
      $$StudySettingsTableTableManager(_db, _db.studySettings);
  $$StudyGoalsTableTableManager get studyGoals =>
      $$StudyGoalsTableTableManager(_db, _db.studyGoals);
  $$ExamsTableTableManager get exams =>
      $$ExamsTableTableManager(_db, _db.exams);
  $$ExamAccessTableTableManager get examAccess =>
      $$ExamAccessTableTableManager(_db, _db.examAccess);
  $$StudyTimeChoicesTableTableManager get studyTimeChoices =>
      $$StudyTimeChoicesTableTableManager(_db, _db.studyTimeChoices);
  $$MediaUploadsTableTableManager get mediaUploads =>
      $$MediaUploadsTableTableManager(_db, _db.mediaUploads);
  $$MediaDeletionsTableTableManager get mediaDeletions =>
      $$MediaDeletionsTableTableManager(_db, _db.mediaDeletions);
}
