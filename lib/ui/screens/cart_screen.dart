import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../domain/budget_calculator.dart';
import '../../domain/money.dart';
import '../../providers.dart';
import '../widgets/budget_header.dart';
import '../widgets/bulk_item_selection.dart';
import '../widgets/item_editor_sheet.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({required this.trip, super.key});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencySymbol = ref.watch(currencySymbolProvider);
    final itemsAsync = ref.watch(itemsProvider(trip.id));
    final categoriesAsync = ref.watch(categoriesProvider);

    return itemsAsync.when(
      data: (allItems) => categoriesAsync.when(
        data: (categories) {
          final cartItems = allItems.where((item) => item.inCart).toList();
          final summary = calculateBudget(
            budgetMinor: trip.budget,
            lines: allItems.map(
              (item) => BudgetLine(
                quantity: item.quantity,
                inCart: item.inCart,
                actualPriceMinor: item.actualPrice,
                plannedPriceMinor: item.plannedPrice,
              ),
            ),
          );

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: BudgetHeader(trip: trip, items: allItems),
              ),
              Expanded(
                child: cartItems.isEmpty
                    ? const _EmptyCartState()
                    : BulkItemSelection(
                        items: cartItems,
                        onDeleteSelected: (ids) =>
                            ref.read(repositoryProvider).deleteItems(ids),
                        builder:
                            (
                              context,
                              selectionMode,
                              selectedIds,
                              onToggleSelection,
                            ) => _CartContents(
                              items: cartItems,
                              categories: categories,
                              totalMinor: summary.spentMinor,
                              currencySymbol: currencySymbol,
                              selectionMode: selectionMode,
                              selectedItemIds: selectedIds,
                              onToggleSelection: onToggleSelection,
                              onQuantityChange: (item, quantity) =>
                                  _changeQuantity(context, ref, item, quantity),
                              onEdit: (item) => _editItem(
                                context,
                                ref,
                                item,
                                categories,
                                currencySymbol,
                              ),
                              onDelete: (item) => ref
                                  .read(repositoryProvider)
                                  .deleteItem(item.id),
                            ),
                      ),
              ),
            ],
          );
        },
        loading: () => const Center(child: Text('Loading categories…')),
        error: (error, stack) =>
            Center(child: Text('Could not load categories: $error')),
      ),
      loading: () => const Center(child: Text('Loading your cart…')),
      error: (error, stack) =>
          Center(child: Text('Could not load cart items: $error')),
    );
  }

  Future<void> _changeQuantity(
    BuildContext context,
    WidgetRef ref,
    Item item,
    int quantity,
  ) async {
    try {
      await ref.read(repositoryProvider).updateQuantity(item.id, quantity);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update quantity: $error')),
        );
      }
    }
  }

  Future<void> _editItem(
    BuildContext context,
    WidgetRef ref,
    Item item,
    List<Category> categories,
    String currencySymbol,
  ) async {
    final repository = ref.read(repositoryProvider);
    final result = await showItemEditorSheet(
      context,
      categories: categories,
      item: item,
      editingCartItem: true,
      currencySymbol: currencySymbol,
      searchPriceMemories: repository.searchPriceMemories,
    );
    if (result == null) return;
    try {
      await repository.updateItem(
        id: item.id,
        name: result.name,
        categoryId: result.categoryId,
        quantity: result.quantity,
        plannedPrice: item.plannedPrice,
        actualPrice: result.priceMinor,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update cart item: $error')),
        );
      }
    }
  }
}

