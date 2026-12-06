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

  test('bulk deletion removes only selected items', () async {
    final tripId = await database.createTrip(name: 'Bulk delete test');
    final categories = await database.watchCategories().first;
    final foodsId = categories
        .singleWhere((category) => category.name == 'Foods')
        .id;

    final riceId = await database.addItem(
      tripId: tripId,
      name: 'Rice',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: 50000,
    );

    final milkId = await database.addItem(
      tripId: tripId,
      name: 'Milk',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: 8500,
    );

    await database.addItem(
      tripId: tripId,
      name: 'Bread',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: 6500,
    );

    await database.deleteItems([riceId, milkId, riceId]);

    final remaining = await database.watchItems(tripId).first;

    expect(remaining, hasLength(1));
    expect(remaining.single.name, 'Bread');
  });

  test('empty selection is a safe no-op', () async {
    final tripId = await database.createTrip(name: 'Empty selection test');
    final categories = await database.watchCategories().first;
    final foodsId = categories
        .singleWhere((category) => category.name == 'Foods')
        .id;

    await database.addItem(
      tripId: tripId,
      name: 'Keep me',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: null,
    );

    await database.deleteItems([]);

    final remaining = await database.watchItems(tripId).first;

    expect(remaining, hasLength(1));
    expect(remaining.single.name, 'Keep me');
  });
}
