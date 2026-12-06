import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/database.dart';

void main() {
  late AppDatabase database;
  late int tripId;
  late int foodsId;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    tripId = await database.startNewTrip(
      name: 'Price history test',
      budgetMinor: 0,
    );
    final categories = await database.watchCategories().first;
    foodsId = categories.singleWhere((row) => row.name == 'Foods').id;
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'planned list estimates do not become actual price observations',
    () async {
      final itemId = await database.addItem(
        tripId: tripId,
        name: '  Whole-Milk  ',
        categoryId: foodsId,
        quantity: 2,
        plannedPrice: 8750,
      );

      await database.updateItem(
        id: itemId,
        name: 'Whole Milk',
        categoryId: foodsId,
        quantity: 3,
        plannedPrice: 9000,
        actualPrice: null,
      );

      expect(await database.select(database.priceHistories).get(), isEmpty);
      // Existing autocomplete memory behavior remains unchanged.
      final memory = await (database.select(
        database.priceMemories,
      )..where((row) => row.normalizedName.equals('whole milk'))).getSingle();
      expect(memory.lastPrice, 9000);
    },
  );

  test('moving a planned item to cart records its actual unit price', () async {
    final itemId = await database.addItem(
      tripId: tripId,
      name: 'Rice',
      categoryId: foodsId,
      quantity: 2,
      plannedPrice: 6500,
    );

    await database.moveItemToCart(itemId, 6995);
    // Repeating the same confirmation does not add a duplicate observation.
    await database.moveItemToCart(itemId, 6995);

    final history = await database.getPriceHistory('RICE');
    expect(history, hasLength(1));
    expect(history.single.normalizedName, 'rice');
    expect(history.single.priceMinor, 6995);
    expect(history.single.categoryId, foodsId);
    expect(history.single.tripId, tripId);
  });

  test(
    'scanned actual prices and changed cart prices are recorded once each',
    () async {
      final itemId = await database.addScannedItemToCart(
        tripId: tripId,
        name: 'Fresh Milk',
        categoryId: foodsId,
        quantity: 1,
        actualPriceMinor: 10000,
      );

      await database.updateItem(
        id: itemId,
        name: 'Fresh Milk',
        categoryId: foodsId,
        quantity: 2,
        plannedPrice: null,
        actualPrice: 10000,
      );
      expect(await database.getPriceHistory('fresh milk'), hasLength(1));

      await database.updateItem(
        id: itemId,
        name: 'Fresh Milk',
        categoryId: foodsId,
        quantity: 2,
        plannedPrice: null,
        actualPrice: 12000,
      );

      final history = await database.getPriceHistory('fresh milk');
      expect(history, hasLength(2));
      expect(history.first.priceMinor, 12000);
      expect(history.last.priceMinor, 10000);

      final insight = (await database.watchPriceInsights().first).single;
      expect(insight.normalizedName, 'fresh milk');
      expect(insight.latestPriceMinor, 12000);
      expect(insight.previousPriceMinor, 10000);
      expect(insight.averagePriceMinor, 11000);
      expect(insight.lowestPriceMinor, 10000);
      expect(insight.highestPriceMinor, 12000);
      expect(insight.observationCount, 2);
      expect(insight.changeSincePreviousMinor, 2000);
    },
  );

  test('deleting a finished trip preserves its price observations', () async {
    await database.addScannedItemToCart(
      tripId: tripId,
      name: 'Canned Tuna',
      categoryId: foodsId,
      quantity: 1,
      actualPriceMinor: 4599,
    );
    await database.finishTrip(tripId);
    await database.deleteFinishedTrip(tripId);

    final history = await database.getPriceHistory('canned tuna');
    expect(history, hasLength(1));
    expect(history.single.priceMinor, 4599);
    expect(history.single.tripId, isNull);
  });

  test('clear all trip data also clears price history', () async {
    await database.addScannedItemToCart(
      tripId: tripId,
      name: 'Dog Food',
      categoryId: foodsId,
      quantity: 1,
      actualPriceMinor: 12000,
    );

    await database.clearAllTripData();

    expect(await database.select(database.priceHistories).get(), isEmpty);
  });
}
