import 'dart:convert';

const String appBackupFormat = 'cart_buddy_full_backup';
const int appBackupVersion = 2;
const int maxAppBackupBytes = 20 * 1024 * 1024;
const int maxAppBackupTrips = 10000;
const int maxAppBackupItems = 100000;
const int maxAppBackupCategories = 1000;
const int maxAppBackupPriceMemories = 100000;
const int maxAppBackupPriceHistory = 100000;
const int maxAppBackupInteger = 9223372036854775807;

/// Complete, versioned, portable snapshot of the local Cart Buddy database.
/// Monetary values are integer minor units (centavos/cents), never doubles.
/// This format is separate from the existing single-trip `.cartbuddy.json`
/// archive format.
class AppBackup {
  const AppBackup({
    required this.exportedAt,
    required this.trips,
    required this.categories,
    required this.items,
    required this.priceMemories,
    required this.priceHistory,
    required this.settings,
  });

  final DateTime exportedAt;
  final List<BackupTrip> trips;
  final List<BackupCategory> categories;
  final List<BackupItem> items;
  final List<BackupPriceMemory> priceMemories;
  final List<BackupPriceObservation> priceHistory;
  final BackupSettings settings;

  Map<String, Object?> toJson() => {
    'format': appBackupFormat,
    'version': appBackupVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'data': {
      'trips': trips.map((row) => row.toJson()).toList(growable: false),
      'categories': categories
          .map((row) => row.toJson())
          .toList(growable: false),
      'items': items.map((row) => row.toJson()).toList(growable: false),
      'priceMemories': priceMemories
          .map((row) => row.toJson())
          .toList(growable: false),
      'priceHistory': priceHistory
          .map((row) => row.toJson())
          .toList(growable: false),
      'settings': settings.toJson(),
    },
  };

  String encode() {
    _validateBackup(this);
    final encoded = const JsonEncoder.withIndent('  ').convert(toJson());
    if (utf8.encode(encoded).length > maxAppBackupBytes) {
      throw const FormatException('This full backup is larger than 20 MB.');
    }
    return encoded;
  }

  factory AppBackup.decode(String source) {
    if (utf8.encode(source).length > maxAppBackupBytes) {
      throw const FormatException('The selected backup is larger than 20 MB.');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('The selected backup is not valid JSON.');
    }

    final root = _readMap(decoded, 'backup');
    if (_readString(root['format'], 'format', maxLength: 64) !=
        appBackupFormat) {
      throw const FormatException('This is not a Cart Buddy full backup.');
    }
    final version = _readInt(root['version'], 'version', min: 1);
    // Version 1 backups predate dated price observations. They remain
    // restorable; their price history starts empty rather than guessing dates.
    if (version != 1 && version != appBackupVersion) {
      throw FormatException(
        'This backup uses version $version, which this app does not support.',
      );
    }

    final data = _readMap(root['data'], 'data');
    final trips =
        _readList(data['trips'], 'data.trips', maxLength: maxAppBackupTrips)
            .asMap()
            .entries
            .map(
              (entry) =>
                  BackupTrip.fromJson(entry.value, 'data.trips[${entry.key}]'),
            )
            .toList(growable: false);
    final categories =
        _readList(
              data['categories'],
              'data.categories',
              maxLength: maxAppBackupCategories,
            )
            .asMap()
            .entries
            .map(
              (entry) => BackupCategory.fromJson(
                entry.value,
                'data.categories[${entry.key}]',
              ),
            )
            .toList(growable: false);
    final items =
        _readList(data['items'], 'data.items', maxLength: maxAppBackupItems)
            .asMap()
            .entries
            .map(
              (entry) =>
                  BackupItem.fromJson(entry.value, 'data.items[${entry.key}]'),
            )
            .toList(growable: false);
    final memories =
        _readList(
              data['priceMemories'],
              'data.priceMemories',
              maxLength: maxAppBackupPriceMemories,
            )
            .asMap()
            .entries
            .map(
              (entry) => BackupPriceMemory.fromJson(
                entry.value,
                'data.priceMemories[${entry.key}]',
              ),
            )
            .toList(growable: false);

    final history = version == 1
        ? const <BackupPriceObservation>[]
        : _readList(
                data['priceHistory'],
                'data.priceHistory',
                maxLength: maxAppBackupPriceHistory,
              )
              .asMap()
              .entries
              .map(
                (entry) => BackupPriceObservation.fromJson(
                  entry.value,
                  'data.priceHistory[${entry.key}]',
                ),
              )
              .toList(growable: false);

    final backup = AppBackup(
      exportedAt: _readDateTime(root['exportedAt'], 'exportedAt'),
      trips: trips,
      categories: categories,
      items: items,
      priceMemories: memories,
      priceHistory: history,
      settings: BackupSettings.fromJson(data['settings'], 'data.settings'),
    );
    _validateBackup(backup);
    return backup;
  }
}

