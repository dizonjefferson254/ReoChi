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
    'starting a new trip discards an untouched starter trip without archiving it',
    () async {
      final starterTripId = await database.ensureActiveTrip();

      final newTripId = await database.startNewTrip(
        name: 'Saturday groceries',
        budgetMinor: 50000,
        discardActiveTripId: starterTripId,
      );

      final starterTrip = await (database.select(
        database.trips,
      )..where((trip) => trip.id.equals(starterTripId))).getSingleOrNull();
      final finishedTrips = await (database.select(
        database.trips,
      )..where((trip) => trip.status.equals('finished'))).get();
      final activeTrip = await (database.select(
        database.trips,
      )..where((trip) => trip.id.equals(newTripId))).getSingle();

      expect(starterTrip, isNull);
      expect(finishedTrips, isEmpty);
      expect(activeTrip.name, 'Saturday groceries');
      expect(activeTrip.status, 'planning');
    },
  );

  test(
    'reusing a finished list discards an unfinished active trip but preserves source history',
    () async {
      final categories = await database.watchCategories().first;
      final sourceTripId = await database.createTrip(
        name: 'Weekly essentials',
        budgetMinor: 100000,
      );
      await database.addItem(
        tripId: sourceTripId,
        name: 'Milk',
        categoryId: categories.first.id,
        quantity: 2,
        plannedPrice: 8500,
      );
      await database.finishTrip(sourceTripId);

      final abandonedTripId = await database.ensureActiveTrip();
      await database.addItem(
        tripId: abandonedTripId,
        name: 'Temporary item',
        categoryId: categories.first.id,
        quantity: 1,
        plannedPrice: null,
      );

      final reusedTripId = await database.reuseTripList(
        sourceTripId: sourceTripId,
        name: 'Weekly essentials copy',
        budgetMinor: 100000,
        discardActiveTripId: abandonedTripId,
      );

      final abandonedTrip = await (database.select(
        database.trips,
      )..where((trip) => trip.id.equals(abandonedTripId))).getSingleOrNull();
      final finishedTrips = await (database.select(
        database.trips,
      )..where((trip) => trip.status.equals('finished'))).get();
      final copiedItems = await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(reusedTripId))).get();

      expect(abandonedTrip, isNull);
      expect(finishedTrips.map((trip) => trip.id).toList(), [sourceTripId]);
      expect(copiedItems, hasLength(1));
      expect(copiedItems.single.name, 'Milk');
      expect(copiedItems.single.quantity, 2);
      expect(copiedItems.single.plannedPrice, 8500);
      expect(copiedItems.single.actualPrice, isNull);
      expect(copiedItems.single.inCart, isFalse);
    },
  );

  test('a finished trip cannot be discarded by the replacement flow', () async {
    final finishedTripId = await database.createTrip(name: 'Saved history');
    await database.finishTrip(finishedTripId);

    await expectLater(
      database.startNewTrip(
        name: 'New trip',
        budgetMinor: 0,
        discardActiveTripId: finishedTripId,
      ),
      throwsA(isA<StateError>()),
    );

    final savedTrip = await (database.select(
      database.trips,
    )..where((trip) => trip.id.equals(finishedTripId))).getSingleOrNull();
    expect(savedTrip, isNotNull);
    expect(savedTrip!.status, 'finished');
  });
}
