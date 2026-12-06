import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/providers.dart';
import 'package:cart_buddy/ui/screens/cart_screen.dart';
import 'package:cart_buddy/ui/screens/list_screen.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  Future<({Trip trip, List<Item> items, List<Category> categories})>
  createFixture({required bool inCart}) async {
    final tripId = await database.createTrip(name: 'M4.11 selection test');
    final categories = await database.select(database.categories).get();
    final foods = categories.singleWhere(
      (category) => category.name == 'Foods',
    );

    for (final name in ['Rice', 'Milk']) {
      await database
          .into(database.items)
          .insert(
            ItemsCompanion.insert(
              tripId: tripId,
              name: name,
              categoryId: foods.id,
              inCart: Value(inCart),
              actualPrice: Value<int?>(inCart ? 450 : null),
            ),
          );
    }

    final trip = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(tripId))).getSingle();

    final items = await (database.select(
      database.items,
    )..where((row) => row.tripId.equals(tripId))).get();

    return (trip: trip, items: items, categories: categories);
  }

  Widget appWithFixture(
    Widget child, {
    required Trip trip,
    required List<Item> items,
    required List<Category> categories,
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        currencySymbolProvider.overrideWithValue('₱'),
        itemsProvider(trip.id).overrideWith((ref) => Stream.value(items)),
        categoriesProvider.overrideWith((ref) => Stream.value(categories)),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  Future<void> selectAll(WidgetTester tester) async {
    final select = find.text('Select');
    expect(select, findsOneWidget);
    await tester.tap(select);
    await tester.pump();

    final selectAllButton = find.text('Select all');
    expect(selectAllButton, findsOneWidget);
    await tester.tap(selectAllButton);
    await tester.pump();

    expect(find.text('2 selected'), findsOneWidget);
  }

  Future<void> cancelSelection(WidgetTester tester) async {
    final cancel = find.text('Cancel');
    expect(cancel, findsOneWidget);
    await tester.tap(cancel);
    await tester.pump();

    expect(find.text('Select'), findsOneWidget);
    expect(find.text('2 selected'), findsNothing);
  }

  Future<void> confirmDeletion(WidgetTester tester, {int count = 2}) async {
    final deleteSelected = find.text('Delete selected');
    expect(deleteSelected, findsOneWidget);
    await tester.tap(deleteSelected);
    await tester.pump();

    expect(find.text('Delete $count selected items?'), findsOneWidget);

    final confirm = find.widgetWithText(FilledButton, 'Delete');
    expect(confirm, findsOneWidget);
    await tester.tap(confirm);
    await tester.pump();

    // Allow the native Drift operation to finish without waiting for global
    // widget idle, which can be held open by screen streams and snackbars.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }

  Future<List<Item>> readRemainingItems(int tripId) async {
    return (database.select(
      database.items,
    )..where((item) => item.tripId.equals(tripId))).get();
  }

  testWidgets('Shopping List supports select all and cancel', (tester) async {
    final fixture = await createFixture(inCart: false);

    await tester.pumpWidget(
      appWithFixture(
        ListScreen(trip: fixture.trip, onAddItem: () {}),
        trip: fixture.trip,
        items: fixture.items,
        categories: fixture.categories,
      ),
    );
    await pumpScreen(tester);

    await selectAll(tester);
    await cancelSelection(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Cart supports select all and cancel', (tester) async {
    final fixture = await createFixture(inCart: true);

    await tester.pumpWidget(
      appWithFixture(
        CartScreen(trip: fixture.trip),
        trip: fixture.trip,
        items: fixture.items,
        categories: fixture.categories,
      ),
    );
    await pumpScreen(tester);

    await selectAll(tester);
    await cancelSelection(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Shopping List confirms and deletes selected database items', (
    tester,
  ) async {
    final fixture = await createFixture(inCart: false);

    await tester.pumpWidget(
      appWithFixture(
        ListScreen(trip: fixture.trip, onAddItem: () {}),
        trip: fixture.trip,
        items: fixture.items,
        categories: fixture.categories,
      ),
    );
    await pumpScreen(tester);

    await selectAll(tester);
    await confirmDeletion(tester);

    final remaining = await tester.runAsync(
      () => readRemainingItems(fixture.trip.id),
    );

    if (remaining == null) {
      fail('Database verification did not complete.');
    }
    expect(remaining, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cart confirms and deletes selected database items', (
    tester,
  ) async {
    final fixture = await createFixture(inCart: true);

    await tester.pumpWidget(
      appWithFixture(
        CartScreen(trip: fixture.trip),
        trip: fixture.trip,
        items: fixture.items,
        categories: fixture.categories,
      ),
    );
    await pumpScreen(tester);

    await selectAll(tester);
    await confirmDeletion(tester);

    final remaining = await tester.runAsync(
      () => readRemainingItems(fixture.trip.id),
    );

    if (remaining == null) {
      fail('Database verification did not complete.');
    }
    expect(remaining, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Shopping List supports individual selection and selective deletion',
    (tester) async {
      final fixture = await createFixture(inCart: false);

      await tester.pumpWidget(
        appWithFixture(
          ListScreen(trip: fixture.trip, onAddItem: () {}),
          trip: fixture.trip,
          items: fixture.items,
          categories: fixture.categories,
        ),
      );
      await pumpScreen(tester);

      await tester.longPress(find.text('Rice'));
      await tester.pump();
      expect(find.text('1 selected'), findsOneWidget);

      await tester.tap(find.text('Select all'));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);

      await tester.tap(find.text('Deselect all'));
      await tester.pump();
      expect(find.text('0 selected'), findsOneWidget);

      await tester.longPress(find.text('Rice'));
      await tester.pump();
      expect(find.text('1 selected'), findsOneWidget);

      await confirmDeletion(tester, count: 1);

      final remaining = await tester.runAsync(
        () => readRemainingItems(fixture.trip.id),
      );
      if (remaining == null) {
        fail('Could not verify remaining Shopping List items.');
      }

      expect(remaining.length, 1);
      expect(remaining.single.name, 'Milk');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Cart supports individual selection and selective deletion', (
    tester,
  ) async {
    final fixture = await createFixture(inCart: true);

    await tester.pumpWidget(
      appWithFixture(
        CartScreen(trip: fixture.trip),
        trip: fixture.trip,
        items: fixture.items,
        categories: fixture.categories,
      ),
    );
    await pumpScreen(tester);

    await tester.longPress(find.text('Rice'));
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.text('Select all'));
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.text('Deselect all'));
    await tester.pump();
    expect(find.text('0 selected'), findsOneWidget);

    await tester.longPress(find.text('Rice'));
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);

    await confirmDeletion(tester, count: 1);

    final remaining = await tester.runAsync(
      () => readRemainingItems(fixture.trip.id),
    );
    if (remaining == null) {
      fail('Could not verify remaining Cart items.');
    }

    expect(remaining.length, 1);
    expect(remaining.single.name, 'Milk');
    expect(tester.takeException(), isNull);
  });
}
