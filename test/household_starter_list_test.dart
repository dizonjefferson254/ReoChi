import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'a fresh active trip receives the editable household starter list',
    () async {
      final tripId = await database.ensureActiveTrip();
      final rows = await database.watchItems(tripId).first;

      expect(rows, hasLength(41));
      final byName = {for (final item in rows) item.name: item};
      expect(
        byName.keys,
        containsAll([
          'Canton',
          'Suka',
          'Toyo',
          'Evap',
          'Condensed',
          'Zonrox small',
          'Napkin (triple pack, pink)',
          'Napkin (ultra thin)',
          'Dog Food',
        ]),
      );
      expect(byName['Suka']!.quantity, 2);
      expect(byName['Toyo']!.quantity, 2);
      expect(byName['Evap']!.quantity, 2);
      expect(byName['Condensed']!.quantity, 2);
      expect(byName['Zonrox small']!.quantity, 2);
      expect(byName['Napkin (triple pack, pink)']!.quantity, 2);
      expect(byName['Napkin (ultra thin)']!.quantity, 2);

      final categoryById = {
        for (final category in await database.watchCategories().first)
          category.id: category.name,
      };
      expect(categoryById[byName['Zesto']!.categoryId], 'Drinks');
      expect(categoryById[byName['Candy']!.categoryId], 'Snacks');
      expect(categoryById[byName['Ariel Powder']!.categoryId], 'Household');
      expect(categoryById[byName['Alcohol']!.categoryId], 'Personal Care');
      expect(categoryById[byName['Dog Food']!.categoryId], 'Others');
      expect(
        categoryById.values,
        containsAll([
          'Foods',
          'Snacks',
          'Drinks',
          'Household',
          'Personal Care',
          'Others',
        ]),
      );
    },
  );

  test(
    'starter entries are ordinary items that can be edited and removed',
    () async {
      final tripId = await database.startNewTrip(
        name: 'Weekly groceries',
        budgetMinor: 250000,
      );
      final rows = await database.watchItems(tripId).first;
      final candy = rows.singleWhere((item) => item.name == 'Candy');
      final categories = await database.watchCategories().first;
      final foodsId = categories
          .singleWhere((category) => category.name == 'Foods')
          .id;

      await database.updateItem(
        id: candy.id,
        name: 'Family-size candy',
        categoryId: foodsId,
        quantity: 3,
        plannedPrice: 12500,
        actualPrice: null,
      );
      final chichirya = rows.singleWhere((item) => item.name == 'Chichirya');
      await database.deleteItem(chichirya.id);

      final remaining = await database.watchItems(tripId).first;
      expect(remaining, hasLength(40));
      final editedCandy = remaining.singleWhere(
        (item) => item.name == 'Family-size candy',
      );
      expect(editedCandy.quantity, 3);
      expect(editedCandy.plannedPrice, 12500);
      expect(remaining.any((item) => item.name == 'Candy'), isFalse);
      expect(remaining.any((item) => item.name == 'Chichirya'), isFalse);
    },
  );

  test(
    'a reused history list contains only its copied items, not the starter list',
    () async {
      final categories = await database.watchCategories().first;
      final foodsId = categories
          .singleWhere((category) => category.name == 'Foods')
          .id;
      final sourceTripId = await database.createTrip(name: 'Saved custom list');
      await database.addItem(
        tripId: sourceTripId,
        name: 'Rice',
        categoryId: foodsId,
        quantity: 1,
        plannedPrice: 85000,
      );
      await database.finishTrip(sourceTripId);

      final reusedTripId = await database.reuseTripList(
        sourceTripId: sourceTripId,
        name: 'Reused custom list',
        budgetMinor: 300000,
      );
      final reusedItems = await database.watchItems(reusedTripId).first;

      expect(reusedItems, hasLength(1));
      expect(reusedItems.single.name, 'Rice');
    },
  );

  test('a legacy empty active trip is seeded only once', () async {
    final tripId = await database.createTrip(name: 'Legacy empty trip');
    await (database.update(database.trips)
          ..where((trip) => trip.id.equals(tripId)))
        .write(const TripsCompanion(starterListPrepared: Value(false)));

    expect(await database.ensureActiveTrip(), tripId);
    expect(await database.watchItems(tripId).first, hasLength(41));

    // Verify the one-time marker was persisted, not merely set on a local row.
    final preparedTrip = await (database.select(
      database.trips,
    )..where((trip) => trip.id.equals(tripId))).getSingle();
    expect(preparedTrip.starterListPrepared, isTrue);

    // Delete through Drift, as the app does. Raw SQL bypasses Drift's table
    // update notifications and is not representative of normal item deletion.
    final seededItems = await (database.select(
      database.items,
    )..where((item) => item.tripId.equals(tripId))).get();
    for (final item in seededItems) {
      await database.deleteItem(item.id);
    }
    expect(
      await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(tripId))).get(),
      isEmpty,
    );

    expect(await database.ensureActiveTrip(), tripId);
    expect(
      await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(tripId))).get(),
      isEmpty,
    );
    expect(await database.watchItems(tripId).first, isEmpty);

    final reloadedTrip = await (database.select(
      database.trips,
    )..where((trip) => trip.id.equals(tripId))).getSingle();
    expect(reloadedTrip.starterListPrepared, isTrue);
  });

  test('legacy active trips with existing items are preserved', () async {
    final tripId = await database.createTrip(name: 'Legacy custom trip');
    await (database.update(database.trips)
          ..where((trip) => trip.id.equals(tripId)))
        .write(const TripsCompanion(starterListPrepared: Value(false)));
    final foodsId = (await database.watchCategories().first)
        .singleWhere((category) => category.name == 'Foods')
        .id;
    await database.addItem(
      tripId: tripId,
      name: 'Existing rice',
      categoryId: foodsId,
      quantity: 2,
      plannedPrice: 85000,
    );

    expect(await database.ensureActiveTrip(), tripId);
    final rows = await (database.select(
      database.items,
    )..where((item) => item.tripId.equals(tripId))).get();
    expect(rows, hasLength(1));
    expect(rows.single.name, 'Existing rice');
    expect(rows.single.quantity, 2);

    final trip = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(tripId))).getSingle();
    expect(trip.starterListPrepared, isTrue);
  });

  test(
    'concurrent legacy initialization seeds the active trip only once',
    () async {
      final tripId = await database.createTrip(name: 'Concurrent legacy trip');
      await (database.update(database.trips)
            ..where((trip) => trip.id.equals(tripId)))
          .write(const TripsCompanion(starterListPrepared: Value(false)));

      final initializedIds = await Future.wait([
        database.ensureActiveTrip(),
        database.ensureActiveTrip(),
        database.ensureActiveTrip(),
      ]);

      expect(initializedIds, everyElement(tripId));
      expect(
        await (database.select(
          database.items,
        )..where((item) => item.tripId.equals(tripId))).get(),
        hasLength(41),
      );
      final trip = await (database.select(
        database.trips,
      )..where((row) => row.id.equals(tripId))).getSingle();
      expect(trip.starterListPrepared, isTrue);
    },
  );
}
