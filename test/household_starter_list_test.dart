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

  test('fresh active trip is empty and default categories remain', () async {
    final tripId = await database.ensureActiveTrip();

    expect(await database.watchItems(tripId).first, isEmpty);

    final names = (await database.watchCategories().first)
        .map((category) => category.name)
        .toSet();

    expect(
      names,
      containsAll([
        'Foods',
        'Snacks',
        'Drinks',
        'Household',
        'Personal Care',
        'Others',
      ]),
    );

    final trip = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(tripId))).getSingle();

    expect(trip.starterListPrepared, isTrue);
  });

  test('new trip starts empty', () async {
    final tripId = await database.startNewTrip(
      name: 'My own shopping list',
      budgetMinor: 250000,
    );

    expect(await database.watchItems(tripId).first, isEmpty);

    final trip = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(tripId))).getSingle();

    expect(trip.name, 'My own shopping list');
    expect(trip.budget, 250000);
    expect(trip.starterListPrepared, isTrue);
  });

  test('legacy empty active trip is never populated again', () async {
    final tripId = await database.createTrip(name: 'Legacy empty trip');

    await (database.update(database.trips)
          ..where((row) => row.id.equals(tripId)))
        .write(const TripsCompanion(starterListPrepared: Value(false)));

    expect(await database.ensureActiveTrip(), tripId);
    expect(await database.watchItems(tripId).first, isEmpty);

    final trip = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(tripId))).getSingle();

    expect(trip.starterListPrepared, isTrue);
  });

  test('legacy user items are preserved', () async {
    final tripId = await database.createTrip(name: 'Legacy custom trip');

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

    await (database.update(database.trips)
          ..where((row) => row.id.equals(tripId)))
        .write(const TripsCompanion(starterListPrepared: Value(false)));

    expect(await database.ensureActiveTrip(), tripId);

    final rows = await database.watchItems(tripId).first;
    expect(rows, hasLength(1));
    expect(rows.single.name, 'Existing rice');
    expect(rows.single.quantity, 2);
  });

  test(
    'concurrent legacy initialization never inserts starter items',
    () async {
      final tripId = await database.createTrip(name: 'Concurrent legacy trip');

      await (database.update(database.trips)
            ..where((row) => row.id.equals(tripId)))
          .write(const TripsCompanion(starterListPrepared: Value(false)));

      final ids = await Future.wait([
        database.ensureActiveTrip(),
        database.ensureActiveTrip(),
        database.ensureActiveTrip(),
      ]);

      expect(ids, everyElement(tripId));
      expect(await database.watchItems(tripId).first, isEmpty);
    },
  );

  test('reused history list contains only copied user items', () async {
    final categories = await database.watchCategories().first;
    final foodsId = categories
        .singleWhere((category) => category.name == 'Foods')
        .id;

    final source = await database.createTrip(name: 'Saved custom list');

    await database.addItem(
      tripId: source,
      name: 'Rice',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: 85000,
    );

    await database.finishTrip(source);

    final reused = await database.reuseTripList(
      sourceTripId: source,
      name: 'Reused custom list',
      budgetMinor: 300000,
    );

    final rows = await database.watchItems(reused).first;
    expect(rows, hasLength(1));
    expect(rows.single.name, 'Rice');
  });

  test('clearing trip data creates an empty active trip', () async {
    final tripId = await database.ensureActiveTrip();
    final foodsId = (await database.watchCategories().first)
        .singleWhere((category) => category.name == 'Foods')
        .id;

    await database.addItem(
      tripId: tripId,
      name: 'My saved rice',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: 50000,
    );

    await database.clearAllTripData();

    final active = await database.watchActiveTrip().first;
    expect(active != null, true);
    expect(await database.watchItems(active!.id).first, isEmpty);
  });
}