class BackupTrip {
  const BackupTrip({
    required this.id,
    required this.name,
    required this.budgetMinor,
    required this.status,
    required this.createdAt,
    required this.finishedAt,
    required this.finishedSpentMinor,
    required this.finishedItemCount,
    required this.finishedCartItemCount,
    required this.starterListPrepared,
  });

  final int id;
  final String name;
  final int budgetMinor;
  final String status;
  final DateTime createdAt;
  final DateTime? finishedAt;
  final int? finishedSpentMinor;
  final int? finishedItemCount;
  final int? finishedCartItemCount;
  final bool starterListPrepared;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'budgetMinor': budgetMinor,
    'status': status,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'finishedAt': finishedAt?.toUtc().toIso8601String(),
    'finishedSpentMinor': finishedSpentMinor,
    'finishedItemCount': finishedItemCount,
    'finishedCartItemCount': finishedCartItemCount,
    'starterListPrepared': starterListPrepared,
  };

  factory BackupTrip.fromJson(Object? value, String path) {
    final map = _readMap(value, path);
    return BackupTrip(
      id: _readInt(map['id'], '$path.id', min: 1),
      name: _readString(map['name'], '$path.name', maxLength: 80),
      budgetMinor: _readInt(
        map['budgetMinor'],
        '$path.budgetMinor',
        max: maxAppBackupInteger,
      ),
      status: _readString(map['status'], '$path.status', maxLength: 16),
      createdAt: _readDateTime(map['createdAt'], '$path.createdAt'),
      finishedAt: _readNullableDateTime(map['finishedAt'], '$path.finishedAt'),
      finishedSpentMinor: _readNullableInt(
        map['finishedSpentMinor'],
        '$path.finishedSpentMinor',
      ),
      finishedItemCount: _readNullableInt(
        map['finishedItemCount'],
        '$path.finishedItemCount',
      ),
      finishedCartItemCount: _readNullableInt(
        map['finishedCartItemCount'],
        '$path.finishedCartItemCount',
      ),
      starterListPrepared: _readBool(
        map['starterListPrepared'],
        '$path.starterListPrepared',
      ),
    );
  }
}

class BackupCategory {
  const BackupCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.sortOrder,
    required this.isDefault,
  });

  final int id;
  final String name;
  final String icon;
  final int sortOrder;
  final bool isDefault;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'sortOrder': sortOrder,
    'isDefault': isDefault,
  };

  factory BackupCategory.fromJson(Object? value, String path) {
    final map = _readMap(value, path);
    return BackupCategory(
      id: _readInt(map['id'], '$path.id', min: 1),
      name: _readString(map['name'], '$path.name', maxLength: 40),
      icon: _readString(map['icon'], '$path.icon', maxLength: 32),
      sortOrder: _readInt(map['sortOrder'], '$path.sortOrder', max: 1000000),
      isDefault: _readBool(map['isDefault'], '$path.isDefault'),
    );
  }
}

class BackupItem {
  const BackupItem({
    required this.id,
    required this.tripId,
    required this.name,
    required this.categoryId,
    required this.quantity,
    required this.plannedPriceMinor,
    required this.actualPriceMinor,
    required this.inCart,
    required this.createdAt,
  });

  final int id;
  final int tripId;
  final String name;
  final int categoryId;
  final int quantity;
  final int? plannedPriceMinor;
  final int? actualPriceMinor;
  final bool inCart;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'tripId': tripId,
    'name': name,
    'categoryId': categoryId,
    'quantity': quantity,
    'plannedPriceMinor': plannedPriceMinor,
    'actualPriceMinor': actualPriceMinor,
    'inCart': inCart,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };

  factory BackupItem.fromJson(Object? value, String path) {
    final map = _readMap(value, path);
    return BackupItem(
      id: _readInt(map['id'], '$path.id', min: 1),
      tripId: _readInt(map['tripId'], '$path.tripId', min: 1),
      name: _readString(map['name'], '$path.name', maxLength: 100),
      categoryId: _readInt(map['categoryId'], '$path.categoryId', min: 1),
      quantity: _readInt(map['quantity'], '$path.quantity', min: 1, max: 9999),
      plannedPriceMinor: _readNullableInt(
        map['plannedPriceMinor'],
        '$path.plannedPriceMinor',
      ),
      actualPriceMinor: _readNullableInt(
        map['actualPriceMinor'],
        '$path.actualPriceMinor',
      ),
      inCart: _readBool(map['inCart'], '$path.inCart'),
      createdAt: _readDateTime(map['createdAt'], '$path.createdAt'),
    );
  }
}

