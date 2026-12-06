import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/ui/widgets/bulk_item_selection.dart';

void main() {
  Future<List<Item>> createItems(WidgetTester tester) async {
    final result = await tester.runAsync<List<Item>>(() async {
      final database = AppDatabase(NativeDatabase.memory());

      try {
        final tripId = await database.createTrip(name: 'Selection test');
        final categories = await database.watchCategories().first;
        final foodsId = categories
            .singleWhere((category) => category.name == 'Foods')
            .id;

        for (final name in ['Rice', 'Milk']) {
          await database.addItem(
            tripId: tripId,
            name: name,
            categoryId: foodsId,
            quantity: 1,
            plannedPrice: null,
          );
        }

        return await database.watchItems(tripId).first;
      } finally {
        await database.close();
      }
    });

    if (result == null) {
      throw StateError('Database fixture did not complete.');
    }

    return result;
  }

  Widget buildHarness(
    List<Item> items,
    Future<void> Function(List<int>) onDelete,
  ) {
    return ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: BulkItemSelection(
            items: items,
            onDeleteSelected: onDelete,
            builder: (context, selectionMode, selectedIds, toggle) {
              return ListView(
                children: [
                  for (final item in items)
                    ListTile(
                      title: Text(item.name),
                      onTap: selectionMode ? () => toggle(item.id) : null,
                      onLongPress: () => toggle(item.id),
                      leading: selectionMode
                          ? Checkbox(
                              value: selectedIds.contains(item.id),
                              onChanged: (_) => toggle(item.id),
                            )
                          : const Icon(Icons.shopping_basket_outlined),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  testWidgets('select all and deselect all update the selection count', (
    tester,
  ) async {
    final items = await createItems(tester);

    await tester.pumpWidget(buildHarness(items, (_) async {}));
    await tester.pump();

    await tester.tap(find.text('Select'));
    await tester.pump();

    await tester.tap(find.text('Select all'));
    await tester.pump();

    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Deselect all'), findsOneWidget);

    await tester.tap(find.text('Deselect all'));
    await tester.pump();

    expect(find.text('0 selected'), findsOneWidget);
  });

  testWidgets('long pressing an item enters selection mode', (tester) async {
    final items = await createItems(tester);

    await tester.pumpWidget(buildHarness(items, (_) async {}));
    await tester.pump();

    await tester.longPress(find.text('Rice'));
    await tester.pump();

    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Select all'), findsOneWidget);
  });

  testWidgets('cancelling confirmation keeps selected items unchanged', (
    tester,
  ) async {
    final items = await createItems(tester);
    final deleted = <int>[];

    await tester.pumpWidget(
      buildHarness(items, (ids) async => deleted.addAll(ids)),
    );
    await tester.pump();

    await tester.tap(find.text('Select'));
    await tester.pump();
    await tester.tap(find.text('Select all'));
    await tester.pump();
    await tester.tap(find.text('Delete selected'));
    await tester.pumpAndSettle();

    expect(find.text('Delete 2 selected items?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
    await tester.pumpAndSettle();

    expect(deleted, isEmpty);
    expect(find.text('2 selected'), findsOneWidget);
  });

  testWidgets('confirming deletion calls the bulk delete callback', (
    tester,
  ) async {
    final items = await createItems(tester);
    final deleted = <int>[];

    await tester.pumpWidget(
      buildHarness(items, (ids) async => deleted.addAll(ids)),
    );
    await tester.pump();

    await tester.tap(find.text('Select'));
    await tester.pump();
    await tester.tap(find.text('Select all'));
    await tester.pump();
    await tester.tap(find.text('Delete selected'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(deleted.toSet(), items.map((item) => item.id).toSet());
    expect(find.text('0 selected'), findsNothing);
    expect(find.text('Select'), findsOneWidget);
  });
}
