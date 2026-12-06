import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../domain/price_memory.dart';
import '../domain/price_insight.dart';
import '../domain/trip_summary.dart';
import '../domain/trip_archive.dart';

part 'database.g.dart';

class Trips extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get budget => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('planning'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  IntColumn get finishedSpent => integer().nullable()();
  IntColumn get finishedItemCount => integer().nullable()();
  IntColumn get finishedCartItemCount => integer().nullable()();
  BoolColumn get starterListPrepared =>
      boolean().withDefault(const Constant(false))();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  TextColumn get icon => text().withDefault(const Constant('🛍️'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

class Items extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get tripId =>
      integer().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get quantity => integer().withDefault(const Constant(1))();
  IntColumn get plannedPrice => integer().nullable()();
  IntColumn get actualPrice => integer().nullable()();
  BoolColumn get inCart => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class PriceMemories extends Table {
  TextColumn get normalizedName => text()();
  IntColumn get lastPrice => integer()();
  IntColumn get categoryId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();

  @override
  Set<Column<Object>> get primaryKey => {normalizedName};
}

/// A dated observation of a price the user actually confirmed in the cart.
/// Planned list estimates are deliberately not written to this table.
class PriceHistories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get normalizedName => text()();
  IntColumn get priceMinor => integer()();
  IntColumn get categoryId => integer().nullable().references(
    Categories,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get tripId => integer().nullable().references(
    Trips,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get observedAt => dateTime().withDefault(currentDateAndTime)();
}

class AppSettings extends Table {
  IntColumn get id => integer()();
  TextColumn get currencySymbol => text().withDefault(const Constant('₱'))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class _HouseholdStarterItem {
  const _HouseholdStarterItem(this.name, this.categoryName, this.quantity);

  final String name;
  final String categoryName;
  final int quantity;
}

// These are convenience defaults, not a locked catalog. Each entry becomes
// an ordinary Item row and can be renamed, repriced, recategorized, or deleted.
const List<_HouseholdStarterItem> _householdStarterItems = [
  _HouseholdStarterItem('Canton', 'Foods', 1),
  _HouseholdStarterItem('Noodles', 'Foods', 1),
  _HouseholdStarterItem('Ginisa', 'Foods', 1),
  _HouseholdStarterItem('Patis', 'Foods', 1),
  _HouseholdStarterItem('Suka', 'Foods', 2),
  _HouseholdStarterItem('Toyo', 'Foods', 2),
  _HouseholdStarterItem('Asin', 'Foods', 1),
  _HouseholdStarterItem('Asukal', 'Foods', 1),
  _HouseholdStarterItem('Paminta', 'Foods', 1),
  _HouseholdStarterItem('Bitsin', 'Foods', 1),
  _HouseholdStarterItem('Corned beef', 'Foods', 1),
  _HouseholdStarterItem('Meat Loaf', 'Foods', 1),
  _HouseholdStarterItem('Sardines', 'Foods', 1),
  _HouseholdStarterItem('Seasoning (Toyo)', 'Foods', 1),
  _HouseholdStarterItem('Tomato sauce', 'Foods', 1),
  _HouseholdStarterItem('Tomato Paste', 'Foods', 1),
  _HouseholdStarterItem('Kape', 'Foods', 1),
  _HouseholdStarterItem('Butter', 'Foods', 1),
  _HouseholdStarterItem('Knorr cubes', 'Foods', 1),
  _HouseholdStarterItem('Sinigang mix', 'Foods', 1),
  _HouseholdStarterItem('Evap', 'Foods', 2),
  _HouseholdStarterItem('Condensed', 'Foods', 2),
  _HouseholdStarterItem('Mang Tomas', 'Foods', 1),
  _HouseholdStarterItem('Zesto', 'Drinks', 1),
  _HouseholdStarterItem('Candy', 'Snacks', 1),
  _HouseholdStarterItem('Chichirya', 'Snacks', 1),
  _HouseholdStarterItem('Bareta', 'Household', 1),
  _HouseholdStarterItem('Zonrox large', 'Household', 1),
  _HouseholdStarterItem('Zonrox small', 'Household', 2),
  _HouseholdStarterItem('Fabcon', 'Household', 2),
  _HouseholdStarterItem('Albatross', 'Household', 1),
  _HouseholdStarterItem('Ariel Powder', 'Household', 1),
  _HouseholdStarterItem('Alcohol', 'Personal Care', 2),
  _HouseholdStarterItem('Safeguard', 'Personal Care', 1),
  _HouseholdStarterItem('Conditioner', 'Personal Care', 1),
  _HouseholdStarterItem('Listerine', 'Personal Care', 1),
  _HouseholdStarterItem('Napkin (triple pack, pink)', 'Personal Care', 2),
  _HouseholdStarterItem('Napkin (ultra thin)', 'Personal Care', 2),
  // Product names below are ambiguous, so they begin in Others and can be
  // moved by the user from the existing item editor.
  _HouseholdStarterItem('Smart', 'Others', 2),
  _HouseholdStarterItem('Unique', 'Others', 1),
  _HouseholdStarterItem('Dog Food', 'Others', 1),
];

@DriftDatabase(
  tables: [
    Trips,
    Categories,
    Items,
    PriceMemories,
    PriceHistories,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor executor) : super(executor);

  factory AppDatabase.defaults() {
    return AppDatabase(driftDatabase(name: 'cart_buddy'));
  }

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      for (final category in _defaultCategoryCompanions) {
        await into(categories).insert(category);
      }
      await into(
        appSettings,
      ).insert(AppSettingsCompanion.insert(id: const Value<int>(1)));
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(trips, trips.finishedSpent);
        await migrator.addColumn(trips, trips.finishedItemCount);
        await migrator.addColumn(trips, trips.finishedCartItemCount);
        await migrator.createTable(appSettings);
        await into(
          appSettings,
        ).insert(AppSettingsCompanion.insert(id: const Value<int>(1)));
      }
      if (from < 3) {
        await migrator.addColumn(trips, trips.starterListPrepared);
      }
      if (from < 4) {
        // Do not backfill from legacy item.createdAt: it is the item creation
        // date, not a reliable record of when an actual price was confirmed.
        await migrator.createTable(priceHistories);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static final List<CategoriesCompanion> _defaultCategoryCompanions = [
    CategoriesCompanion.insert(
      name: 'Foods',
      icon: const Value('🥬'),
      sortOrder: const Value(0),
      isDefault: const Value(true),
    ),
    CategoriesCompanion.insert(
      name: 'Snacks',
      icon: const Value('🍿'),
      sortOrder: const Value(1),
      isDefault: const Value(true),
    ),
    CategoriesCompanion.insert(
      name: 'Drinks',
      icon: const Value('🥤'),
      sortOrder: const Value(2),
      isDefault: const Value(true),
    ),
    CategoriesCompanion.insert(
      name: 'Household',
      icon: const Value('🏠'),
      sortOrder: const Value(3),
      isDefault: const Value(true),
    ),
    CategoriesCompanion.insert(
      name: 'Personal Care',
      icon: const Value('🧴'),
      sortOrder: const Value(4),
      isDefault: const Value(true),
    ),
    CategoriesCompanion.insert(
      name: 'Others',
      icon: const Value('🛍️'),
      sortOrder: const Value(5),
      isDefault: const Value(true),
    ),
  ];

  Future<int> ensureActiveTrip() async {
    await _backfillPriceMemoriesIfEmpty();
    final active =
        await (select(trips)
              ..where(
                (trip) =>
                    trip.status.equals('planning') |
                    trip.status.equals('shopping'),
              )
              ..orderBy([(trip) => OrderingTerm.desc(trip.createdAt)])
              ..limit(1))
            .getSingleOrNull();

    if (active != null) {
      // One-time upgrade behavior: seed a legacy active trip only if it is
      // still empty. Existing active lists are never modified.
      if (!active.starterListPrepared) {
        await transaction(() async {
          // Claim legacy initialization with one conditional write. If two
          // startup paths reach this method together, only the first
          // transaction can change false -> true and seed the starter rows.
          // The claim and inserts commit (or roll back) as one transaction.
          final claimed =
              await (update(trips)..where(
                    (trip) =>
                        trip.id.equals(active.id) &
                        trip.starterListPrepared.equals(false) &
                        (trip.status.equals('planning') |
                            trip.status.equals('shopping')),
                  ))
                  .write(
                    const TripsCompanion(starterListPrepared: Value(true)),
                  );
          if (claimed == 0) return;

          final currentItems = await (select(
            items,
          )..where((row) => row.tripId.equals(active.id))).get();
          if (currentItems.isEmpty) {
            await _insertHouseholdStarterItems(active.id);
          }
        });
      }
      return active.id;
    }

    return startNewTrip(name: 'My grocery trip', budgetMinor: 0);
  }

  Future<int> createTrip({required String name, int budgetMinor = 0}) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Trip name cannot be empty.');
    if (cleanName.length > 80)
      throw ArgumentError('Trip name must be 80 characters or fewer.');
    if (budgetMinor < 0) throw ArgumentError.value(budgetMinor, 'budgetMinor');

    return into(trips).insert(
      TripsCompanion.insert(
        name: cleanName,
        budget: Value(budgetMinor),
        starterListPrepared: const Value(true),
      ),
    );
  }

  Stream<Trip?> watchActiveTrip() {
    return (select(trips)
          ..where(
            (trip) =>
                trip.status.equals('planning') | trip.status.equals('shopping'),
          )
          ..orderBy([(trip) => OrderingTerm.desc(trip.createdAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<List<Trip>> watchFinishedTrips() {
    return (select(trips)
          ..where((trip) => trip.status.equals('finished'))
          ..orderBy([
            (trip) => OrderingTerm.desc(trip.finishedAt),
            (trip) => OrderingTerm.desc(trip.createdAt),
          ]))
        .watch();
  }

  Stream<AppSetting> watchSettings() {
    return (select(
      appSettings,
    )..where((setting) => setting.id.equals(1))).watchSingle();
  }

  Future<void> updateCurrencySymbol(String symbol) async {
    final cleanSymbol = symbol.trim();
    if (cleanSymbol.isEmpty) throw ArgumentError('Enter a currency symbol.');
    if (cleanSymbol.length > 8) {
      throw ArgumentError('Currency symbols must be 8 characters or fewer.');
    }
    if (cleanSymbol.contains(RegExp(r'\s'))) {
      throw ArgumentError('Currency symbols cannot contain spaces.');
    }
    await _ensureSettingsRow();
    await (update(appSettings)..where((setting) => setting.id.equals(1))).write(
      AppSettingsCompanion(currencySymbol: Value(cleanSymbol)),
    );
  }

  Future<void> updateThemeMode(String mode) async {
    if (!const {'system', 'light', 'dark'}.contains(mode)) {
      throw ArgumentError.value(mode, 'mode');
    }
    await _ensureSettingsRow();
    await (update(appSettings)..where((setting) => setting.id.equals(1))).write(
      AppSettingsCompanion(themeMode: Value(mode)),
    );
  }

  Future<void> _ensureSettingsRow() async {
    final settings = await (select(
      appSettings,
    )..where((row) => row.id.equals(1))).getSingleOrNull();
    if (settings == null) {
      await into(
        appSettings,
      ).insert(AppSettingsCompanion.insert(id: const Value<int>(1)));
    }
  }

  Stream<List<Category>> watchCategories() {
    return (select(categories)..orderBy([
          (category) => OrderingTerm.asc(category.sortOrder),
          (category) => OrderingTerm.asc(category.id),
        ]))
        .watch();
  }

  Stream<List<Item>> watchItems(int tripId) {
    return (select(items)
          ..where((item) => item.tripId.equals(tripId))
          ..orderBy([
            (item) => OrderingTerm.asc(item.createdAt),
            (item) => OrderingTerm.asc(item.id),
          ]))
        .watch();
  }

  Future<void> updateTripBudget(int tripId, int budgetMinor) async {
    if (budgetMinor < 0) throw ArgumentError.value(budgetMinor, 'budgetMinor');
    await (update(trips)..where((trip) => trip.id.equals(tripId))).write(
      TripsCompanion(budget: Value(budgetMinor)),
    );
  }

  /// Learns from saved list/cart rows when upgrading an existing installation.
  /// Newer rows win; once at least one memory exists, future launches leave it
  /// alone so a fresh confirmation is never overwritten by older trip data.
  Future<void> _backfillPriceMemoriesIfEmpty() async {
    await transaction(() async {
      final firstMemory = await (select(
        priceMemories,
      )..limit(1)).getSingleOrNull();
      if (firstMemory != null) return;

      final existingItems =
          await (select(items)
                ..where(
                  (item) =>
                      item.actualPrice.isNotNull() |
                      item.plannedPrice.isNotNull(),
                )
                ..orderBy([
                  (item) => OrderingTerm.desc(item.createdAt),
                  (item) => OrderingTerm.desc(item.id),
                ]))
              .get();
      final rememberedNames = <String>{};
      for (final item in existingItems) {
        final price = item.actualPrice ?? item.plannedPrice;
        if (price == null) continue;
        final normalizedName = normalizePriceMemoryName(item.name);
        if (normalizedName.isEmpty || !rememberedNames.add(normalizedName)) {
          continue;
        }
        await into(priceMemories).insert(
          PriceMemoriesCompanion.insert(
            normalizedName: normalizedName,
            lastPrice: price,
            categoryId: Value(item.categoryId),
          ),
        );
      }
    });
  }

  /// Finds previously confirmed products matching the typed product name.
  /// Matching is local-only and limited to a small set for autocomplete.
  Future<List<PriceMemory>> searchPriceMemories(String query) async {
    final normalized = normalizePriceMemoryName(query);
    if (normalized.length < 2) return const [];

    return (select(priceMemories)
          ..where((memory) => memory.normalizedName.like('%$normalized%'))
          ..orderBy([(memory) => OrderingTerm.asc(memory.normalizedName)])
          ..limit(8))
        .get();
  }

  Future<void> _rememberPrice({
    required String name,
    required int priceMinor,
    required int categoryId,
  }) async {
    final normalizedName = normalizePriceMemoryName(name);
    if (normalizedName.isEmpty || priceMinor < 0) return;

    await into(priceMemories).insertOnConflictUpdate(
      PriceMemoriesCompanion.insert(
        normalizedName: normalizedName,
        lastPrice: priceMinor,
        categoryId: Value(categoryId),
      ),
    );
  }

  /// Watches one summary per product, newest observation first.
  Stream<List<PriceInsight>> watchPriceInsights() {
    return (select(priceHistories)..orderBy([
          (row) => OrderingTerm.desc(row.observedAt),
          (row) => OrderingTerm.desc(row.id),
        ]))
        .watch()
        .map(_summarizePriceHistory);
  }

  /// Returns all actual-price observations for a normalized product name.
  /// Newest observations are returned first.
  Future<List<PriceHistory>> getPriceHistory(String productName) async {
    final normalizedName = normalizePriceMemoryName(productName);
    if (normalizedName.isEmpty) return const [];
    return (select(priceHistories)
          ..where((row) => row.normalizedName.equals(normalizedName))
          ..orderBy([
            (row) => OrderingTerm.desc(row.observedAt),
            (row) => OrderingTerm.desc(row.id),
          ]))
        .get();
  }

  List<PriceInsight> _summarizePriceHistory(List<PriceHistory> rows) {
    final grouped = <String, List<PriceHistory>>{};
    for (final row in rows) {
      grouped.putIfAbsent(row.normalizedName, () => <PriceHistory>[]).add(row);
    }

    return grouped.entries
        .map((entry) {
          final observations = entry.value;
          final prices = observations.map((row) => row.priceMinor).toList();
          final sum = prices.fold<BigInt>(
            BigInt.zero,
            (total, price) => total + BigInt.from(price),
          );
          final count = BigInt.from(prices.length);
          // Round the average to the nearest centavo without overflowing a 64-bit
          // integer while summing many observations.
          final average = (sum + (count ~/ BigInt.from(2))) ~/ count;

          return PriceInsight(
            normalizedName: entry.key,
            latestPriceMinor: observations.first.priceMinor,
            previousPriceMinor: observations.length > 1
                ? observations[1].priceMinor
                : null,
            averagePriceMinor: average.toInt(),
            lowestPriceMinor: prices.reduce((a, b) => a < b ? a : b),
            highestPriceMinor: prices.reduce((a, b) => a > b ? a : b),
            observationCount: observations.length,
            lastObservedAt: observations.first.observedAt,
            categoryId: observations.first.categoryId,
          );
        })
        .toList(growable: false);
  }

  Future<void> _recordPriceObservation({
    required String name,
    required int priceMinor,
    required int categoryId,
    required int tripId,
  }) async {
    final normalizedName = normalizePriceMemoryName(name);
    if (normalizedName.isEmpty || priceMinor < 0) return;

    // A product may be entered more than once in one trip. Avoid treating an
    // identical consecutive confirmation as another independent observation.
    final latestForTrip =
        await (select(priceHistories)
              ..where(
                (row) =>
                    row.normalizedName.equals(normalizedName) &
                    row.tripId.equals(tripId),
              )
              ..orderBy([
                (row) => OrderingTerm.desc(row.observedAt),
                (row) => OrderingTerm.desc(row.id),
              ])
              ..limit(1))
            .getSingleOrNull();
    if (latestForTrip?.priceMinor == priceMinor) return;

    await into(priceHistories).insert(
      PriceHistoriesCompanion.insert(
        normalizedName: normalizedName,
        priceMinor: priceMinor,
        categoryId: Value(categoryId),
        tripId: Value(tripId),
      ),
    );
  }

  /// Inserts a price scanned (or typed) by the user directly into the cart.
  ///
  /// The item, trip status, price memory, and history update are atomic.
  Future<int> addScannedItemToCart({
    required int tripId,
    required String name,
    required int categoryId,
    required int quantity,
    required int actualPriceMinor,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Item name cannot be empty.');
    if (quantity < 1 || quantity > 9999) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Use a quantity from 1 to 9,999.',
      );
    }
    if (actualPriceMinor < 0) {
      throw ArgumentError.value(actualPriceMinor, 'actualPriceMinor');
    }
    _checkedLineTotal(actualPriceMinor, quantity);

    return transaction(() async {
      final itemId = await into(items).insert(
        ItemsCompanion.insert(
          tripId: tripId,
          name: cleanName,
          categoryId: categoryId,
          quantity: Value(quantity),
          actualPrice: Value(actualPriceMinor),
          inCart: const Value(true),
        ),
      );
      await (update(trips)..where((trip) => trip.id.equals(tripId))).write(
        const TripsCompanion(status: Value('shopping')),
      );
      await _rememberPrice(
        name: cleanName,
        priceMinor: actualPriceMinor,
        categoryId: categoryId,
      );
      await _recordPriceObservation(
        name: cleanName,
        priceMinor: actualPriceMinor,
        categoryId: categoryId,
        tripId: tripId,
      );
      return itemId;
    });
  }

  Future<int> addItem({
    required int tripId,
    required String name,
    required int categoryId,
    required int quantity,
    required int? plannedPrice,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Item name cannot be empty.');
    if (quantity < 1 || quantity > 9999) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Use a quantity from 1 to 9,999.',
      );
    }
    if (plannedPrice != null) _checkedLineTotal(plannedPrice, quantity);

    return transaction(() async {
      final itemId = await into(items).insert(
        ItemsCompanion.insert(
          tripId: tripId,
          name: cleanName,
          categoryId: categoryId,
          quantity: Value(quantity),
          plannedPrice: Value(plannedPrice),
        ),
      );
      if (plannedPrice != null) {
        await _rememberPrice(
          name: cleanName,
          priceMinor: plannedPrice,
          categoryId: categoryId,
        );
      }
      return itemId;
    });
  }

  Future<void> updateItem({
    required int id,
    required String name,
    required int categoryId,
    required int quantity,
    required int? plannedPrice,
    required int? actualPrice,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Item name cannot be empty.');
    if (quantity < 1 || quantity > 9999) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Use a quantity from 1 to 9,999.',
      );
    }
    if (plannedPrice != null) _checkedLineTotal(plannedPrice, quantity);
    if (actualPrice != null) _checkedLineTotal(actualPrice, quantity);

    await transaction(() async {
      final existing = await (select(
        items,
      )..where((item) => item.id.equals(id))).getSingle();

      await (update(items)..where((item) => item.id.equals(id))).write(
        ItemsCompanion(
          name: Value(cleanName),
          categoryId: Value(categoryId),
          quantity: Value(quantity),
          plannedPrice: Value(plannedPrice),
          actualPrice: Value(actualPrice),
        ),
      );
      final confirmedPrice = actualPrice ?? plannedPrice;
      if (confirmedPrice != null) {
        await _rememberPrice(
          name: cleanName,
          priceMinor: confirmedPrice,
          categoryId: categoryId,
        );
      }

      // Editing quantity, category, or name without changing an already
      // recorded cart price must not inflate the price-history sample count.
      if (existing.inCart &&
          actualPrice != null &&
          existing.actualPrice != actualPrice) {
        await _recordPriceObservation(
          name: cleanName,
          priceMinor: actualPrice,
          categoryId: categoryId,
          tripId: existing.tripId,
        );
      }
    });
  }

  Future<void> updateItemQuantity(int itemId, int quantity) async {
    if (quantity < 1 || quantity > 9999) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Use a quantity from 1 to 9,999.',
      );
    }
    final item = await (select(
      items,
    )..where((row) => row.id.equals(itemId))).getSingle();
    if (item.inCart && item.actualPrice != null) {
      _checkedLineTotal(item.actualPrice!, quantity);
    }
    if (!item.inCart && item.plannedPrice != null) {
      _checkedLineTotal(item.plannedPrice!, quantity);
    }
    await (update(items)..where((row) => row.id.equals(itemId))).write(
      ItemsCompanion(quantity: Value(quantity)),
    );
  }

  Future<void> moveItemToCart(int itemId, int actualPriceMinor) async {
    if (actualPriceMinor < 0) {
      throw ArgumentError.value(actualPriceMinor, 'actualPriceMinor');
    }

    await transaction(() async {
      final item = await (select(
        items,
      )..where((row) => row.id.equals(itemId))).getSingle();
      _checkedLineTotal(actualPriceMinor, item.quantity);
      final shouldRecordObservation =
          !item.inCart || item.actualPrice != actualPriceMinor;

      await (update(items)..where((row) => row.id.equals(itemId))).write(
        ItemsCompanion(
          inCart: const Value(true),
          actualPrice: Value(actualPriceMinor),
        ),
      );
      await (update(trips)..where((trip) => trip.id.equals(item.tripId))).write(
        const TripsCompanion(status: Value('shopping')),
      );
      await _rememberPrice(
        name: item.name,
        priceMinor: actualPriceMinor,
        categoryId: item.categoryId,
      );
      if (shouldRecordObservation) {
        await _recordPriceObservation(
          name: item.name,
          priceMinor: actualPriceMinor,
          categoryId: item.categoryId,
          tripId: item.tripId,
        );
      }
    });
  }

  Future<void> deleteItem(int itemId) async {
    await (delete(items)..where((item) => item.id.equals(itemId))).go();
  }

  Future<int> addCategory({required String name, String icon = '🛍️'}) async {
    final cleanName = _validateCategoryName(name);
    await _ensureUniqueCategoryName(cleanName);
    final all = await select(categories).get();
    final nextOrder = all.isEmpty
        ? 0
        : all.map((row) => row.sortOrder).reduce((a, b) => a > b ? a : b) + 1;

    return into(categories).insert(
      CategoriesCompanion.insert(
        name: cleanName,
        icon: Value(icon),
        sortOrder: Value(nextOrder),
      ),
    );
  }

  Future<void> renameCategory(int categoryId, String name) async {
    final category = await (select(
      categories,
    )..where((row) => row.id.equals(categoryId))).getSingle();
    if (category.name == 'Others') {
      throw StateError(
        'The Others category is reserved for uncategorized items.',
      );
    }
    final cleanName = _validateCategoryName(name);
    await _ensureUniqueCategoryName(cleanName, excludingId: categoryId);
    await (update(categories)..where((row) => row.id.equals(categoryId))).write(
      CategoriesCompanion(name: Value(cleanName)),
    );
  }

  Future<void> deleteCategory(int categoryId) async {
    final category = await (select(
      categories,
    )..where((row) => row.id.equals(categoryId))).getSingle();
    if (category.name == 'Others') {
      throw StateError('The Others category cannot be deleted.');
    }
    final others = await (select(
      categories,
    )..where((row) => row.name.equals('Others'))).getSingle();

    await transaction(() async {
      await (update(items)..where((item) => item.categoryId.equals(categoryId)))
          .write(ItemsCompanion(categoryId: Value(others.id)));
      await (update(priceMemories)
            ..where((memory) => memory.categoryId.equals(categoryId)))
          .write(PriceMemoriesCompanion(categoryId: Value(others.id)));
      await (delete(
        categories,
      )..where((row) => row.id.equals(categoryId))).go();
    });
  }

  Future<void> reorderCategories(List<int> orderedIds) async {
    await transaction(() async {
      for (var index = 0; index < orderedIds.length; index++) {
        await (update(categories)
              ..where((category) => category.id.equals(orderedIds[index])))
            .write(CategoriesCompanion(sortOrder: Value(index)));
      }
    });
  }

  /// Deletes one finished trip and its items without touching other history.
  Future<void> deleteFinishedTrip(int tripId) async {
    await transaction(() async {
      final trip = await (select(
        trips,
      )..where((row) => row.id.equals(tripId))).getSingleOrNull();
      if (trip == null) return;
      if (trip.status != 'finished') {
        throw StateError('Only finished trips can be deleted from History.');
      }
      await (delete(items)..where((row) => row.tripId.equals(tripId))).go();
      await (delete(trips)..where((row) => row.id.equals(tripId))).go();
    });
  }

  Future<void> finishTrip(int tripId) async {
    await transaction(() => _finishTripInTransaction(tripId));
  }

  /// Builds a portable archive from one consistent finished-trip snapshot.
  Future<TripArchive> exportFinishedTrip(
    int tripId, {
    required String currencySymbol,
  }) async {
    return transaction(() async {
      final trip = await (select(
        trips,
      )..where((row) => row.id.equals(tripId))).getSingleOrNull();
      if (trip == null) throw StateError('This trip no longer exists.');
      if (trip.status != 'finished') {
        throw StateError('Only finished trips can be exported.');
      }

      final tripItems =
          await (select(items)
                ..where((row) => row.tripId.equals(tripId))
                ..orderBy([
                  (row) => OrderingTerm.asc(row.createdAt),
                  (row) => OrderingTerm.asc(row.id),
                ]))
              .get();
      final allCategories = await select(categories).get();
      final categoriesById = {
        for (final category in allCategories) category.id: category,
      };
      final usedCategoryIds = tripItems.map((item) => item.categoryId).toSet();
      final usedCategories = <Category>[];
      for (final categoryId in usedCategoryIds) {
        final category = categoriesById[categoryId];
        if (category == null) {
          throw StateError('An item in this trip has a missing category.');
        }
        usedCategories.add(category);
      }
      usedCategories.sort((a, b) {
        final order = a.sortOrder.compareTo(b.sortOrder);
        return order != 0 ? order : a.id.compareTo(b.id);
      });
      final categoriesByIdInArchive = {
        for (final category in usedCategories) category.id: category,
      };

      final archive = TripArchive(
        tripName: trip.name,
        budgetMinor: trip.budget,
        createdAt: trip.createdAt,
        finishedAt: trip.finishedAt ?? trip.createdAt,
        currencySymbol: currencySymbol,
        exportedAt: DateTime.now(),
        categories: usedCategories
            .map(
              (category) => TripArchiveCategory(
                name: category.name,
                icon: category.icon,
                sortOrder: category.sortOrder,
                isDefault: category.isDefault,
              ),
            )
            .toList(growable: false),
        items: tripItems
            .map((item) {
              final category = categoriesByIdInArchive[item.categoryId]!;
              return TripArchiveItem(
                name: item.name,
                categoryName: category.name,
                quantity: item.quantity,
                plannedPriceMinor: item.plannedPrice,
                actualPriceMinor: item.actualPrice,
                inCart: item.inCart,
                createdAt: item.createdAt,
              );
            })
            .toList(growable: false),
      );

      // Validate legacy rows before producing a portable file. Export must not
      // create an archive that the importer would later reject.
      return TripArchive.decode(archive.encode());
    });
  }

  /// Checks whether History already contains an exact content match for an
  /// archive. This is a warning-only check: callers can still let the user
  /// import another copy when two genuinely separate trips happen to match.
  Future<bool> hasMatchingFinishedTrip(TripArchive archive) async {
    final candidates =
        await (select(trips)..where(
              (trip) =>
                  trip.status.equals('finished') &
                  trip.name.equals(archive.tripName) &
                  trip.budget.equals(archive.budgetMinor),
            ))
            .get();
    if (candidates.isEmpty) return false;

    final allCategories = await select(categories).get();
    final categoryNameById = {
      for (final category in allCategories)
        category.id: category.name.trim().toLowerCase(),
    };

    for (final candidate in candidates) {
      final candidateFinishedAt = candidate.finishedAt;
      if (!candidate.createdAt.isAtSameMomentAs(archive.createdAt) ||
          candidateFinishedAt == null ||
          !candidateFinishedAt.isAtSameMomentAs(archive.finishedAt)) {
        continue;
      }

      final existingItems =
          await (select(items)
                ..where((item) => item.tripId.equals(candidate.id))
                ..orderBy([
                  (item) => OrderingTerm.asc(item.createdAt),
                  (item) => OrderingTerm.asc(item.id),
                ]))
              .get();
      if (existingItems.length != archive.items.length) continue;

      var matches = true;
      for (var index = 0; index < existingItems.length; index++) {
        final existing = existingItems[index];
        final archived = archive.items[index];
        final categoryName = categoryNameById[existing.categoryId];
        if (categoryName == null ||
            existing.name != archived.name ||
            categoryName != archived.categoryName.trim().toLowerCase() ||
            existing.quantity != archived.quantity ||
            existing.plannedPrice != archived.plannedPriceMinor ||
            existing.actualPrice != archived.actualPriceMinor ||
            existing.inCart != archived.inCart ||
            !existing.createdAt.isAtSameMomentAs(archived.createdAt)) {
          matches = false;
          break;
        }
      }
      if (matches) return true;
    }
    return false;
  }

  /// Imports an archive as a new finished history entry.
  /// Existing trips are never replaced and starter items are never seeded.
  Future<int> importFinishedTrip(TripArchive archive) async {
    // Treat database imports as an untrusted boundary even when callers do
    // not originate from the file-picker UI.
    final validatedArchive = TripArchive.decode(archive.encode());
    final summary = calculateTripSummary(
      validatedArchive.items.map(
        (item) => TripSummaryLine(
          quantity: item.quantity,
          inCart: item.inCart,
          actualPriceMinor: item.actualPriceMinor,
        ),
      ),
    );

    return transaction(() async {
      final existingCategories = await select(categories).get();
      final categoryIdsByName = <String, int>{
        for (final category in existingCategories)
          category.name.trim().toLowerCase(): category.id,
      };
      var nextSortOrder = existingCategories.isEmpty
          ? 0
          : existingCategories
                    .map((category) => category.sortOrder)
                    .reduce((a, b) => a > b ? a : b) +
                1;

      final orderedArchiveCategories = [...validatedArchive.categories]
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      for (final archiveCategory in orderedArchiveCategories) {
        final key = archiveCategory.name.trim().toLowerCase();
        if (categoryIdsByName.containsKey(key)) continue;
        final categoryId = await into(categories).insert(
          CategoriesCompanion.insert(
            name: archiveCategory.name,
            icon: Value(archiveCategory.icon),
            sortOrder: Value(nextSortOrder++),
            isDefault: Value(archiveCategory.isDefault),
          ),
        );
        categoryIdsByName[key] = categoryId;
      }

      final importedTripId = await into(trips).insert(
        TripsCompanion.insert(
          name: validatedArchive.tripName,
          budget: Value(validatedArchive.budgetMinor),
          status: const Value('finished'),
          createdAt: Value(validatedArchive.createdAt),
          finishedAt: Value(validatedArchive.finishedAt),
          finishedSpent: Value(summary.spentMinor),
          finishedItemCount: Value(summary.totalQuantity),
          finishedCartItemCount: Value(summary.cartQuantity),
          starterListPrepared: const Value(true),
        ),
      );

      for (final archiveItem in validatedArchive.items) {
        final categoryId =
            categoryIdsByName[archiveItem.categoryName.trim().toLowerCase()];
        if (categoryId == null) {
          throw StateError(
            'Missing imported category "${archiveItem.categoryName}".',
          );
        }
        await into(items).insert(
          ItemsCompanion.insert(
            tripId: importedTripId,
            name: archiveItem.name,
            categoryId: categoryId,
            quantity: Value(archiveItem.quantity),
            plannedPrice: Value(archiveItem.plannedPriceMinor),
            actualPrice: Value(archiveItem.actualPriceMinor),
            inCart: Value(archiveItem.inCart),
            createdAt: Value(archiveItem.createdAt),
          ),
        );
      }

      return importedTripId;
    });
  }

  Future<int> startNewTrip({
    required String name,
    required int budgetMinor,
    int? discardActiveTripId,
  }) async {
    final cleanName = _validateTripName(name);
    if (budgetMinor < 0) throw ArgumentError.value(budgetMinor, 'budgetMinor');
    return transaction(() async {
      if (discardActiveTripId != null) {
        await _discardActiveTripInTransaction(discardActiveTripId);
      }
      final newTripId = await into(trips).insert(
        TripsCompanion.insert(
          name: cleanName,
          budget: Value(budgetMinor),
          starterListPrepared: const Value(true),
        ),
      );
      await _insertHouseholdStarterItems(newTripId);
      return newTripId;
    });
  }

  Future<void> _discardActiveTripInTransaction(int tripId) async {
    final trip = await (select(
      trips,
    )..where((row) => row.id.equals(tripId))).getSingleOrNull();
    if (trip == null) return;
    if (trip.status == 'finished') {
      throw StateError('A finished trip cannot be discarded.');
    }

    // Remove child rows explicitly before deleting the unfinished trip.
    // This also ensures an abandoned empty starter trip never appears in History.
    await (delete(items)..where((row) => row.tripId.equals(tripId))).go();
    await (delete(trips)..where((row) => row.id.equals(tripId))).go();
  }

  Future<void> _finishTripInTransaction(int tripId) async {
    final trip = await (select(
      trips,
    )..where((row) => row.id.equals(tripId))).getSingleOrNull();
    if (trip == null || trip.status == 'finished') return;

    final tripItems = await (select(
      items,
    )..where((row) => row.tripId.equals(tripId))).get();
    final summary = calculateTripSummary(
      tripItems.map(
        (item) => TripSummaryLine(
          quantity: item.quantity,
          inCart: item.inCart,
          actualPriceMinor: item.actualPrice,
        ),
      ),
    );

    await (update(trips)..where((row) => row.id.equals(tripId))).write(
      TripsCompanion(
        status: const Value('finished'),
        finishedAt: Value(DateTime.now()),
        finishedSpent: Value(summary.spentMinor),
        finishedItemCount: Value(summary.totalQuantity),
        finishedCartItemCount: Value(summary.cartQuantity),
      ),
    );
  }

  Future<int> reuseTripList({
    required int sourceTripId,
    required String name,
    required int budgetMinor,
    int? discardActiveTripId,
  }) async {
    final cleanName = _validateTripName(name);
    if (budgetMinor < 0) throw ArgumentError.value(budgetMinor, 'budgetMinor');

    return transaction(() async {
      final sourceTrip = await (select(
        trips,
      )..where((row) => row.id.equals(sourceTripId))).getSingle();
      if (sourceTrip.status != 'finished') {
        throw StateError('Only finished trips can be reused.');
      }
      final sourceItems = await (select(
        items,
      )..where((row) => row.tripId.equals(sourceTripId))).get();
      if (discardActiveTripId != null) {
        await _discardActiveTripInTransaction(discardActiveTripId);
      }

      final newTripId = await into(trips).insert(
        TripsCompanion.insert(
          name: cleanName,
          budget: Value(budgetMinor),
          starterListPrepared: const Value(true),
        ),
      );

      for (final item in sourceItems) {
        final estimate = item.inCart
            ? (item.actualPrice ?? item.plannedPrice)
            : item.plannedPrice;
        if (estimate != null) _checkedLineTotal(estimate, item.quantity);
        await into(items).insert(
          ItemsCompanion.insert(
            tripId: newTripId,
            name: item.name,
            categoryId: item.categoryId,
            quantity: Value(item.quantity),
            plannedPrice: Value(estimate),
            actualPrice: const Value(null),
            inCart: const Value(false),
          ),
        );
      }
      return newTripId;
    });
  }

  Future<void> clearAllTripData() async {
    await transaction(() async {
      await delete(items).go();
      await delete(priceHistories).go();
      await delete(trips).go();
      await delete(priceMemories).go();
      final newTripId = await into(trips).insert(
        TripsCompanion.insert(
          name: 'My grocery trip',
          starterListPrepared: const Value(true),
        ),
      );
      await _insertHouseholdStarterItems(newTripId);
    });
  }

  Future<void> _insertHouseholdStarterItems(int tripId) async {
    final availableCategories = await select(categories).get();
    if (availableCategories.isEmpty) {
      throw StateError(
        'Cart Buddy needs at least one category before loading the starter list.',
      );
    }

    final categoryIds = <String, int>{
      for (final category in availableCategories)
        category.name.trim().toLowerCase(): category.id,
    };
    final fallbackCategoryId =
        categoryIds['others'] ?? availableCategories.first.id;

    for (final starter in _householdStarterItems) {
      final categoryId =
          categoryIds[starter.categoryName.toLowerCase()] ?? fallbackCategoryId;
      await into(items).insert(
        ItemsCompanion.insert(
          tripId: tripId,
          name: starter.name,
          categoryId: categoryId,
          quantity: Value(starter.quantity),
        ),
      );
    }
  }

  int _checkedLineTotal(int unitPrice, int quantity) {
    if (unitPrice < 0) throw ArgumentError.value(unitPrice, 'unitPrice');
    if (quantity < 1 || quantity > 9999)
      throw ArgumentError.value(quantity, 'quantity');
    if (unitPrice != 0 && unitPrice > 9223372036854775807 ~/ quantity) {
      throw RangeError('The line total is too large to store.');
    }
    return unitPrice * quantity;
  }

  String _validateTripName(String name) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Trip name cannot be empty.');
    if (cleanName.length > 80)
      throw ArgumentError('Trip name must be 80 characters or fewer.');
    return cleanName;
  }

  String _validateCategoryName(String name) {
    final cleanName = name.trim();
    if (cleanName.isEmpty)
      throw ArgumentError('Category name cannot be empty.');
    if (cleanName.length > 40)
      throw ArgumentError('Category name must be 40 characters or fewer.');
    return cleanName;
  }

  Future<void> _ensureUniqueCategoryName(
    String name, {
    int? excludingId,
  }) async {
    final all = await select(categories).get();
    final duplicate = all.any(
      (category) =>
          category.id != excludingId &&
          category.name.toLowerCase() == name.toLowerCase(),
    );
    if (duplicate)
      throw StateError('A category with that name already exists.');
  }
}
