import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/providers.dart';
import 'package:cart_buddy/ui/screens/price_insights_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late int tripId;
  late int foodsId;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    tripId = await database.startNewTrip(
      name: 'Price insights test',
      budgetMinor: 0,
    );
    final categories = await database.watchCategories().first;
    foodsId = categories.singleWhere((row) => row.name == 'Foods').id;
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpInsights(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: const MaterialApp(home: PriceInsightsScreen()),
      ),
    );
  }

  testWidgets('shows confirmed price statistics and category', (tester) async {
    final itemId = await database.addScannedItemToCart(
      tripId: tripId,
      name: 'Rice',
      categoryId: foodsId,
      quantity: 1,
      actualPriceMinor: 10000,
    );
    await database.updateItem(
      id: itemId,
      name: 'Rice',
      categoryId: foodsId,
      quantity: 1,
      plannedPrice: null,
      actualPrice: 12000,
    );

    await pumpInsights(tester);
    await _pumpUntilFound(tester, find.text('Rice'));

    expect(find.text('Latest confirmed price'), findsOneWidget);
    expect(find.text('₱120.00'), findsOneWidget);
    expect(find.textContaining('Average'), findsOneWidget);
    expect(find.textContaining('₱100.00'), findsOneWidget);
    expect(find.textContaining('₱120.00'), findsWidgets);
    expect(find.textContaining('Foods'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    expect(find.textContaining('Up ₱20.00'), findsOneWidget);

    await _disposeInsights(tester);
  });

  testWidgets('opens dated observation timeline for a product', (tester) async {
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
      quantity: 1,
      plannedPrice: null,
      actualPrice: 12500,
    );

    await pumpInsights(tester);
    await _pumpUntilFound(tester, find.text('Fresh Milk'));
    await tester.tap(find.text('Fresh Milk'));
    await _pumpUntilFound(tester, find.text('Price timeline'));

    expect(find.text('Price overview'), findsOneWidget);
    expect(find.text('₱125.00'), findsWidgets);
    expect(find.text('₱100.00'), findsWidgets);
    expect(find.text('2 checks'), findsOneWidget);
    expect(find.text('Latest'), findsWidgets);
    expect(find.textContaining('Trip #$tripId'), findsWidgets);

    await _disposeInsights(tester);
  });

  testWidgets('explains how the price history is populated when empty', (
    tester,
  ) async {
    await pumpInsights(tester);
    await _pumpUntilFound(tester, find.text('Your price history starts here'));

    expect(
      find.textContaining('confirm an item’s actual price in the cart'),
      findsOneWidget,
    );
    expect(find.textContaining('Stored only on this device'), findsOneWidget);

    await _disposeInsights(tester);
  });
}

Future<void> _disposeInsights(WidgetTester tester) async {
  // Unmount Riverpod providers before the test ends. Drift schedules a
  // zero-delay timer while closing query streams; advance the fake clock so
  // those cleanup timers finish before Flutter checks pending timers.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var frame = 0; frame < 40; frame++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('Widget did not appear after 40 test frames: $finder');
}
