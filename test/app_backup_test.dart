import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/app_backup_store.dart';
import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/domain/app_backup.dart';

void main() {
  late AppDatabase database;
  late AppBackupStore store;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    store = AppBackupStore(database);
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'full backup includes every table and restores exact local data',
    () async {
      final categories = await database.select(database.categories).get();
      final foods = categories.singleWhere((row) => row.name == 'Foods');
      final customCategoryId = await database.addCategory(
        name: 'Pet Supplies',
        icon: '🐾',
      );

      final activeTripId = await database.createTrip(
        name: 'Active family shop',
        budgetMinor: 250000,
      );
      final activeItemId = await database.addItem(
        tripId: activeTripId,
        name: 'Rice',
        categoryId: foods.id,
        quantity: 2,
        plannedPrice: 6500,
      );
      await database.moveItemToCart(activeItemId, 6725);

      final finishedTripId = await database.createTrip(
        name: 'Finished pet shop',
        budgetMinor: 50000,
      );
      final petItemId = await database.addItem(
        tripId: finishedTripId,
        name: 'Dog food',
        categoryId: customCategoryId,
        quantity: 1,
        plannedPrice: 25000,
      );
      await database.moveItemToCart(petItemId, 24950);
      await database.finishTrip(finishedTripId);

      await database.updateCurrencySymbol('PHP');
      await database.updateThemeMode('dark');

      final json = await store.createBackupJson(
        exportedAt: DateTime.utc(2026, 12, 6, 1),
      );
      final decoded = AppBackup.decode(json);
      expect(decoded.trips, hasLength(2));
      expect(decoded.categories, hasLength(7));
      expect(decoded.items, hasLength(2));
      expect(decoded.priceMemories, hasLength(2));
      expect(decoded.priceHistory, hasLength(2));
      expect(
        decoded.priceHistory.map((row) => row.normalizedName),
        containsAll(['rice', 'dog food']),
      );
      expect(decoded.settings.currencySymbol, 'PHP');
      expect(decoded.settings.themeMode, 'dark');

      final restoredDatabase = AppDatabase(NativeDatabase.memory());
      addTearDown(restoredDatabase.close);
      final restoredStore = AppBackupStore(restoredDatabase);
      await restoredStore.restoreBackupJson(json, confirmed: true);

      final restoredTrips = await restoredDatabase
          .select(restoredDatabase.trips)
          .get();
      final restoredCategories = await restoredDatabase
          .select(restoredDatabase.categories)
          .get();
      final restoredItems = await restoredDatabase
          .select(restoredDatabase.items)
          .get();
      final restoredMemories = await restoredDatabase
          .select(restoredDatabase.priceMemories)
          .get();
      final restoredPriceHistory = await restoredDatabase
          .select(restoredDatabase.priceHistories)
          .get();
      final restoredSettings = await restoredDatabase
          .select(restoredDatabase.appSettings)
          .getSingle();

      expect(restoredTrips, hasLength(2));
      expect(restoredTrips.map((row) => row.id), contains(activeTripId));
      final restoredFinished = restoredTrips.singleWhere(
        (row) => row.id == finishedTripId,
      );
      expect(restoredFinished.status, 'finished');
      expect(restoredFinished.finishedSpent, 24950);
      expect(restoredFinished.finishedItemCount, 1);
      expect(restoredFinished.finishedCartItemCount, 1);

      expect(restoredCategories, hasLength(7));
      expect(
        restoredCategories
            .singleWhere((row) => row.id == customCategoryId)
            .icon,
        '🐾',
      );
      expect(restoredItems, hasLength(2));
      expect(
        restoredItems.singleWhere((row) => row.id == activeItemId).actualPrice,
        6725,
      );
      expect(restoredMemories, hasLength(2));
      expect(restoredPriceHistory, hasLength(2));
      expect(
        restoredPriceHistory.map((row) => row.priceMinor),
        containsAll([6725, 24950]),
      );
      expect(restoredSettings.currencySymbol, 'PHP');
      expect(restoredSettings.themeMode, 'dark');

      final foreignKeyViolations = await restoredDatabase
          .customSelect('PRAGMA foreign_key_check')
          .get();
      expect(foreignKeyViolations, isEmpty);
    },
  );

  test(
    'restore requires explicit confirmation and leaves data unchanged',
    () async {
      final tripId = await database.createTrip(name: 'Keep this trip');
      final backup = await store.createBackupJson();

      await expectLater(
        store.restoreBackupJson(backup, confirmed: false),
        throwsA(isA<StateError>()),
      );

      final trip = await (database.select(
        database.trips,
      )..where((row) => row.id.equals(tripId))).getSingleOrNull();
      expect(trip, isNotNull);
      expect(trip!.name, 'Keep this trip');
    },
  );

  test(
    'invalid foreign-key references are rejected before database changes',
    () async {
      final keepId = await database.createTrip(name: 'Existing local trip');
      final backup = await store.createBackupJson();
      final json = jsonDecode(backup) as Map<String, Object?>;
      final data = json['data'] as Map<String, Object?>;
      final items = data['items'] as List<Object?>;
      items.add({
        'id': 999,
        'tripId': keepId,
        'name': 'Broken reference',
        'categoryId': 999999,
        'quantity': 1,
        'plannedPriceMinor': null,
        'actualPriceMinor': null,
        'inCart': false,
        'createdAt': DateTime.utc(2026, 12, 6).toIso8601String(),
      });

      await expectLater(
        store.restoreBackupJson(jsonEncode(json), confirmed: true),
        throwsA(isA<FormatException>()),
      );

      final trip = await (database.select(
        database.trips,
      )..where((row) => row.id.equals(keepId))).getSingleOrNull();
      expect(trip, isNotNull);
      expect(trip!.name, 'Existing local trip');
    },
  );

  test('database restore rolls back all deletes if an insert fails', () async {
    final existingId = await database.createTrip(name: 'Must survive rollback');
    final foods = (await database.select(database.categories).get()).first;
    await database.addScannedItemToCart(
      tripId: existingId,
      name: 'Keep price history',
      categoryId: foods.id,
      quantity: 1,
      actualPriceMinor: 1234,
    );

    final incomingDatabase = AppDatabase(NativeDatabase.memory());
    addTearDown(incomingDatabase.close);
    await incomingDatabase.createTrip(name: 'Incoming replacement');
    final incomingJson = await AppBackupStore(
      incomingDatabase,
    ).createBackupJson();

    await database.customStatement('''
      CREATE TRIGGER reject_backup_trip
      BEFORE INSERT ON trips
      BEGIN
        SELECT RAISE(ABORT, 'intentional restore rollback test');
      END;
    ''');

    await expectLater(
      store.restoreBackupJson(incomingJson, confirmed: true),
      throwsA(anything),
    );

    final existing = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(existingId))).getSingleOrNull();
    expect(existing, isNotNull);
    expect(existing!.name, 'Must survive rollback');
    expect(await database.select(database.categories).get(), isNotEmpty);
    expect(await database.select(database.appSettings).get(), hasLength(1));
    final preservedHistory = await database
        .select(database.priceHistories)
        .get();
    expect(preservedHistory, hasLength(1));
    expect(preservedHistory.single.priceMinor, 1234);
  });

  test(
    'managed backup files validate content and block path traversal',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'reochi_backup_test_',
      );
      addTearDown(() async {
        if (await directory.exists()) await directory.delete(recursive: true);
      });
      final fileStore = AppBackupStore(
        database,
        documentsDirectoryProvider: () async => directory,
      );

      final saved = await fileStore.saveBackup(requestedName: 'Family backup');
      expect(saved.fileName, 'Family backup.cartbuddy-backup.json');
      expect(await File(saved.path).exists(), isTrue);
      expect((await fileStore.listBackups()), hasLength(1));
      expect(
        AppBackup.decode(
          await fileStore.readBackup(saved.fileName),
        ).settings.id,
        1,
      );

      await expectLater(
        fileStore.readBackup('../outside.cartbuddy-backup.json'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        fileStore.deleteBackup('../outside.cartbuddy-backup.json'),
        throwsA(isA<FormatException>()),
      );

      await fileStore.deleteBackup(saved.fileName);
      expect(await fileStore.listBackups(), isEmpty);
    },
  );

  test(
    'invalid price-history references are rejected before restore',
    () async {
      final keepId = await database.createTrip(name: 'Preserve this trip');
      final backup = await store.createBackupJson();
      final root = jsonDecode(backup) as Map<String, Object?>;
      final data = root['data'] as Map<String, Object?>;
      final history = data['priceHistory'] as List<Object?>;
      history.add({
        'normalizedName': 'rice',
        'priceMinor': 6500,
        'categoryId': 999999,
        'tripId': keepId,
        'observedAt': DateTime.utc(2026, 12, 6).toIso8601String(),
      });

      await expectLater(
        store.restoreBackupJson(jsonEncode(root), confirmed: true),
        throwsA(isA<FormatException>()),
      );

      final trip = await (database.select(
        database.trips,
      )..where((row) => row.id.equals(keepId))).getSingleOrNull();
      expect(trip, isNotNull);
      expect(trip!.name, 'Preserve this trip');
      expect(await database.select(database.priceHistories).get(), isEmpty);
    },
  );

  test('version 1 backups still restore with empty price history', () async {
    final currentJson = await store.createBackupJson();
    final root = jsonDecode(currentJson) as Map<String, Object?>;
    root['version'] = 1;
    final data = root['data'] as Map<String, Object?>;
    data.remove('priceHistory');

    final decoded = AppBackup.decode(jsonEncode(root));
    expect(decoded.priceHistory, isEmpty);
    expect(decoded.settings.id, 1);
  });

  test('backup decoder rejects unsupported versions and malformed data', () {
    expect(
      () => AppBackup.decode('{not json'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => AppBackup.decode(
        jsonEncode({'format': appBackupFormat, 'version': 999}),
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