class BackupPriceMemory {
  const BackupPriceMemory({
    required this.normalizedName,
    required this.lastPriceMinor,
    required this.categoryId,
  });

  final String normalizedName;
  final int lastPriceMinor;
  final int? categoryId;

  Map<String, Object?> toJson() => {
    'normalizedName': normalizedName,
    'lastPriceMinor': lastPriceMinor,
    'categoryId': categoryId,
  };

  factory BackupPriceMemory.fromJson(Object? value, String path) {
    final map = _readMap(value, path);
    return BackupPriceMemory(
      normalizedName: _readString(
        map['normalizedName'],
        '$path.normalizedName',
        maxLength: 100,
      ),
      lastPriceMinor: _readInt(
        map['lastPriceMinor'],
        '$path.lastPriceMinor',
        max: maxAppBackupInteger,
      ),
      categoryId: _readNullableInt(map['categoryId'], '$path.categoryId'),
    );
  }
}

/// Portable, dated record of an actual unit price confirmed in the cart.
class BackupPriceObservation {
  const BackupPriceObservation({
    required this.normalizedName,
    required this.priceMinor,
    required this.categoryId,
    required this.tripId,
    required this.observedAt,
  });

  final String normalizedName;
  final int priceMinor;
  final int? categoryId;
  final int? tripId;
  final DateTime observedAt;

  Map<String, Object?> toJson() => {
    'normalizedName': normalizedName,
    'priceMinor': priceMinor,
    'categoryId': categoryId,
    'tripId': tripId,
    'observedAt': observedAt.toUtc().toIso8601String(),
  };

  factory BackupPriceObservation.fromJson(Object? value, String path) {
    final map = _readMap(value, path);
    return BackupPriceObservation(
      normalizedName: _readString(
        map['normalizedName'],
        '$path.normalizedName',
        maxLength: 100,
      ),
      priceMinor: _readInt(
        map['priceMinor'],
        '$path.priceMinor',
        max: maxAppBackupInteger,
      ),
      categoryId: _readNullableInt(map['categoryId'], '$path.categoryId'),
      tripId: _readNullableInt(map['tripId'], '$path.tripId'),
      observedAt: _readDateTime(map['observedAt'], '$path.observedAt'),
    );
  }
}

class BackupSettings {
  const BackupSettings({
    required this.id,
    required this.currencySymbol,
    required this.themeMode,
  });

  final int id;
  final String currencySymbol;
  final String themeMode;

  Map<String, Object?> toJson() => {
    'id': id,
    'currencySymbol': currencySymbol,
    'themeMode': themeMode,
  };

  factory BackupSettings.fromJson(Object? value, String path) {
    final map = _readMap(value, path);
    return BackupSettings(
      id: _readInt(map['id'], '$path.id', min: 1),
      currencySymbol: _readString(
        map['currencySymbol'],
        '$path.currencySymbol',
        maxLength: 8,
      ),
      themeMode: _readString(map['themeMode'], '$path.themeMode', maxLength: 8),
    );
  }
}

