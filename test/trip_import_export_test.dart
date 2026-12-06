import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/domain/trip_archive.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('exports and imports a finished trip without losing centavos', () async {
    final tripId = await database.createTrip(
      name: 'Weekly groceries',
      budgetMinor: 300000,
    );
    final foods = await (database.select(
      database.categories,
    )..where((category) => category.name.equals('Foods'))).getSingle();
    final itemId = await database.addItem(
      tripId: tripId,
      name: 'Milk',
      categoryId: foods.id,
      quantity: 2,
      plannedPrice: 8950,
    );
    await database.moveItemToCart(itemId, 9245);
    await database.finishTrip(tripId);

    final archive = await database.exportFinishedTrip(
      tripId,
      currencySymbol: '₱',
    );
    final restoredArchive = TripArchive.decode(archive.encode());
    final importedId = await database.importFinishedTrip(restoredArchive);

    final importedTrip = await (database.select(
      database.trips,
    )..where((trip) => trip.id.equals(importedId))).getSingle();
    final importedItems = await (database.select(
      database.items,
    )..where((item) => item.tripId.equals(importedId))).get();

    expect(importedTrip.status, 'finished');
    expect(importedTrip.name, 'Weekly groceries');
    expect(importedTrip.budget, 300000);
    expect(importedTrip.finishedSpent, 18490);
    expect(importedTrip.finishedItemCount, 2);
    expect(importedTrip.finishedCartItemCount, 2);
    expect(importedItems, hasLength(1));
    expect(importedItems.single.name, 'Milk');
    expect(importedItems.single.quantity, 2);
    expect(importedItems.single.plannedPrice, 8950);
    expect(importedItems.single.actualPrice, 9245);
    expect(importedItems.single.inCart, isTrue);

    final originalTrip = await (database.select(
      database.trips,
    )..where((trip) => trip.id.equals(tripId))).getSingleOrNull();
    expect(originalTrip, isNotNull);
    expect(originalTrip!.status, 'finished');
  });

  test(
    'import creates missing custom categories and does not seed starters',
    () async {
      final now = DateTime.utc(2026, 12, 5, 9);
      final archive = TripArchive(
        tripName: 'Imported pet shop',
        budgetMinor: 10000,
        createdAt: now,
        finishedAt: now.add(const Duration(minutes: 20)),
        currencySymbol: '₱',
        exportedAt: now.add(const Duration(minutes: 21)),
        categories: const [
          TripArchiveCategory(
            name: 'Pet Supplies',
            icon: '🐾',
            sortOrder: 8,
            isDefault: false,
          ),
        ],
        items: [
          TripArchiveItem(
            name: 'Dog food',
            categoryName: 'Pet Supplies',
            quantity: 1,
            plannedPriceMinor: 2500,
            actualPriceMinor: 2500,
            inCart: true,
            createdAt: now,
          ),
        ],
      );

      final importedId = await database.importFinishedTrip(archive);
      final importedItems = await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(importedId))).get();
      final importedCategory =
          await (database.select(database.categories)..where(
                (category) =>
                    category.id.equals(importedItems.single.categoryId),
              ))
              .getSingle();

      expect(importedCategory.name, 'Pet Supplies');
      expect(importedCategory.icon, '🐾');
      expect(importedItems, hasLength(1));
      expect(importedItems.single.name, 'Dog food');
      expect(importedItems.single.categoryId, importedCategory.id);
    },
  );

  test(
    'detects an identical imported trip but allows similar separate trips',
    () async {
      final tripId = await database.createTrip(
        name: 'Duplicate check',
        budgetMinor: 250000,
      );
      final foods = await (database.select(
        database.categories,
      )..where((category) => category.name.equals('Foods'))).getSingle();
      final itemId = await database.addItem(
        tripId: tripId,
        name: 'Rice',
        categoryId: foods.id,
        quantity: 2,
        plannedPrice: 6500,
      );
      await database.moveItemToCart(itemId, 6725);
      await database.finishTrip(tripId);

      final archive = await database.exportFinishedTrip(
        tripId,
        currencySymbol: '₱',
      );

      // Simulate receiving this archive on another phone: the source trip
      // itself is not present in this database.
      await database.deleteFinishedTrip(tripId);
      expect(await database.hasMatchingFinishedTrip(archive), isFalse);

      final importedId = await database.importFinishedTrip(archive);
      expect(await database.hasMatchingFinishedTrip(archive), isTrue);

      // A near-match with a different centavo value must not trigger the warning.
      final editedJson = archive.toJson();
      final items = editedJson['items'] as List<Object?>;
      (items.single as Map<String, Object?>)['actualPriceMinor'] = 6726;
      final nearMatch = TripArchive.decode(jsonEncode(editedJson));
      expect(await database.hasMatchingFinishedTrip(nearMatch), isFalse);

      // Detection is read-only and does not change the imported copy.
      final existingCopies = await (database.select(
        database.trips,
      )..where((trip) => trip.name.equals('Duplicate check'))).get();
      expect(existingCopies, hasLength(1));
      expect(existingCopies.single.id, importedId);
    },
  );

  test('cannot export an unfinished trip', () async {
    final tripId = await database.createTrip(name: 'Still shopping');

    await expectLater(
      database.exportFinishedTrip(tripId, currencySymbol: '₱'),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'import does not replace the active trip or append starter rows',
    () async {
      final activeId = await database.ensureActiveTrip();
      final beforeActiveItems = await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(activeId))).get();

      final now = DateTime.utc(2026, 12, 5, 9);
      final archive = TripArchive(
        tripName: 'Imported simple trip',
        budgetMinor: 50000,
        createdAt: now,
        finishedAt: now.add(const Duration(hours: 1)),
        currencySymbol: '₱',
        exportedAt: now.add(const Duration(hours: 2)),
        categories: const [
          TripArchiveCategory(
            name: 'Foods',
            icon: '🥬',
            sortOrder: 0,
            isDefault: true,
          ),
        ],
        items: [
          TripArchiveItem(
            name: 'Rice',
            categoryName: 'Foods',
            quantity: 1,
            plannedPriceMinor: 6500,
            actualPriceMinor: null,
            inCart: false,
            createdAt: now,
          ),
        ],
      );

      final importedId = await database.importFinishedTrip(archive);
      final afterActiveItems = await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(activeId))).get();
      final importedItems = await (database.select(
        database.items,
      )..where((item) => item.tripId.equals(importedId))).get();
      final importedTrip = await (database.select(
        database.trips,
      )..where((trip) => trip.id.equals(importedId))).getSingle();

      expect(afterActiveItems, hasLength(beforeActiveItems.length));
      expect(importedItems, hasLength(1));
      expect(importedItems.single.name, 'Rice');
      expect(importedTrip.status, 'finished');
      expect(importedTrip.starterListPrepared, isTrue);
    },
  );
}
