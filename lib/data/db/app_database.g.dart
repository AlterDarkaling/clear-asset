// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $AccountsTable extends Accounts
    with TableInfo<$AccountsTable, AccountRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accentColorMeta = const VerificationMeta(
    'accentColor',
  );
  @override
  late final GeneratedColumn<int> accentColor = GeneratedColumn<int>(
    'accent_color',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _includeInTotalMeta = const VerificationMeta(
    'includeInTotal',
  );
  @override
  late final GeneratedColumn<bool> includeInTotal = GeneratedColumn<bool>(
    'include_in_total',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("include_in_total" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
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
  static const VerificationMeta _archivedAtMeta = const VerificationMeta(
    'archivedAt',
  );
  @override
  late final GeneratedColumn<String> archivedAt = GeneratedColumn<String>(
    'archived_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    category,
    iconKey,
    accentColor,
    sortOrder,
    includeInTotal,
    isArchived,
    archivedAt,
    createdAt,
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
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_iconKeyMeta);
    }
    if (data.containsKey('accent_color')) {
      context.handle(
        _accentColorMeta,
        accentColor.isAcceptableOrUnknown(
          data['accent_color']!,
          _accentColorMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accentColorMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('include_in_total')) {
      context.handle(
        _includeInTotalMeta,
        includeInTotal.isAcceptableOrUnknown(
          data['include_in_total']!,
          _includeInTotalMeta,
        ),
      );
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('archived_at')) {
      context.handle(
        _archivedAtMeta,
        archivedAt.isAcceptableOrUnknown(data['archived_at']!, _archivedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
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
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      )!,
      accentColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}accent_color'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      includeInTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}include_in_total'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      archivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}archived_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AccountsTable createAlias(String alias) {
    return $AccountsTable(attachedDatabase, alias);
  }
}

class AccountRow extends DataClass implements Insertable<AccountRow> {
  final String id;
  final String name;
  final String category;
  final String iconKey;
  final int accentColor;
  final int sortOrder;
  final bool includeInTotal;
  final bool isArchived;
  final String? archivedAt;
  final String createdAt;
  const AccountRow({
    required this.id,
    required this.name,
    required this.category,
    required this.iconKey,
    required this.accentColor,
    required this.sortOrder,
    required this.includeInTotal,
    required this.isArchived,
    this.archivedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['category'] = Variable<String>(category);
    map['icon_key'] = Variable<String>(iconKey);
    map['accent_color'] = Variable<int>(accentColor);
    map['sort_order'] = Variable<int>(sortOrder);
    map['include_in_total'] = Variable<bool>(includeInTotal);
    map['is_archived'] = Variable<bool>(isArchived);
    if (!nullToAbsent || archivedAt != null) {
      map['archived_at'] = Variable<String>(archivedAt);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  AccountsCompanion toCompanion(bool nullToAbsent) {
    return AccountsCompanion(
      id: Value(id),
      name: Value(name),
      category: Value(category),
      iconKey: Value(iconKey),
      accentColor: Value(accentColor),
      sortOrder: Value(sortOrder),
      includeInTotal: Value(includeInTotal),
      isArchived: Value(isArchived),
      archivedAt: archivedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAt),
      createdAt: Value(createdAt),
    );
  }

  factory AccountRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      category: serializer.fromJson<String>(json['category']),
      iconKey: serializer.fromJson<String>(json['iconKey']),
      accentColor: serializer.fromJson<int>(json['accentColor']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      includeInTotal: serializer.fromJson<bool>(json['includeInTotal']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      archivedAt: serializer.fromJson<String?>(json['archivedAt']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'category': serializer.toJson<String>(category),
      'iconKey': serializer.toJson<String>(iconKey),
      'accentColor': serializer.toJson<int>(accentColor),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'includeInTotal': serializer.toJson<bool>(includeInTotal),
      'isArchived': serializer.toJson<bool>(isArchived),
      'archivedAt': serializer.toJson<String?>(archivedAt),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  AccountRow copyWith({
    String? id,
    String? name,
    String? category,
    String? iconKey,
    int? accentColor,
    int? sortOrder,
    bool? includeInTotal,
    bool? isArchived,
    Value<String?> archivedAt = const Value.absent(),
    String? createdAt,
  }) => AccountRow(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    iconKey: iconKey ?? this.iconKey,
    accentColor: accentColor ?? this.accentColor,
    sortOrder: sortOrder ?? this.sortOrder,
    includeInTotal: includeInTotal ?? this.includeInTotal,
    isArchived: isArchived ?? this.isArchived,
    archivedAt: archivedAt.present ? archivedAt.value : this.archivedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  AccountRow copyWithCompanion(AccountsCompanion data) {
    return AccountRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      category: data.category.present ? data.category.value : this.category,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      accentColor: data.accentColor.present
          ? data.accentColor.value
          : this.accentColor,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      includeInTotal: data.includeInTotal.present
          ? data.includeInTotal.value
          : this.includeInTotal,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      archivedAt: data.archivedAt.present
          ? data.archivedAt.value
          : this.archivedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('iconKey: $iconKey, ')
          ..write('accentColor: $accentColor, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('includeInTotal: $includeInTotal, ')
          ..write('isArchived: $isArchived, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    category,
    iconKey,
    accentColor,
    sortOrder,
    includeInTotal,
    isArchived,
    archivedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.category == this.category &&
          other.iconKey == this.iconKey &&
          other.accentColor == this.accentColor &&
          other.sortOrder == this.sortOrder &&
          other.includeInTotal == this.includeInTotal &&
          other.isArchived == this.isArchived &&
          other.archivedAt == this.archivedAt &&
          other.createdAt == this.createdAt);
}

class AccountsCompanion extends UpdateCompanion<AccountRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> category;
  final Value<String> iconKey;
  final Value<int> accentColor;
  final Value<int> sortOrder;
  final Value<bool> includeInTotal;
  final Value<bool> isArchived;
  final Value<String?> archivedAt;
  final Value<String> createdAt;
  final Value<int> rowid;
  const AccountsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.category = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.accentColor = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.includeInTotal = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.archivedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountsCompanion.insert({
    required String id,
    required String name,
    required String category,
    required String iconKey,
    required int accentColor,
    this.sortOrder = const Value.absent(),
    this.includeInTotal = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.archivedAt = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       category = Value(category),
       iconKey = Value(iconKey),
       accentColor = Value(accentColor),
       createdAt = Value(createdAt);
  static Insertable<AccountRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? category,
    Expression<String>? iconKey,
    Expression<int>? accentColor,
    Expression<int>? sortOrder,
    Expression<bool>? includeInTotal,
    Expression<bool>? isArchived,
    Expression<String>? archivedAt,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (category != null) 'category': category,
      if (iconKey != null) 'icon_key': iconKey,
      if (accentColor != null) 'accent_color': accentColor,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (includeInTotal != null) 'include_in_total': includeInTotal,
      if (isArchived != null) 'is_archived': isArchived,
      if (archivedAt != null) 'archived_at': archivedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? category,
    Value<String>? iconKey,
    Value<int>? accentColor,
    Value<int>? sortOrder,
    Value<bool>? includeInTotal,
    Value<bool>? isArchived,
    Value<String?>? archivedAt,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return AccountsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      iconKey: iconKey ?? this.iconKey,
      accentColor: accentColor ?? this.accentColor,
      sortOrder: sortOrder ?? this.sortOrder,
      includeInTotal: includeInTotal ?? this.includeInTotal,
      isArchived: isArchived ?? this.isArchived,
      archivedAt: archivedAt ?? this.archivedAt,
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
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (accentColor.present) {
      map['accent_color'] = Variable<int>(accentColor.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (includeInTotal.present) {
      map['include_in_total'] = Variable<bool>(includeInTotal.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (archivedAt.present) {
      map['archived_at'] = Variable<String>(archivedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('iconKey: $iconKey, ')
          ..write('accentColor: $accentColor, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('includeInTotal: $includeInTotal, ')
          ..write('isArchived: $isArchived, ')
          ..write('archivedAt: $archivedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BalanceSnapshotsTable extends BalanceSnapshots
    with TableInfo<$BalanceSnapshotsTable, BalanceSnapshotRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BalanceSnapshotsTable(this.attachedDatabase, [this._alias]);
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
      'REFERENCES accounts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _recordDateMeta = const VerificationMeta(
    'recordDate',
  );
  @override
  late final GeneratedColumn<String> recordDate = GeneratedColumn<String>(
    'record_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _balanceCentsMeta = const VerificationMeta(
    'balanceCents',
  );
  @override
  late final GeneratedColumn<int> balanceCents = GeneratedColumn<int>(
    'balance_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    accountId,
    recordDate,
    balanceCents,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'balance_snapshots';
  @override
  VerificationContext validateIntegrity(
    Insertable<BalanceSnapshotRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('record_date')) {
      context.handle(
        _recordDateMeta,
        recordDate.isAcceptableOrUnknown(data['record_date']!, _recordDateMeta),
      );
    } else if (isInserting) {
      context.missing(_recordDateMeta);
    }
    if (data.containsKey('balance_cents')) {
      context.handle(
        _balanceCentsMeta,
        balanceCents.isAcceptableOrUnknown(
          data['balance_cents']!,
          _balanceCentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_balanceCentsMeta);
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
  Set<GeneratedColumn> get $primaryKey => {accountId, recordDate};
  @override
  BalanceSnapshotRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BalanceSnapshotRow(
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      recordDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_date'],
      )!,
      balanceCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}balance_cents'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $BalanceSnapshotsTable createAlias(String alias) {
    return $BalanceSnapshotsTable(attachedDatabase, alias);
  }
}

class BalanceSnapshotRow extends DataClass
    implements Insertable<BalanceSnapshotRow> {
  final String accountId;
  final String recordDate;
  final int balanceCents;
  final String updatedAt;
  const BalanceSnapshotRow({
    required this.accountId,
    required this.recordDate,
    required this.balanceCents,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_id'] = Variable<String>(accountId);
    map['record_date'] = Variable<String>(recordDate);
    map['balance_cents'] = Variable<int>(balanceCents);
    map['updated_at'] = Variable<String>(updatedAt);
    return map;
  }

  BalanceSnapshotsCompanion toCompanion(bool nullToAbsent) {
    return BalanceSnapshotsCompanion(
      accountId: Value(accountId),
      recordDate: Value(recordDate),
      balanceCents: Value(balanceCents),
      updatedAt: Value(updatedAt),
    );
  }

  factory BalanceSnapshotRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BalanceSnapshotRow(
      accountId: serializer.fromJson<String>(json['accountId']),
      recordDate: serializer.fromJson<String>(json['recordDate']),
      balanceCents: serializer.fromJson<int>(json['balanceCents']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountId': serializer.toJson<String>(accountId),
      'recordDate': serializer.toJson<String>(recordDate),
      'balanceCents': serializer.toJson<int>(balanceCents),
      'updatedAt': serializer.toJson<String>(updatedAt),
    };
  }

  BalanceSnapshotRow copyWith({
    String? accountId,
    String? recordDate,
    int? balanceCents,
    String? updatedAt,
  }) => BalanceSnapshotRow(
    accountId: accountId ?? this.accountId,
    recordDate: recordDate ?? this.recordDate,
    balanceCents: balanceCents ?? this.balanceCents,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  BalanceSnapshotRow copyWithCompanion(BalanceSnapshotsCompanion data) {
    return BalanceSnapshotRow(
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      recordDate: data.recordDate.present
          ? data.recordDate.value
          : this.recordDate,
      balanceCents: data.balanceCents.present
          ? data.balanceCents.value
          : this.balanceCents,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BalanceSnapshotRow(')
          ..write('accountId: $accountId, ')
          ..write('recordDate: $recordDate, ')
          ..write('balanceCents: $balanceCents, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(accountId, recordDate, balanceCents, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BalanceSnapshotRow &&
          other.accountId == this.accountId &&
          other.recordDate == this.recordDate &&
          other.balanceCents == this.balanceCents &&
          other.updatedAt == this.updatedAt);
}

class BalanceSnapshotsCompanion extends UpdateCompanion<BalanceSnapshotRow> {
  final Value<String> accountId;
  final Value<String> recordDate;
  final Value<int> balanceCents;
  final Value<String> updatedAt;
  final Value<int> rowid;
  const BalanceSnapshotsCompanion({
    this.accountId = const Value.absent(),
    this.recordDate = const Value.absent(),
    this.balanceCents = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BalanceSnapshotsCompanion.insert({
    required String accountId,
    required String recordDate,
    required int balanceCents,
    required String updatedAt,
    this.rowid = const Value.absent(),
  }) : accountId = Value(accountId),
       recordDate = Value(recordDate),
       balanceCents = Value(balanceCents),
       updatedAt = Value(updatedAt);
  static Insertable<BalanceSnapshotRow> custom({
    Expression<String>? accountId,
    Expression<String>? recordDate,
    Expression<int>? balanceCents,
    Expression<String>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (accountId != null) 'account_id': accountId,
      if (recordDate != null) 'record_date': recordDate,
      if (balanceCents != null) 'balance_cents': balanceCents,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BalanceSnapshotsCompanion copyWith({
    Value<String>? accountId,
    Value<String>? recordDate,
    Value<int>? balanceCents,
    Value<String>? updatedAt,
    Value<int>? rowid,
  }) {
    return BalanceSnapshotsCompanion(
      accountId: accountId ?? this.accountId,
      recordDate: recordDate ?? this.recordDate,
      balanceCents: balanceCents ?? this.balanceCents,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (recordDate.present) {
      map['record_date'] = Variable<String>(recordDate.value);
    }
    if (balanceCents.present) {
      map['balance_cents'] = Variable<int>(balanceCents.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BalanceSnapshotsCompanion(')
          ..write('accountId: $accountId, ')
          ..write('recordDate: $recordDate, ')
          ..write('balanceCents: $balanceCents, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BalanceEditLogsTable extends BalanceEditLogs
    with TableInfo<$BalanceEditLogsTable, BalanceEditLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BalanceEditLogsTable(this.attachedDatabase, [this._alias]);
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
      'REFERENCES accounts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _recordDateMeta = const VerificationMeta(
    'recordDate',
  );
  @override
  late final GeneratedColumn<String> recordDate = GeneratedColumn<String>(
    'record_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _previousCentsMeta = const VerificationMeta(
    'previousCents',
  );
  @override
  late final GeneratedColumn<int> previousCents = GeneratedColumn<int>(
    'previous_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _newCentsMeta = const VerificationMeta(
    'newCents',
  );
  @override
  late final GeneratedColumn<int> newCents = GeneratedColumn<int>(
    'new_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _editedAtMeta = const VerificationMeta(
    'editedAt',
  );
  @override
  late final GeneratedColumn<String> editedAt = GeneratedColumn<String>(
    'edited_at',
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
    accountId,
    recordDate,
    previousCents,
    newCents,
    editedAt,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'balance_edit_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<BalanceEditLogRow> instance, {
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
    if (data.containsKey('record_date')) {
      context.handle(
        _recordDateMeta,
        recordDate.isAcceptableOrUnknown(data['record_date']!, _recordDateMeta),
      );
    } else if (isInserting) {
      context.missing(_recordDateMeta);
    }
    if (data.containsKey('previous_cents')) {
      context.handle(
        _previousCentsMeta,
        previousCents.isAcceptableOrUnknown(
          data['previous_cents']!,
          _previousCentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_previousCentsMeta);
    }
    if (data.containsKey('new_cents')) {
      context.handle(
        _newCentsMeta,
        newCents.isAcceptableOrUnknown(data['new_cents']!, _newCentsMeta),
      );
    } else if (isInserting) {
      context.missing(_newCentsMeta);
    }
    if (data.containsKey('edited_at')) {
      context.handle(
        _editedAtMeta,
        editedAt.isAcceptableOrUnknown(data['edited_at']!, _editedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_editedAtMeta);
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
  BalanceEditLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BalanceEditLogRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      recordDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_date'],
      )!,
      previousCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}previous_cents'],
      )!,
      newCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}new_cents'],
      )!,
      editedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_at'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $BalanceEditLogsTable createAlias(String alias) {
    return $BalanceEditLogsTable(attachedDatabase, alias);
  }
}

class BalanceEditLogRow extends DataClass
    implements Insertable<BalanceEditLogRow> {
  final String id;
  final String accountId;
  final String recordDate;
  final int previousCents;
  final int newCents;
  final String editedAt;
  final String? note;
  const BalanceEditLogRow({
    required this.id,
    required this.accountId,
    required this.recordDate,
    required this.previousCents,
    required this.newCents,
    required this.editedAt,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['account_id'] = Variable<String>(accountId);
    map['record_date'] = Variable<String>(recordDate);
    map['previous_cents'] = Variable<int>(previousCents);
    map['new_cents'] = Variable<int>(newCents);
    map['edited_at'] = Variable<String>(editedAt);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  BalanceEditLogsCompanion toCompanion(bool nullToAbsent) {
    return BalanceEditLogsCompanion(
      id: Value(id),
      accountId: Value(accountId),
      recordDate: Value(recordDate),
      previousCents: Value(previousCents),
      newCents: Value(newCents),
      editedAt: Value(editedAt),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory BalanceEditLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BalanceEditLogRow(
      id: serializer.fromJson<String>(json['id']),
      accountId: serializer.fromJson<String>(json['accountId']),
      recordDate: serializer.fromJson<String>(json['recordDate']),
      previousCents: serializer.fromJson<int>(json['previousCents']),
      newCents: serializer.fromJson<int>(json['newCents']),
      editedAt: serializer.fromJson<String>(json['editedAt']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'accountId': serializer.toJson<String>(accountId),
      'recordDate': serializer.toJson<String>(recordDate),
      'previousCents': serializer.toJson<int>(previousCents),
      'newCents': serializer.toJson<int>(newCents),
      'editedAt': serializer.toJson<String>(editedAt),
      'note': serializer.toJson<String?>(note),
    };
  }

  BalanceEditLogRow copyWith({
    String? id,
    String? accountId,
    String? recordDate,
    int? previousCents,
    int? newCents,
    String? editedAt,
    Value<String?> note = const Value.absent(),
  }) => BalanceEditLogRow(
    id: id ?? this.id,
    accountId: accountId ?? this.accountId,
    recordDate: recordDate ?? this.recordDate,
    previousCents: previousCents ?? this.previousCents,
    newCents: newCents ?? this.newCents,
    editedAt: editedAt ?? this.editedAt,
    note: note.present ? note.value : this.note,
  );
  BalanceEditLogRow copyWithCompanion(BalanceEditLogsCompanion data) {
    return BalanceEditLogRow(
      id: data.id.present ? data.id.value : this.id,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      recordDate: data.recordDate.present
          ? data.recordDate.value
          : this.recordDate,
      previousCents: data.previousCents.present
          ? data.previousCents.value
          : this.previousCents,
      newCents: data.newCents.present ? data.newCents.value : this.newCents,
      editedAt: data.editedAt.present ? data.editedAt.value : this.editedAt,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BalanceEditLogRow(')
          ..write('id: $id, ')
          ..write('accountId: $accountId, ')
          ..write('recordDate: $recordDate, ')
          ..write('previousCents: $previousCents, ')
          ..write('newCents: $newCents, ')
          ..write('editedAt: $editedAt, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    accountId,
    recordDate,
    previousCents,
    newCents,
    editedAt,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BalanceEditLogRow &&
          other.id == this.id &&
          other.accountId == this.accountId &&
          other.recordDate == this.recordDate &&
          other.previousCents == this.previousCents &&
          other.newCents == this.newCents &&
          other.editedAt == this.editedAt &&
          other.note == this.note);
}

class BalanceEditLogsCompanion extends UpdateCompanion<BalanceEditLogRow> {
  final Value<String> id;
  final Value<String> accountId;
  final Value<String> recordDate;
  final Value<int> previousCents;
  final Value<int> newCents;
  final Value<String> editedAt;
  final Value<String?> note;
  final Value<int> rowid;
  const BalanceEditLogsCompanion({
    this.id = const Value.absent(),
    this.accountId = const Value.absent(),
    this.recordDate = const Value.absent(),
    this.previousCents = const Value.absent(),
    this.newCents = const Value.absent(),
    this.editedAt = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BalanceEditLogsCompanion.insert({
    required String id,
    required String accountId,
    required String recordDate,
    required int previousCents,
    required int newCents,
    required String editedAt,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       accountId = Value(accountId),
       recordDate = Value(recordDate),
       previousCents = Value(previousCents),
       newCents = Value(newCents),
       editedAt = Value(editedAt);
  static Insertable<BalanceEditLogRow> custom({
    Expression<String>? id,
    Expression<String>? accountId,
    Expression<String>? recordDate,
    Expression<int>? previousCents,
    Expression<int>? newCents,
    Expression<String>? editedAt,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (accountId != null) 'account_id': accountId,
      if (recordDate != null) 'record_date': recordDate,
      if (previousCents != null) 'previous_cents': previousCents,
      if (newCents != null) 'new_cents': newCents,
      if (editedAt != null) 'edited_at': editedAt,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BalanceEditLogsCompanion copyWith({
    Value<String>? id,
    Value<String>? accountId,
    Value<String>? recordDate,
    Value<int>? previousCents,
    Value<int>? newCents,
    Value<String>? editedAt,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return BalanceEditLogsCompanion(
      id: id ?? this.id,
      accountId: accountId ?? this.accountId,
      recordDate: recordDate ?? this.recordDate,
      previousCents: previousCents ?? this.previousCents,
      newCents: newCents ?? this.newCents,
      editedAt: editedAt ?? this.editedAt,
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
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (recordDate.present) {
      map['record_date'] = Variable<String>(recordDate.value);
    }
    if (previousCents.present) {
      map['previous_cents'] = Variable<int>(previousCents.value);
    }
    if (newCents.present) {
      map['new_cents'] = Variable<int>(newCents.value);
    }
    if (editedAt.present) {
      map['edited_at'] = Variable<String>(editedAt.value);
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
    return (StringBuffer('BalanceEditLogsCompanion(')
          ..write('id: $id, ')
          ..write('accountId: $accountId, ')
          ..write('recordDate: $recordDate, ')
          ..write('previousCents: $previousCents, ')
          ..write('newCents: $newCents, ')
          ..write('editedAt: $editedAt, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PayCyclesTable extends PayCycles
    with TableInfo<$PayCyclesTable, PayCycleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PayCyclesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cycleKeyMeta = const VerificationMeta(
    'cycleKey',
  );
  @override
  late final GeneratedColumn<String> cycleKey = GeneratedColumn<String>(
    'cycle_key',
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
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isManualOverrideMeta = const VerificationMeta(
    'isManualOverride',
  );
  @override
  late final GeneratedColumn<bool> isManualOverride = GeneratedColumn<bool>(
    'is_manual_override',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_manual_override" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    cycleKey,
    startDate,
    endDate,
    isManualOverride,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pay_cycles';
  @override
  VerificationContext validateIntegrity(
    Insertable<PayCycleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cycle_key')) {
      context.handle(
        _cycleKeyMeta,
        cycleKey.isAcceptableOrUnknown(data['cycle_key']!, _cycleKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cycleKeyMeta);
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
    } else if (isInserting) {
      context.missing(_endDateMeta);
    }
    if (data.containsKey('is_manual_override')) {
      context.handle(
        _isManualOverrideMeta,
        isManualOverride.isAcceptableOrUnknown(
          data['is_manual_override']!,
          _isManualOverrideMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cycleKey};
  @override
  PayCycleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PayCycleRow(
      cycleKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cycle_key'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_date'],
      )!,
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_date'],
      )!,
      isManualOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_manual_override'],
      )!,
    );
  }

  @override
  $PayCyclesTable createAlias(String alias) {
    return $PayCyclesTable(attachedDatabase, alias);
  }
}

class PayCycleRow extends DataClass implements Insertable<PayCycleRow> {
  final String cycleKey;
  final String startDate;
  final String endDate;
  final bool isManualOverride;
  const PayCycleRow({
    required this.cycleKey,
    required this.startDate,
    required this.endDate,
    required this.isManualOverride,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cycle_key'] = Variable<String>(cycleKey);
    map['start_date'] = Variable<String>(startDate);
    map['end_date'] = Variable<String>(endDate);
    map['is_manual_override'] = Variable<bool>(isManualOverride);
    return map;
  }

  PayCyclesCompanion toCompanion(bool nullToAbsent) {
    return PayCyclesCompanion(
      cycleKey: Value(cycleKey),
      startDate: Value(startDate),
      endDate: Value(endDate),
      isManualOverride: Value(isManualOverride),
    );
  }

  factory PayCycleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PayCycleRow(
      cycleKey: serializer.fromJson<String>(json['cycleKey']),
      startDate: serializer.fromJson<String>(json['startDate']),
      endDate: serializer.fromJson<String>(json['endDate']),
      isManualOverride: serializer.fromJson<bool>(json['isManualOverride']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cycleKey': serializer.toJson<String>(cycleKey),
      'startDate': serializer.toJson<String>(startDate),
      'endDate': serializer.toJson<String>(endDate),
      'isManualOverride': serializer.toJson<bool>(isManualOverride),
    };
  }

  PayCycleRow copyWith({
    String? cycleKey,
    String? startDate,
    String? endDate,
    bool? isManualOverride,
  }) => PayCycleRow(
    cycleKey: cycleKey ?? this.cycleKey,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    isManualOverride: isManualOverride ?? this.isManualOverride,
  );
  PayCycleRow copyWithCompanion(PayCyclesCompanion data) {
    return PayCycleRow(
      cycleKey: data.cycleKey.present ? data.cycleKey.value : this.cycleKey,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      isManualOverride: data.isManualOverride.present
          ? data.isManualOverride.value
          : this.isManualOverride,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PayCycleRow(')
          ..write('cycleKey: $cycleKey, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('isManualOverride: $isManualOverride')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(cycleKey, startDate, endDate, isManualOverride);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PayCycleRow &&
          other.cycleKey == this.cycleKey &&
          other.startDate == this.startDate &&
          other.endDate == this.endDate &&
          other.isManualOverride == this.isManualOverride);
}

class PayCyclesCompanion extends UpdateCompanion<PayCycleRow> {
  final Value<String> cycleKey;
  final Value<String> startDate;
  final Value<String> endDate;
  final Value<bool> isManualOverride;
  final Value<int> rowid;
  const PayCyclesCompanion({
    this.cycleKey = const Value.absent(),
    this.startDate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.isManualOverride = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PayCyclesCompanion.insert({
    required String cycleKey,
    required String startDate,
    required String endDate,
    this.isManualOverride = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : cycleKey = Value(cycleKey),
       startDate = Value(startDate),
       endDate = Value(endDate);
  static Insertable<PayCycleRow> custom({
    Expression<String>? cycleKey,
    Expression<String>? startDate,
    Expression<String>? endDate,
    Expression<bool>? isManualOverride,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cycleKey != null) 'cycle_key': cycleKey,
      if (startDate != null) 'start_date': startDate,
      if (endDate != null) 'end_date': endDate,
      if (isManualOverride != null) 'is_manual_override': isManualOverride,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PayCyclesCompanion copyWith({
    Value<String>? cycleKey,
    Value<String>? startDate,
    Value<String>? endDate,
    Value<bool>? isManualOverride,
    Value<int>? rowid,
  }) {
    return PayCyclesCompanion(
      cycleKey: cycleKey ?? this.cycleKey,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isManualOverride: isManualOverride ?? this.isManualOverride,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cycleKey.present) {
      map['cycle_key'] = Variable<String>(cycleKey.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(startDate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(endDate.value);
    }
    if (isManualOverride.present) {
      map['is_manual_override'] = Variable<bool>(isManualOverride.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PayCyclesCompanion(')
          ..write('cycleKey: $cycleKey, ')
          ..write('startDate: $startDate, ')
          ..write('endDate: $endDate, ')
          ..write('isManualOverride: $isManualOverride, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CycleAdjustmentsTable extends CycleAdjustments
    with TableInfo<$CycleAdjustmentsTable, CycleAdjustmentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CycleAdjustmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cycleKeyMeta = const VerificationMeta(
    'cycleKey',
  );
  @override
  late final GeneratedColumn<String> cycleKey = GeneratedColumn<String>(
    'cycle_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pay_cycles (cycle_key) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountCentsMeta = const VerificationMeta(
    'amountCents',
  );
  @override
  late final GeneratedColumn<int> amountCents = GeneratedColumn<int>(
    'amount_cents',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    cycleKey,
    type,
    amountCents,
    label,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cycle_adjustments';
  @override
  VerificationContext validateIntegrity(
    Insertable<CycleAdjustmentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('cycle_key')) {
      context.handle(
        _cycleKeyMeta,
        cycleKey.isAcceptableOrUnknown(data['cycle_key']!, _cycleKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cycleKeyMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('amount_cents')) {
      context.handle(
        _amountCentsMeta,
        amountCents.isAcceptableOrUnknown(
          data['amount_cents']!,
          _amountCentsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountCentsMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CycleAdjustmentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CycleAdjustmentRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      cycleKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cycle_key'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      amountCents: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_cents'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CycleAdjustmentsTable createAlias(String alias) {
    return $CycleAdjustmentsTable(attachedDatabase, alias);
  }
}

class CycleAdjustmentRow extends DataClass
    implements Insertable<CycleAdjustmentRow> {
  final String id;
  final String cycleKey;
  final String type;
  final int amountCents;
  final String? label;
  final String createdAt;
  const CycleAdjustmentRow({
    required this.id,
    required this.cycleKey,
    required this.type,
    required this.amountCents,
    this.label,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['cycle_key'] = Variable<String>(cycleKey);
    map['type'] = Variable<String>(type);
    map['amount_cents'] = Variable<int>(amountCents);
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    map['created_at'] = Variable<String>(createdAt);
    return map;
  }

  CycleAdjustmentsCompanion toCompanion(bool nullToAbsent) {
    return CycleAdjustmentsCompanion(
      id: Value(id),
      cycleKey: Value(cycleKey),
      type: Value(type),
      amountCents: Value(amountCents),
      label: label == null && nullToAbsent
          ? const Value.absent()
          : Value(label),
      createdAt: Value(createdAt),
    );
  }

  factory CycleAdjustmentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CycleAdjustmentRow(
      id: serializer.fromJson<String>(json['id']),
      cycleKey: serializer.fromJson<String>(json['cycleKey']),
      type: serializer.fromJson<String>(json['type']),
      amountCents: serializer.fromJson<int>(json['amountCents']),
      label: serializer.fromJson<String?>(json['label']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'cycleKey': serializer.toJson<String>(cycleKey),
      'type': serializer.toJson<String>(type),
      'amountCents': serializer.toJson<int>(amountCents),
      'label': serializer.toJson<String?>(label),
      'createdAt': serializer.toJson<String>(createdAt),
    };
  }

  CycleAdjustmentRow copyWith({
    String? id,
    String? cycleKey,
    String? type,
    int? amountCents,
    Value<String?> label = const Value.absent(),
    String? createdAt,
  }) => CycleAdjustmentRow(
    id: id ?? this.id,
    cycleKey: cycleKey ?? this.cycleKey,
    type: type ?? this.type,
    amountCents: amountCents ?? this.amountCents,
    label: label.present ? label.value : this.label,
    createdAt: createdAt ?? this.createdAt,
  );
  CycleAdjustmentRow copyWithCompanion(CycleAdjustmentsCompanion data) {
    return CycleAdjustmentRow(
      id: data.id.present ? data.id.value : this.id,
      cycleKey: data.cycleKey.present ? data.cycleKey.value : this.cycleKey,
      type: data.type.present ? data.type.value : this.type,
      amountCents: data.amountCents.present
          ? data.amountCents.value
          : this.amountCents,
      label: data.label.present ? data.label.value : this.label,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CycleAdjustmentRow(')
          ..write('id: $id, ')
          ..write('cycleKey: $cycleKey, ')
          ..write('type: $type, ')
          ..write('amountCents: $amountCents, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, cycleKey, type, amountCents, label, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CycleAdjustmentRow &&
          other.id == this.id &&
          other.cycleKey == this.cycleKey &&
          other.type == this.type &&
          other.amountCents == this.amountCents &&
          other.label == this.label &&
          other.createdAt == this.createdAt);
}

class CycleAdjustmentsCompanion extends UpdateCompanion<CycleAdjustmentRow> {
  final Value<String> id;
  final Value<String> cycleKey;
  final Value<String> type;
  final Value<int> amountCents;
  final Value<String?> label;
  final Value<String> createdAt;
  final Value<int> rowid;
  const CycleAdjustmentsCompanion({
    this.id = const Value.absent(),
    this.cycleKey = const Value.absent(),
    this.type = const Value.absent(),
    this.amountCents = const Value.absent(),
    this.label = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CycleAdjustmentsCompanion.insert({
    required String id,
    required String cycleKey,
    required String type,
    required int amountCents,
    this.label = const Value.absent(),
    required String createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       cycleKey = Value(cycleKey),
       type = Value(type),
       amountCents = Value(amountCents),
       createdAt = Value(createdAt);
  static Insertable<CycleAdjustmentRow> custom({
    Expression<String>? id,
    Expression<String>? cycleKey,
    Expression<String>? type,
    Expression<int>? amountCents,
    Expression<String>? label,
    Expression<String>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (cycleKey != null) 'cycle_key': cycleKey,
      if (type != null) 'type': type,
      if (amountCents != null) 'amount_cents': amountCents,
      if (label != null) 'label': label,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CycleAdjustmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? cycleKey,
    Value<String>? type,
    Value<int>? amountCents,
    Value<String?>? label,
    Value<String>? createdAt,
    Value<int>? rowid,
  }) {
    return CycleAdjustmentsCompanion(
      id: id ?? this.id,
      cycleKey: cycleKey ?? this.cycleKey,
      type: type ?? this.type,
      amountCents: amountCents ?? this.amountCents,
      label: label ?? this.label,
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
    if (cycleKey.present) {
      map['cycle_key'] = Variable<String>(cycleKey.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (amountCents.present) {
      map['amount_cents'] = Variable<int>(amountCents.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CycleAdjustmentsCompanion(')
          ..write('id: $id, ')
          ..write('cycleKey: $cycleKey, ')
          ..write('type: $type, ')
          ..write('amountCents: $amountCents, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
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
  @override
  List<GeneratedColumn> get $columns => [key, value];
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
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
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
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingRow extends DataClass implements Insertable<AppSettingRow> {
  final String key;
  final String value;
  const AppSettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSettingRow copyWith({String? key, String? value}) =>
      AppSettingRow(key: key ?? this.key, value: value ?? this.value);
  AppSettingRow copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $AccountsTable accounts = $AccountsTable(this);
  late final $BalanceSnapshotsTable balanceSnapshots = $BalanceSnapshotsTable(
    this,
  );
  late final $BalanceEditLogsTable balanceEditLogs = $BalanceEditLogsTable(
    this,
  );
  late final $PayCyclesTable payCycles = $PayCyclesTable(this);
  late final $CycleAdjustmentsTable cycleAdjustments = $CycleAdjustmentsTable(
    this,
  );
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final Index idxBalanceEditLogsAccountEdited = Index(
    'idx_balance_edit_logs_account_edited',
    'CREATE INDEX idx_balance_edit_logs_account_edited ON balance_edit_logs (account_id, edited_at)',
  );
  late final Index idxBalanceEditLogsAccountDateEdited = Index(
    'idx_balance_edit_logs_account_date_edited',
    'CREATE INDEX idx_balance_edit_logs_account_date_edited ON balance_edit_logs (account_id, record_date, edited_at)',
  );
  late final Index idxCycleAdjustmentsCycleCreated = Index(
    'idx_cycle_adjustments_cycle_created',
    'CREATE INDEX idx_cycle_adjustments_cycle_created ON cycle_adjustments (cycle_key, created_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    accounts,
    balanceSnapshots,
    balanceEditLogs,
    payCycles,
    cycleAdjustments,
    appSettings,
    idxBalanceEditLogsAccountEdited,
    idxBalanceEditLogsAccountDateEdited,
    idxCycleAdjustmentsCycleCreated,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'accounts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('balance_snapshots', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'accounts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('balance_edit_logs', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'pay_cycles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('cycle_adjustments', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$AccountsTableCreateCompanionBuilder = AccountsCompanion Function({
  required String id,
  required String name,
  required String category,
  required String iconKey,
  required int accentColor,
  Value<int> sortOrder,
  Value<bool> includeInTotal,
  Value<bool> isArchived,
  Value<String?> archivedAt,
  required String createdAt,
  Value<int> rowid,
});
typedef $$AccountsTableUpdateCompanionBuilder = AccountsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> category,
  Value<String> iconKey,
  Value<int> accentColor,
  Value<int> sortOrder,
  Value<bool> includeInTotal,
  Value<bool> isArchived,
  Value<String?> archivedAt,
  Value<String> createdAt,
  Value<int> rowid,
});

final class $$AccountsTableReferences
    extends BaseReferences<_$AppDatabase, $AccountsTable, AccountRow> {
  $$AccountsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$BalanceSnapshotsTable, List<BalanceSnapshotRow>>
  _balanceSnapshotsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.balanceSnapshots,
    aliasName: 'accounts__id__balance_snapshots__account_id',
  );

  $$BalanceSnapshotsTableProcessedTableManager get balanceSnapshotsRefs {
    final manager = $$BalanceSnapshotsTableTableManager(
      $_db,
      $_db.balanceSnapshots,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _balanceSnapshotsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BalanceEditLogsTable, List<BalanceEditLogRow>>
  _balanceEditLogsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.balanceEditLogs,
    aliasName: 'accounts__id__balance_edit_logs__account_id',
  );

  $$BalanceEditLogsTableProcessedTableManager get balanceEditLogsRefs {
    final manager = $$BalanceEditLogsTableTableManager(
      $_db,
      $_db.balanceEditLogs,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _balanceEditLogsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AccountsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableFilterComposer({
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

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get accentColor => $composableBuilder(
    column: $table.accentColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get includeInTotal => $composableBuilder(
    column: $table.includeInTotal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> balanceSnapshotsRefs(
    Expression<bool> Function($$BalanceSnapshotsTableFilterComposer f) f,
  ) {
    final $$BalanceSnapshotsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.balanceSnapshots,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BalanceSnapshotsTableFilterComposer(
            $db: $db,
            $table: $db.balanceSnapshots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> balanceEditLogsRefs(
    Expression<bool> Function($$BalanceEditLogsTableFilterComposer f) f,
  ) {
    final $$BalanceEditLogsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.balanceEditLogs,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BalanceEditLogsTableFilterComposer(
            $db: $db,
            $table: $db.balanceEditLogs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableOrderingComposer({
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

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get accentColor => $composableBuilder(
    column: $table.accentColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get includeInTotal => $composableBuilder(
    column: $table.includeInTotal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableAnnotationComposer({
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

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<int> get accentColor => $composableBuilder(
    column: $table.accentColor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get includeInTotal => $composableBuilder(
    column: $table.includeInTotal,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<String> get archivedAt => $composableBuilder(
    column: $table.archivedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> balanceSnapshotsRefs<T extends Object>(
    Expression<T> Function($$BalanceSnapshotsTableAnnotationComposer a) f,
  ) {
    final $$BalanceSnapshotsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.balanceSnapshots,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BalanceSnapshotsTableAnnotationComposer(
            $db: $db,
            $table: $db.balanceSnapshots,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> balanceEditLogsRefs<T extends Object>(
    Expression<T> Function($$BalanceEditLogsTableAnnotationComposer a) f,
  ) {
    final $$BalanceEditLogsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.balanceEditLogs,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BalanceEditLogsTableAnnotationComposer(
            $db: $db,
            $table: $db.balanceEditLogs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AccountsTable,
          AccountRow,
          $$AccountsTableFilterComposer,
          $$AccountsTableOrderingComposer,
          $$AccountsTableAnnotationComposer,
          $$AccountsTableCreateCompanionBuilder,
          $$AccountsTableUpdateCompanionBuilder,
          (AccountRow, $$AccountsTableReferences),
          AccountRow,
          PrefetchHooks Function({
            bool balanceSnapshotsRefs,
            bool balanceEditLogsRefs,
          })
        > {
  $$AccountsTableTableManager(_$AppDatabase db, $AccountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> iconKey = const Value.absent(),
                Value<int> accentColor = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> includeInTotal = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<String?> archivedAt = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion(
                id: id,
                name: name,
                category: category,
                iconKey: iconKey,
                accentColor: accentColor,
                sortOrder: sortOrder,
                includeInTotal: includeInTotal,
                isArchived: isArchived,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String category,
                required String iconKey,
                required int accentColor,
                Value<int> sortOrder = const Value.absent(),
                Value<bool> includeInTotal = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<String?> archivedAt = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion.insert(
                id: id,
                name: name,
                category: category,
                iconKey: iconKey,
                accentColor: accentColor,
                sortOrder: sortOrder,
                includeInTotal: includeInTotal,
                isArchived: isArchived,
                archivedAt: archivedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountsTable, AccountRow>(table),
                  $$AccountsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({balanceSnapshotsRefs = false, balanceEditLogsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (balanceSnapshotsRefs) db.balanceSnapshots,
                    if (balanceEditLogsRefs) db.balanceEditLogs,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (balanceSnapshotsRefs)
                        await $_getPrefetchedDataByColumns<
                          AccountRow,
                          $AccountsTable,
                          BalanceSnapshotRow,
                          $BalanceSnapshotsTable
                        >(
                          currentTable: table,
                          referencedTable: $$AccountsTableReferences
                              ._balanceSnapshotsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).balanceSnapshotsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                      if (balanceEditLogsRefs)
                        await $_getPrefetchedDataByColumns<
                          AccountRow,
                          $AccountsTable,
                          BalanceEditLogRow,
                          $BalanceEditLogsTable
                        >(
                          currentTable: table,
                          referencedTable: $$AccountsTableReferences
                              ._balanceEditLogsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).balanceEditLogsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$AccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AccountsTable,
      AccountRow,
      $$AccountsTableFilterComposer,
      $$AccountsTableOrderingComposer,
      $$AccountsTableAnnotationComposer,
      $$AccountsTableCreateCompanionBuilder,
      $$AccountsTableUpdateCompanionBuilder,
      (AccountRow, $$AccountsTableReferences),
      AccountRow,
      PrefetchHooks Function({
        bool balanceSnapshotsRefs,
        bool balanceEditLogsRefs,
      })
    >;
typedef $$BalanceSnapshotsTableCreateCompanionBuilder =
    BalanceSnapshotsCompanion Function({
      required String accountId,
      required String recordDate,
      required int balanceCents,
      required String updatedAt,
      Value<int> rowid,
    });
typedef $$BalanceSnapshotsTableUpdateCompanionBuilder =
    BalanceSnapshotsCompanion Function({
      Value<String> accountId,
      Value<String> recordDate,
      Value<int> balanceCents,
      Value<String> updatedAt,
      Value<int> rowid,
    });

final class $$BalanceSnapshotsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $BalanceSnapshotsTable,
          BalanceSnapshotRow
        > {
  $$BalanceSnapshotsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $AccountsTable _accountIdTable(_$AppDatabase db) =>
      db.accounts.createAlias('balance_snapshots__account_id__accounts__id');

  $$AccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$BalanceSnapshotsTableFilterComposer
    extends Composer<_$AppDatabase, $BalanceSnapshotsTable> {
  $$BalanceSnapshotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get recordDate => $composableBuilder(
    column: $table.recordDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get balanceCents => $composableBuilder(
    column: $table.balanceCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$AccountsTableFilterComposer get accountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BalanceSnapshotsTableOrderingComposer
    extends Composer<_$AppDatabase, $BalanceSnapshotsTable> {
  $$BalanceSnapshotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get recordDate => $composableBuilder(
    column: $table.recordDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get balanceCents => $composableBuilder(
    column: $table.balanceCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$AccountsTableOrderingComposer get accountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BalanceSnapshotsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BalanceSnapshotsTable> {
  $$BalanceSnapshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get recordDate => $composableBuilder(
    column: $table.recordDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get balanceCents => $composableBuilder(
    column: $table.balanceCents,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$AccountsTableAnnotationComposer get accountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BalanceSnapshotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BalanceSnapshotsTable,
          BalanceSnapshotRow,
          $$BalanceSnapshotsTableFilterComposer,
          $$BalanceSnapshotsTableOrderingComposer,
          $$BalanceSnapshotsTableAnnotationComposer,
          $$BalanceSnapshotsTableCreateCompanionBuilder,
          $$BalanceSnapshotsTableUpdateCompanionBuilder,
          (BalanceSnapshotRow, $$BalanceSnapshotsTableReferences),
          BalanceSnapshotRow,
          PrefetchHooks Function({bool accountId})
        > {
  $$BalanceSnapshotsTableTableManager(
    _$AppDatabase db,
    $BalanceSnapshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BalanceSnapshotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BalanceSnapshotsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BalanceSnapshotsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> accountId = const Value.absent(),
                Value<String> recordDate = const Value.absent(),
                Value<int> balanceCents = const Value.absent(),
                Value<String> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BalanceSnapshotsCompanion(
                accountId: accountId,
                recordDate: recordDate,
                balanceCents: balanceCents,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String accountId,
                required String recordDate,
                required int balanceCents,
                required String updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => BalanceSnapshotsCompanion.insert(
                accountId: accountId,
                recordDate: recordDate,
                balanceCents: balanceCents,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BalanceSnapshotsTable, BalanceSnapshotRow>(
                    table,
                  ),
                  $$BalanceSnapshotsTableReferences(db, table, e),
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
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.accountId,
                        referencedTable: $$BalanceSnapshotsTableReferences
                            ._accountIdTable(db),
                        referencedColumn: $$BalanceSnapshotsTableReferences
                            ._accountIdTable(db)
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

typedef $$BalanceSnapshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BalanceSnapshotsTable,
      BalanceSnapshotRow,
      $$BalanceSnapshotsTableFilterComposer,
      $$BalanceSnapshotsTableOrderingComposer,
      $$BalanceSnapshotsTableAnnotationComposer,
      $$BalanceSnapshotsTableCreateCompanionBuilder,
      $$BalanceSnapshotsTableUpdateCompanionBuilder,
      (BalanceSnapshotRow, $$BalanceSnapshotsTableReferences),
      BalanceSnapshotRow,
      PrefetchHooks Function({bool accountId})
    >;
typedef $$BalanceEditLogsTableCreateCompanionBuilder =
    BalanceEditLogsCompanion Function({
      required String id,
      required String accountId,
      required String recordDate,
      required int previousCents,
      required int newCents,
      required String editedAt,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$BalanceEditLogsTableUpdateCompanionBuilder =
    BalanceEditLogsCompanion Function({
      Value<String> id,
      Value<String> accountId,
      Value<String> recordDate,
      Value<int> previousCents,
      Value<int> newCents,
      Value<String> editedAt,
      Value<String?> note,
      Value<int> rowid,
    });

final class $$BalanceEditLogsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $BalanceEditLogsTable,
          BalanceEditLogRow
        > {
  $$BalanceEditLogsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $AccountsTable _accountIdTable(_$AppDatabase db) =>
      db.accounts.createAlias('balance_edit_logs__account_id__accounts__id');

  $$AccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$BalanceEditLogsTableFilterComposer
    extends Composer<_$AppDatabase, $BalanceEditLogsTable> {
  $$BalanceEditLogsTableFilterComposer({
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

  ColumnFilters<String> get recordDate => $composableBuilder(
    column: $table.recordDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get previousCents => $composableBuilder(
    column: $table.previousCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get newCents => $composableBuilder(
    column: $table.newCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  $$AccountsTableFilterComposer get accountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BalanceEditLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $BalanceEditLogsTable> {
  $$BalanceEditLogsTableOrderingComposer({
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

  ColumnOrderings<String> get recordDate => $composableBuilder(
    column: $table.recordDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get previousCents => $composableBuilder(
    column: $table.previousCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get newCents => $composableBuilder(
    column: $table.newCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  $$AccountsTableOrderingComposer get accountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BalanceEditLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BalanceEditLogsTable> {
  $$BalanceEditLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get recordDate => $composableBuilder(
    column: $table.recordDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get previousCents => $composableBuilder(
    column: $table.previousCents,
    builder: (column) => column,
  );

  GeneratedColumn<int> get newCents =>
      $composableBuilder(column: $table.newCents, builder: (column) => column);

  GeneratedColumn<String> get editedAt =>
      $composableBuilder(column: $table.editedAt, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  $$AccountsTableAnnotationComposer get accountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BalanceEditLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BalanceEditLogsTable,
          BalanceEditLogRow,
          $$BalanceEditLogsTableFilterComposer,
          $$BalanceEditLogsTableOrderingComposer,
          $$BalanceEditLogsTableAnnotationComposer,
          $$BalanceEditLogsTableCreateCompanionBuilder,
          $$BalanceEditLogsTableUpdateCompanionBuilder,
          (BalanceEditLogRow, $$BalanceEditLogsTableReferences),
          BalanceEditLogRow,
          PrefetchHooks Function({bool accountId})
        > {
  $$BalanceEditLogsTableTableManager(
    _$AppDatabase db,
    $BalanceEditLogsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BalanceEditLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BalanceEditLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BalanceEditLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String> recordDate = const Value.absent(),
                Value<int> previousCents = const Value.absent(),
                Value<int> newCents = const Value.absent(),
                Value<String> editedAt = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BalanceEditLogsCompanion(
                id: id,
                accountId: accountId,
                recordDate: recordDate,
                previousCents: previousCents,
                newCents: newCents,
                editedAt: editedAt,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String accountId,
                required String recordDate,
                required int previousCents,
                required int newCents,
                required String editedAt,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BalanceEditLogsCompanion.insert(
                id: id,
                accountId: accountId,
                recordDate: recordDate,
                previousCents: previousCents,
                newCents: newCents,
                editedAt: editedAt,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BalanceEditLogsTable, BalanceEditLogRow>(table),
                  $$BalanceEditLogsTableReferences(db, table, e),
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
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.accountId,
                        referencedTable: $$BalanceEditLogsTableReferences
                            ._accountIdTable(db),
                        referencedColumn: $$BalanceEditLogsTableReferences
                            ._accountIdTable(db)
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

typedef $$BalanceEditLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BalanceEditLogsTable,
      BalanceEditLogRow,
      $$BalanceEditLogsTableFilterComposer,
      $$BalanceEditLogsTableOrderingComposer,
      $$BalanceEditLogsTableAnnotationComposer,
      $$BalanceEditLogsTableCreateCompanionBuilder,
      $$BalanceEditLogsTableUpdateCompanionBuilder,
      (BalanceEditLogRow, $$BalanceEditLogsTableReferences),
      BalanceEditLogRow,
      PrefetchHooks Function({bool accountId})
    >;
typedef $$PayCyclesTableCreateCompanionBuilder = PayCyclesCompanion Function({
  required String cycleKey,
  required String startDate,
  required String endDate,
  Value<bool> isManualOverride,
  Value<int> rowid,
});
typedef $$PayCyclesTableUpdateCompanionBuilder = PayCyclesCompanion Function({
  Value<String> cycleKey,
  Value<String> startDate,
  Value<String> endDate,
  Value<bool> isManualOverride,
  Value<int> rowid,
});

final class $$PayCyclesTableReferences
    extends BaseReferences<_$AppDatabase, $PayCyclesTable, PayCycleRow> {
  $$PayCyclesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CycleAdjustmentsTable, List<CycleAdjustmentRow>>
  _cycleAdjustmentsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.cycleAdjustments,
    aliasName: 'pay_cycles__cycle_key__cycle_adjustments__cycle_key',
  );

  $$CycleAdjustmentsTableProcessedTableManager get cycleAdjustmentsRefs {
    final manager =
        $$CycleAdjustmentsTableTableManager($_db, $_db.cycleAdjustments).filter(
          (f) =>
              f.cycleKey.cycleKey.sqlEquals($_itemColumn<String>('cycle_key')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _cycleAdjustmentsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PayCyclesTableFilterComposer
    extends Composer<_$AppDatabase, $PayCyclesTable> {
  $$PayCyclesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cycleKey => $composableBuilder(
    column: $table.cycleKey,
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

  ColumnFilters<bool> get isManualOverride => $composableBuilder(
    column: $table.isManualOverride,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> cycleAdjustmentsRefs(
    Expression<bool> Function($$CycleAdjustmentsTableFilterComposer f) f,
  ) {
    final $$CycleAdjustmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cycleKey,
      referencedTable: $db.cycleAdjustments,
      getReferencedColumn: (t) => t.cycleKey,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CycleAdjustmentsTableFilterComposer(
            $db: $db,
            $table: $db.cycleAdjustments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PayCyclesTableOrderingComposer
    extends Composer<_$AppDatabase, $PayCyclesTable> {
  $$PayCyclesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cycleKey => $composableBuilder(
    column: $table.cycleKey,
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

  ColumnOrderings<bool> get isManualOverride => $composableBuilder(
    column: $table.isManualOverride,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PayCyclesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PayCyclesTable> {
  $$PayCyclesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cycleKey =>
      $composableBuilder(column: $table.cycleKey, builder: (column) => column);

  GeneratedColumn<String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<String> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<bool> get isManualOverride => $composableBuilder(
    column: $table.isManualOverride,
    builder: (column) => column,
  );

  Expression<T> cycleAdjustmentsRefs<T extends Object>(
    Expression<T> Function($$CycleAdjustmentsTableAnnotationComposer a) f,
  ) {
    final $$CycleAdjustmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cycleKey,
      referencedTable: $db.cycleAdjustments,
      getReferencedColumn: (t) => t.cycleKey,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CycleAdjustmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.cycleAdjustments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PayCyclesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PayCyclesTable,
          PayCycleRow,
          $$PayCyclesTableFilterComposer,
          $$PayCyclesTableOrderingComposer,
          $$PayCyclesTableAnnotationComposer,
          $$PayCyclesTableCreateCompanionBuilder,
          $$PayCyclesTableUpdateCompanionBuilder,
          (PayCycleRow, $$PayCyclesTableReferences),
          PayCycleRow,
          PrefetchHooks Function({bool cycleAdjustmentsRefs})
        > {
  $$PayCyclesTableTableManager(_$AppDatabase db, $PayCyclesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PayCyclesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PayCyclesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PayCyclesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cycleKey = const Value.absent(),
                Value<String> startDate = const Value.absent(),
                Value<String> endDate = const Value.absent(),
                Value<bool> isManualOverride = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PayCyclesCompanion(
                cycleKey: cycleKey,
                startDate: startDate,
                endDate: endDate,
                isManualOverride: isManualOverride,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cycleKey,
                required String startDate,
                required String endDate,
                Value<bool> isManualOverride = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PayCyclesCompanion.insert(
                cycleKey: cycleKey,
                startDate: startDate,
                endDate: endDate,
                isManualOverride: isManualOverride,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PayCyclesTable, PayCycleRow>(table),
                  $$PayCyclesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({cycleAdjustmentsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (cycleAdjustmentsRefs) db.cycleAdjustments,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (cycleAdjustmentsRefs)
                    await $_getPrefetchedDataByColumns<
                      PayCycleRow,
                      $PayCyclesTable,
                      CycleAdjustmentRow,
                      $CycleAdjustmentsTable
                    >(
                      currentTable: table,
                      referencedTable: $$PayCyclesTableReferences
                          ._cycleAdjustmentsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$PayCyclesTableReferences(
                            db,
                            table,
                            p0,
                          ).cycleAdjustmentsRefs,
                      currentColumn: 'cycle_key',
                      referencedColumn: 'cycle_key',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$PayCyclesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PayCyclesTable,
      PayCycleRow,
      $$PayCyclesTableFilterComposer,
      $$PayCyclesTableOrderingComposer,
      $$PayCyclesTableAnnotationComposer,
      $$PayCyclesTableCreateCompanionBuilder,
      $$PayCyclesTableUpdateCompanionBuilder,
      (PayCycleRow, $$PayCyclesTableReferences),
      PayCycleRow,
      PrefetchHooks Function({bool cycleAdjustmentsRefs})
    >;
typedef $$CycleAdjustmentsTableCreateCompanionBuilder =
    CycleAdjustmentsCompanion Function({
      required String id,
      required String cycleKey,
      required String type,
      required int amountCents,
      Value<String?> label,
      required String createdAt,
      Value<int> rowid,
    });
typedef $$CycleAdjustmentsTableUpdateCompanionBuilder =
    CycleAdjustmentsCompanion Function({
      Value<String> id,
      Value<String> cycleKey,
      Value<String> type,
      Value<int> amountCents,
      Value<String?> label,
      Value<String> createdAt,
      Value<int> rowid,
    });

final class $$CycleAdjustmentsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $CycleAdjustmentsTable,
          CycleAdjustmentRow
        > {
  $$CycleAdjustmentsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PayCyclesTable _cycleKeyTable(_$AppDatabase db) => db.payCycles
      .createAlias('cycle_adjustments__cycle_key__pay_cycles__cycle_key');

  $$PayCyclesTableProcessedTableManager get cycleKey {
    final $_column = $_itemColumn<String>('cycle_key')!;

    final manager = $$PayCyclesTableTableManager(
      $_db,
      $_db.payCycles,
    ).filter((f) => f.cycleKey.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_cycleKeyTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CycleAdjustmentsTableFilterComposer
    extends Composer<_$AppDatabase, $CycleAdjustmentsTable> {
  $$CycleAdjustmentsTableFilterComposer({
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

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountCents => $composableBuilder(
    column: $table.amountCents,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PayCyclesTableFilterComposer get cycleKey {
    final $$PayCyclesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cycleKey,
      referencedTable: $db.payCycles,
      getReferencedColumn: (t) => t.cycleKey,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PayCyclesTableFilterComposer(
            $db: $db,
            $table: $db.payCycles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CycleAdjustmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $CycleAdjustmentsTable> {
  $$CycleAdjustmentsTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountCents => $composableBuilder(
    column: $table.amountCents,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PayCyclesTableOrderingComposer get cycleKey {
    final $$PayCyclesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cycleKey,
      referencedTable: $db.payCycles,
      getReferencedColumn: (t) => t.cycleKey,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PayCyclesTableOrderingComposer(
            $db: $db,
            $table: $db.payCycles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CycleAdjustmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CycleAdjustmentsTable> {
  $$CycleAdjustmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get amountCents => $composableBuilder(
    column: $table.amountCents,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PayCyclesTableAnnotationComposer get cycleKey {
    final $$PayCyclesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cycleKey,
      referencedTable: $db.payCycles,
      getReferencedColumn: (t) => t.cycleKey,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PayCyclesTableAnnotationComposer(
            $db: $db,
            $table: $db.payCycles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CycleAdjustmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CycleAdjustmentsTable,
          CycleAdjustmentRow,
          $$CycleAdjustmentsTableFilterComposer,
          $$CycleAdjustmentsTableOrderingComposer,
          $$CycleAdjustmentsTableAnnotationComposer,
          $$CycleAdjustmentsTableCreateCompanionBuilder,
          $$CycleAdjustmentsTableUpdateCompanionBuilder,
          (CycleAdjustmentRow, $$CycleAdjustmentsTableReferences),
          CycleAdjustmentRow,
          PrefetchHooks Function({bool cycleKey})
        > {
  $$CycleAdjustmentsTableTableManager(
    _$AppDatabase db,
    $CycleAdjustmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CycleAdjustmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CycleAdjustmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CycleAdjustmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> cycleKey = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<int> amountCents = const Value.absent(),
                Value<String?> label = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CycleAdjustmentsCompanion(
                id: id,
                cycleKey: cycleKey,
                type: type,
                amountCents: amountCents,
                label: label,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String cycleKey,
                required String type,
                required int amountCents,
                Value<String?> label = const Value.absent(),
                required String createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CycleAdjustmentsCompanion.insert(
                id: id,
                cycleKey: cycleKey,
                type: type,
                amountCents: amountCents,
                label: label,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CycleAdjustmentsTable, CycleAdjustmentRow>(
                    table,
                  ),
                  $$CycleAdjustmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({cycleKey = false}) {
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
                    if (cycleKey) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.cycleKey,
                        referencedTable: $$CycleAdjustmentsTableReferences
                            ._cycleKeyTable(db),
                        referencedColumn: $$CycleAdjustmentsTableReferences
                            ._cycleKeyTable(db)
                            .cycleKey,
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

typedef $$CycleAdjustmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CycleAdjustmentsTable,
      CycleAdjustmentRow,
      $$CycleAdjustmentsTableFilterComposer,
      $$CycleAdjustmentsTableOrderingComposer,
      $$CycleAdjustmentsTableAnnotationComposer,
      $$CycleAdjustmentsTableCreateCompanionBuilder,
      $$CycleAdjustmentsTableUpdateCompanionBuilder,
      (CycleAdjustmentRow, $$CycleAdjustmentsTableReferences),
      CycleAdjustmentRow,
      PrefetchHooks Function({bool cycleKey})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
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

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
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

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSettingRow,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingRow,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingRow>,
          ),
          AppSettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTable,
                    AppSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSettingRow,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingRow,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingRow>,
      ),
      AppSettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$AccountsTableTableManager get accounts =>
      $$AccountsTableTableManager(_db, _db.accounts);
  $$BalanceSnapshotsTableTableManager get balanceSnapshots =>
      $$BalanceSnapshotsTableTableManager(_db, _db.balanceSnapshots);
  $$BalanceEditLogsTableTableManager get balanceEditLogs =>
      $$BalanceEditLogsTableTableManager(_db, _db.balanceEditLogs);
  $$PayCyclesTableTableManager get payCycles =>
      $$PayCyclesTableTableManager(_db, _db.payCycles);
  $$CycleAdjustmentsTableTableManager get cycleAdjustments =>
      $$CycleAdjustmentsTableTableManager(_db, _db.cycleAdjustments);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
