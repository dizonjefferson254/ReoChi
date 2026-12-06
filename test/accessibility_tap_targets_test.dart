import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/providers.dart';
import 'package:cart_buddy/ui/screens/cart_screen.dart';
import 'package:cart_buddy/ui/screens/list_screen.dart';
import 'package:cart_buddy/ui/widgets/category_management_sheet.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  Future<({Trip trip, Item item, List<Category> categories})>
  createTripWithOneItem() async {
    // This is a geometry test, not a starter-list test. Keep the fixture small
    // and avoid starting a database stream just to find the item in the UI.
    final tripId = await database.createTrip(name: 'Tap target test trip');
    final categories = await database.select(database.categories).get();
    final foods = categories.singleWhere(
      (category) => category.name == 'Foods',
    );
    final itemId = await database
        .into(database.items)
        .insert(
          ItemsCompanion.insert(
            tripId: tripId,
            name: 'Test grocery',
            categoryId: foods.id,
          ),
        );
    final trip = await (database.select(
      database.trips,
    )..where((row) => row.id.equals(tripId))).getSingle();
    final item = await (database.select(
      database.items,
    )..where((row) => row.id.equals(itemId))).getSingle();
    return (trip: trip, item: item, categories: categories);
  }

  Widget appWithFixture(
    Widget child, {
    required int tripId,
    required List<Item> items,
    required List<Category> categories,
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        currencySymbolProvider.overrideWithValue('₱'),
        // Use finite fixture streams so disposing ProviderScope does not leave
        // Drift's delayed query-stream close timers in Flutter's fake clock.
        itemsProvider(tripId).overrideWith((ref) => Stream.value(items)),
        categoriesProvider.overrideWith((ref) => Stream.value(categories)),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    // Stream providers and short Material animations need frames, but these
    // screens intentionally remain live; waiting for global idle is unsafe.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  Future<void> revealControl(WidgetTester tester, Finder control) async {
    await tester.ensureVisible(control);
    await tester.pump(const Duration(milliseconds: 150));
  }

  testWidgets('shopping-list edit action has a 48 dp tap target', (
    tester,
  ) async {
    final fixture = await createTripWithOneItem();
    await tester.pumpWidget(
      appWithFixture(
        ListScreen(trip: fixture.trip, onAddItem: () {}),
        tripId: fixture.trip.id,
        items: [fixture.item],
        categories: fixture.categories,
      ),
    );
    await pumpScreen(tester);

    final editButton = find.byTooltip('Edit ${fixture.item.name}');
    expect(editButton, findsOneWidget);
    await revealControl(tester, editButton);

    final size = tester.getSize(editButton);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets(
    'cart edit, delete, and quantity actions have 48 dp tap targets',
    (tester) async {
      final fixture = await createTripWithOneItem();
      await database.updateItemQuantity(fixture.item.id, 2);
      await database.moveItemToCart(fixture.item.id, 450);
      final cartItem = await (database.select(
        database.items,
      )..where((row) => row.id.equals(fixture.item.id))).getSingle();

      await tester.pumpWidget(
        appWithFixture(
          CartScreen(trip: fixture.trip),
          tripId: fixture.trip.id,
          items: [cartItem],
          categories: fixture.categories,
        ),
      );
      await pumpScreen(tester);

      for (final tooltip in [
        'Edit ${cartItem.name}',
        'Delete ${cartItem.name}',
        'Decrease quantity for ${cartItem.name}',
        'Increase quantity for ${cartItem.name}',
      ]) {
        final control = find.byTooltip(tooltip);
        expect(control, findsOneWidget, reason: 'Missing control: $tooltip');
        await revealControl(tester, control);
        final size = tester.getSize(control);
        expect(
          size.width,
          greaterThanOrEqualTo(48),
          reason: '$tooltip should be at least 48 dp wide',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(48),
          reason: '$tooltip should be at least 48 dp tall',
        );
      }
    },
  );

  testWidgets('category rename and delete actions have 48 dp tap targets', (
    tester,
  ) async {
    await database.createTrip(name: 'Tap target test trip');
    final categories = await database.select(database.categories).get();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          currencySymbolProvider.overrideWithValue('₱'),
          categoriesProvider.overrideWith((ref) => Stream.value(categories)),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showCategoryManagementSheet(context),
                  child: const Text('Open categories'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpScreen(tester);

    await tester.tap(find.text('Open categories'));
    await pumpScreen(tester);

    for (final tooltip in ['Rename Foods', 'Delete Foods']) {
      final control = find.byTooltip(tooltip);
      expect(control, findsOneWidget);
      final size = tester.getSize(control);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
  });
}