class _EmptyCartState extends StatelessWidget {
  const _EmptyCartState();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight > 40
                ? constraints.maxHeight - 40
                : 0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shopping_cart_outlined,
                    size: 58,
                    color: colors.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your cart is empty',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'When you pick an item, tap its cart icon in List and enter the actual price.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartContents extends StatelessWidget {
  const _CartContents({
    required this.items,
    required this.categories,
    required this.totalMinor,
    required this.currencySymbol,
    required this.onQuantityChange,
    required this.onEdit,
    required this.onDelete,
    required this.selectionMode,
    required this.selectedItemIds,
    required this.onToggleSelection,
  });

  final List<Item> items;
  final List<Category> categories;
  final int totalMinor;
  final String currencySymbol;
  final void Function(Item item, int quantity) onQuantityChange;
  final ValueChanged<Item> onEdit;
  final ValueChanged<Item> onDelete;
  final bool selectionMode;
  final Set<int> selectedItemIds;
  final ValueChanged<int> onToggleSelection;

  @override
  Widget build(BuildContext context) {
    final categoryTotals = <int, int>{};
    final categoryCounts = <int, int>{};
    for (final item in items) {
      final amount = item.actualPrice == null
          ? 0
          : Money.multiplyMinorUnits(item.actualPrice!, item.quantity);
      categoryTotals[item.categoryId] = Money.addMinorUnits(
        categoryTotals[item.categoryId] ?? 0,
        amount,
      );
      categoryCounts[item.categoryId] =
          (categoryCounts[item.categoryId] ?? 0) + item.quantity;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 104),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cart summary',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${items.fold<int>(0, (sum, item) => sum + item.quantity)} total items • ${items.length} product lines',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Divider(height: 22),
                for (final category in categories.where(
                  (category) => categoryCounts.containsKey(category.id),
                ))
                  _CategoryTotalRow(
                    icon: category.icon,
                    name: category.name,
                    count: categoryCounts[category.id] ?? 0,
                    total: Money.formatMinorUnits(
                      categoryTotals[category.id] ?? 0,
                      symbol: currencySymbol,
                    ),
                  ),
                const Divider(height: 22),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final total = Money.formatMinorUnits(
                      totalMinor,
                      symbol: currencySymbol,
                    );
                    if (constraints.maxWidth < 300) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Grand total',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          SizedBox(
                            width: double.infinity,
                            child: FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                total,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Grand total',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Flexible(
                          child: FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              total,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final item in items)
          Dismissible(
            key: ValueKey('cart-${item.id}'),
            direction: selectionMode
                ? DismissDirection.none
                : DismissDirection.endToStart,
            background: Container(
              margin: const EdgeInsets.only(bottom: 9),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 22),
              child: Icon(
                Icons.delete_outline,
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
            onDismissed: (_) => onDelete(item),
            child: _CartItemCard(
              item: item,
              category: _findCategory(categories, item.categoryId),
              selectionMode: selectionMode,
              selected: selectedItemIds.contains(item.id),
              onToggleSelection: () => onToggleSelection(item.id),
              onQuantityChange: (quantity) => onQuantityChange(item, quantity),
              onEdit: () => onEdit(item),
              onDelete: () => onDelete(item),
              currencySymbol: currencySymbol,
            ),
          ),
      ],
    );
  }
}

class _CategoryTotalRow extends StatelessWidget {
  const _CategoryTotalRow({
    required this.icon,
    required this.name,
    required this.count,
    required this.total,
  });

  final String icon;
  final String name;
  final int count;
  final String total;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final description = '$count pcs • $total';
        if (constraints.maxWidth < 340) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$icon  $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$icon  $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.category,
    required this.selectionMode,
    required this.selected,
    required this.onToggleSelection,
    required this.onQuantityChange,
    required this.onEdit,
    required this.onDelete,
    required this.currencySymbol,
  });

  final Item item;
  final Category? category;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onToggleSelection;
  final ValueChanged<int> onQuantityChange;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final unitPrice = item.actualPrice ?? 0;
    final lineTotal = Money.multiplyMinorUnits(unitPrice, item.quantity);

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: selectionMode && selected ? colors.secondaryContainer : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: selectionMode ? onToggleSelection : null,
        onLongPress: selectionMode ? null : onToggleSelection,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (selectionMode)
                    Checkbox(
                      value: selected,
                      visualDensity: VisualDensity.compact,
                      semanticLabel: 'Select ${item.name}',
                      onChanged: (_) => onToggleSelection(),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${category?.icon ?? '🛍️'}  ${category?.name ?? 'Others'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!selectionMode) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'Edit ${item.name}',
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'Delete ${item.name}',
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unit price × quantity',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Text(
                          '${Money.formatMinorUnits(unitPrice, symbol: currencySymbol)} × ${item.quantity}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Line total',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            alignment: Alignment.centerRight,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              Money.formatMinorUnits(
                                lineTotal,
                                symbol: currencySymbol,
                              ),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!selectionMode) ...[
                const SizedBox(height: 5),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: 'Decrease quantity for ${item.name}',
                        onPressed: item.quantity > 1
                            ? () => onQuantityChange(item.quantity - 1)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      SizedBox(
                        width: 42,
                        child: Center(
                          child: Text(
                            '${item.quantity}',
                            maxLines: 1,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: 'Increase quantity for ${item.name}',
                        onPressed: item.quantity < 9999
                            ? () => onQuantityChange(item.quantity + 1)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Category? _findCategory(List<Category> categories, int id) {
  for (final category in categories) {
    if (category.id == id) return category;
  }
  return null;
}