void _validateBackup(AppBackup backup) {
  if (backup.trips.length > maxAppBackupTrips ||
      backup.items.length > maxAppBackupItems ||
      backup.categories.isEmpty ||
      backup.categories.length > maxAppBackupCategories ||
      backup.priceMemories.length > maxAppBackupPriceMemories ||
      backup.priceHistory.length > maxAppBackupPriceHistory) {
    throw const FormatException('The backup contains too many records.');
  }

  final tripIds = <int>{};
  for (final trip in backup.trips) {
    if (!tripIds.add(trip.id)) {
      throw const FormatException('The backup contains duplicate trip IDs.');
    }
    if (trip.name.trim().isEmpty ||
        !const {'planning', 'shopping', 'finished'}.contains(trip.status)) {
      throw const FormatException('The backup contains an invalid trip.');
    }
    if (trip.finishedAt != null && trip.finishedAt!.isBefore(trip.createdAt)) {
      throw const FormatException('A trip finishes before it was created.');
    }
    final finishedCount = trip.finishedItemCount;
    final cartCount = trip.finishedCartItemCount;
    if (finishedCount != null &&
        cartCount != null &&
        cartCount > finishedCount) {
      throw const FormatException('A trip has an invalid finished item count.');
    }
  }

  final categoryIds = <int>{};
  final categoryNames = <String>{};
  for (final category in backup.categories) {
    if (!categoryIds.add(category.id)) {
      throw const FormatException(
        'The backup contains duplicate category IDs.',
      );
    }
    if (category.name.trim().isEmpty ||
        !categoryNames.add(category.name.trim().toLowerCase())) {
      throw const FormatException(
        'The backup contains an invalid or duplicate category.',
      );
    }
  }

  final itemIds = <int>{};
  for (final item in backup.items) {
    if (!itemIds.add(item.id)) {
      throw const FormatException('The backup contains duplicate item IDs.');
    }
    if (!tripIds.contains(item.tripId) ||
        !categoryIds.contains(item.categoryId)) {
      throw const FormatException(
        'An item refers to a missing trip or category.',
      );
    }
    _validateLineTotal(item.plannedPriceMinor, item.quantity);
    _validateLineTotal(item.actualPriceMinor, item.quantity);
  }

  final memoryNames = <String>{};
  for (final memory in backup.priceMemories) {
    if (memory.normalizedName.trim().isEmpty ||
        memory.normalizedName != _normalizeMemoryName(memory.normalizedName) ||
        !memoryNames.add(memory.normalizedName)) {
      throw const FormatException(
        'The backup contains an invalid or duplicate price memory.',
      );
    }
    if (memory.categoryId != null && !categoryIds.contains(memory.categoryId)) {
      throw const FormatException(
        'A price memory refers to a missing category.',
      );
    }
  }

  for (final observation in backup.priceHistory) {
    if (observation.normalizedName.trim().isEmpty ||
        observation.normalizedName !=
            _normalizeMemoryName(observation.normalizedName) ||
        observation.priceMinor < 0 ||
        (observation.categoryId != null &&
            !categoryIds.contains(observation.categoryId)) ||
        (observation.tripId != null && !tripIds.contains(observation.tripId))) {
      throw const FormatException(
        'The backup contains an invalid price-history observation.',
      );
    }
  }

  if (backup.settings.id != 1 ||
      backup.settings.currencySymbol.trim().isEmpty ||
      backup.settings.currencySymbol.contains(RegExp(r'\s')) ||
      !const {'system', 'light', 'dark'}.contains(backup.settings.themeMode)) {
    throw const FormatException('The backup contains invalid app settings.');
  }
}

String _normalizeMemoryName(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

void _validateLineTotal(int? unitPriceMinor, int quantity) {
  if (unitPriceMinor == null) return;
  if (unitPriceMinor < 0 ||
      (unitPriceMinor != 0 &&
          unitPriceMinor > maxAppBackupInteger ~/ quantity)) {
    throw const FormatException(
      'The backup contains an invalid or oversized item price.',
    );
  }
}

Map<String, Object?> _readMap(Object? value, String path) {
  if (value is! Map) throw FormatException('$path must be an object.');
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String)
      throw FormatException('$path has an invalid key.');
    result[entry.key as String] = entry.value;
  }
  return result;
}

List<Object?> _readList(Object? value, String path, {required int maxLength}) {
  if (value is! List || value.length > maxLength) {
    throw FormatException(
      '$path must be a list with at most $maxLength entries.',
    );
  }
  return List<Object?>.from(value);
}

String _readString(Object? value, String path, {required int maxLength}) {
  if (value is! String || value.trim().isEmpty || value.length > maxLength) {
    throw FormatException(
      '$path must be a non-empty string of at most $maxLength characters.',
    );
  }
  return value;
}

int _readInt(
  Object? value,
  String path, {
  int min = 0,
  int max = maxAppBackupInteger,
}) {
  if (value is! int || value < min || value > max) {
    throw FormatException('$path must be an integer between $min and $max.');
  }
  return value;
}

int? _readNullableInt(Object? value, String path) =>
    value == null ? null : _readInt(value, path, max: maxAppBackupInteger);

bool _readBool(Object? value, String path) {
  if (value is! bool) throw FormatException('$path must be true or false.');
  return value;
}

DateTime _readDateTime(Object? value, String path) {
  if (value is! String) throw FormatException('$path must be an ISO date.');
  try {
    return DateTime.parse(value);
  } on FormatException {
    throw FormatException('$path is not a valid date.');
  }
}

DateTime? _readNullableDateTime(Object? value, String path) =>
    value == null ? null : _readDateTime(value, path);
