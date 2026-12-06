import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/database.dart';

void main() {
  late AppDatabase database;
  late int tripId;
  late int foodsId;
  late int snacksId;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    tripId = await database.startNewTrip(
      name: 'Price memory test',
      budgetMinor: 0,
    );
    final categories = await database.watchCategories().first;
    foodsId = categories.singleWhere((category) => category.name == 'Foods').id;
    snacksId = categories
        .singleWhere((category) => category.name == 'Snacks')
        .id;
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'a confirmed estimated price is remembered with normalized name and category',
    () async {
      await database.addItem(
        tripId: tripId,
        name: '  Whole-Milk  ',
        categoryId: foodsId,
        quantity: 2,
        plannedPrice: 8750,
      );

      final memories = await database.select(database.priceMemories).get();
      expect(memories, hasLength(1));
      expect(memories.single.normalizedName, 'whole milk');
      expect(memories.single.lastPrice, 8750);
      expect(memories.single.categoryId, foodsId);
    },
  );

  test(
    'the most recently confirmed price and category replace the old memory',
    () async {
      final firstItemId = await database.addItem(
        tripId: tripId,
        name: 'Fresh Milk',
        categoryId: foodsId,
        quantity: 1,
        plannedPrice: 9000,
      );
      await database.updateItem(
        id: firstItemId,
        name: 'fresh-milk',
        categoryId: snacksId,
        quantity: 1,
        plannedPrice: 9250,
        actualPrice: null,
      );

      final memories = await database.select(database.priceMemories).get();
      expect(memories, hasLength(1));
      expect(memories.single.normalizedName, 'fresh milk');
      expect(memories.single.lastPrice, 9250);
      expect(memories.single.categoryId, snacksId);
    },
  );

  test('actual cart price replaces the remembered estimate', () async {
    final itemId = await database.addItem(
      tripId: tripId,
      name: 'Rice',
      categoryId: foodsId,
      quantity: 2,
      plannedPrice: 6500,
    );

    await database.moveItemToCart(itemId, 6995);

    final memory = await (database.select(
      database.priceMemories,
    )..where((row) => row.normalizedName.equals('rice'))).getSingle();
    expect(memory.lastPrice, 6995);
    expect(memory.categoryId, foodsId);
  });

  test('scanned item saves the confirmed actual unit price', () async {
    await database.addScannedItemToCart(
      tripId: tripId,
      name: 'Canned Tuna',
      categoryId: snacksId,
      quantity: 3,
      actualPriceMinor: 4599,
    );

    final memory = await (database.select(
      database.priceMemories,
    )..where((row) => row.normalizedName.equals('canned tuna'))).getSingle();
    expect(memory.lastPrice, 4599);
    expect(memory.categoryId, snacksId);
  });

  test(
    'autocomplete finds partial product names and ignores short queries',
    () async {
      await database.addItem(
        tripId: tripId,
        name: 'Ariel Powder',
        categoryId: foodsId,
        quantity: 1,
        plannedPrice: 12500,
      );

      expect(await database.searchPriceMemories(''), isEmpty);
      expect(await database.searchPriceMemories('a'), isEmpty);
      final matches = await database.searchPriceMemories('pow');
      expect(matches, hasLength(1));
      expect(matches.single.normalizedName, 'ariel powder');
    },
  );

  test(
    'the first app launch learns memories from existing saved items',
    () async {
      await database.addItem(
        tripId: tripId,
        name: 'Old Rice',
        categoryId: foodsId,
        quantity: 1,
        plannedPrice: 5200,
      );
      await database.addScannedItemToCart(
        tripId: tripId,
        name: 'Old Rice',
        categoryId: snacksId,
        quantity: 1,
        actualPriceMinor: 5995,
      );

      await database.delete(database.priceMemories).go();
      await database.ensureActiveTrip();

      final memory = await (database.select(
        database.priceMemories,
      )..where((row) => row.normalizedName.equals('old rice'))).getSingle();
      expect(memory.lastPrice, 5995);
      expect(memory.categoryId, snacksId);
    },
  );

  test(
    'items without a confirmed price do not create a zero-price memory',
    () async {
      await database.addItem(
        tripId: tripId,
        name: 'No price yet',
        categoryId: foodsId,
        quantity: 1,
        plannedPrice: null,
      );

      expect(await database.select(database.priceMemories).get(), isEmpty);
    },
  );
}
