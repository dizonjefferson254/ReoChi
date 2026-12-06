import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../domain/money.dart';
import '../../providers.dart';
import '../widgets/actual_price_sheet.dart';
import '../widgets/budget_header.dart';
import '../widgets/bulk_item_selection.dart';
import '../widgets/item_editor_sheet.dart';

class ListScreen extends ConsumerWidget {
  const ListScreen({required this.trip, required this.onAddItem, super.key});

  final Trip trip;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencySymbol = ref.watch(currencySymbolProvider);
    final itemsAsync = ref.watch(itemsProvider(trip.id));
    final categoriesAsync = ref.watch(categoriesProvider);

    return itemsAsync.when(
      data: (items) => categoriesAsync.when(
        data: (categories) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: BudgetHeader(trip: trip, items: items),
            ),
            Expanded(
              child: items.where((item) => !item.inCart).isEmpty
                  ? _EmptyListState(onAdd: onAddItem)
                  : BulkItemSelection(
                      items: items.where((item) => !item.inCart).toList(),
                      onDeleteSelected: (ids) =>
                          ref.read(repositoryProvider).deleteItems(ids),
                      builder:
                          (
                            context,
                            selectionMode,
                            selectedIds,
                            onToggleSelection,
                          ) => _GroupedShoppingList(
                            items: items.where((item) => !item.inCart).toList(),
                            categories: categories,
                            currencySymbol: currencySymbol,
                            selectionMode: selectionMode,
                            selectedItemIds: selectedIds,
                            onToggleSelection: onToggleSelection,
                            onMoveToCart: (item) =>
                                _moveToCart(context, ref, item, currencySymbol),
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
        ),
        loading: () => const Center(child: Text('Loading categories…')),
        error: (error, stack) =>
            Center(child: Text('Could not load categories: $error')),
      ),
      loading: () => const Center(child: Text('Loading your list…')),
      error: (error, stack) =>
          Center(child: Text('Could not load items: $error')),
    );
  }

  Future<void> _moveToCart(
    BuildContext context,
    WidgetRef ref,
    Item item,
    String currencySymbol,
  ) async {
    final actualPrice = await showActualPriceSheet(
      context,
      item,
      currencySymbol: currencySymbol,
    );
    if (actualPrice == null) return;
    try {
      await ref.read(repositoryProvider).moveToCart(item.id, actualPrice);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add item to cart: $error')),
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
        plannedPrice: result.priceMinor,
        actualPrice: item.actualPrice,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update item: $error')),
        );
      }
    }
  }
}

class _EmptyListState extends StatelessWidget {
  const _EmptyListState({required this.onAdd});

  final VoidCallback onAdd;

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
                  Icon(Icons.playlist_add, size: 58, color: colors.primary),
                  const SizedBox(height: 14),
                  Text(
                    'Your list is empty',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add the groceries you plan to buy. Your list stays on this device.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('Add your first item'),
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

class _GroupedShoppingList extends StatelessWidget {
  const _GroupedShoppingList({
    required this.items,
    required this.categories,
    required this.currencySymbol,
    required this.onMoveToCart,
    required this.onEdit,
    required this.onDelete,
    required this.selectionMode,
    required this.selectedItemIds,
    required this.onToggleSelection,
  });

  final List<Item> items;
  final List<Category> categories;
  final String currencySymbol;
  final ValueChanged<Item> onMoveToCart;
  final ValueChanged<Item> onEdit;
  final ValueChanged<Item> onDelete;
  final bool selectionMode;
  final Set<int> selectedItemIds;
  final ValueChanged<int> onToggleSelection;

  @override
  Widget build(BuildContext context) {
    Category? fallback;
    for (final category in categories) {
      if (category.name == 'Others') {
        fallback = category;
        break;
      }
    }

    final groups = <int, List<Item>>{};
    for (final item in items) {
      final exists = categories.any(
        (category) => category.id == item.categoryId,
      );
      final key = exists ? item.categoryId : (fallback?.id ?? item.categoryId);
      groups.putIfAbsent(key, () => []).add(item);
    }

    // Keep every category visible as its own section, even when empty. This
    // makes Foods, Snacks, Drinks, Household, Personal Care and Others easy
    // to find instead of presenting a single flat grocery list.
    final orderedCategories = List<Category>.of(categories);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 104),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: orderedCategories.length,
      itemBuilder: (context, index) {
        final category = orderedCategories[index];
        final groupItems = groups[category.id] ?? const <Item>[];
        final estimatedMinor = _estimatedSubtotal(groupItems);
        final hasEstimate = groupItems.any((item) => item.plannedPrice != null);
        final subtitle = groupItems.isEmpty
            ? 'No items yet'
            : '${groupItems.length} ${groupItems.length == 1 ? 'item' : 'items'}'
                  '${hasEstimate ? ' • ${Money.formatMinorUnits(estimatedMinor, symbol: currencySymbol)} est.' : ''}';

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            initiallyExpanded: groupItems.isNotEmpty,
            leading: SizedBox(
              width: 30,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  category.icon,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ),
            title: Text(
              category.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            children: groupItems.isEmpty
                ? [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.add_circle_outline,
                            size: 18,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No ${category.name.toLowerCase()} added yet',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]
                : groupItems
                      .map(
                        (item) => Dismissible(
                          key: ValueKey('list-${item.id}'),
                          direction: selectionMode
                              ? DismissDirection.none
                              : DismissDirection.endToStart,
                          background: Container(
                            color: Theme.of(context).colorScheme.errorContainer,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 22),
                            child: Icon(
                              Icons.delete_outline,
                              color: Theme.of(
                                context,
                              ).colorScheme.onErrorContainer,
                            ),
                          ),
                          onDismissed: (_) => onDelete(item),
                          child: _PlanningItemTile(
                            item: item,
                            currencySymbol: currencySymbol,
                            selectionMode: selectionMode,
                            selected: selectedItemIds.contains(item.id),
                            onToggleSelection: () => onToggleSelection(item.id),
                            onMoveToCart: () => onMoveToCart(item),
                            onEdit: () => onEdit(item),
                          ),
                        ),
                      )
                      .toList(),
          ),
        );
      },
    );
  }

  int _estimatedSubtotal(List<Item> items) {
    var total = 0;
    for (final item in items) {
      if (item.plannedPrice != null) {
        total = Money.addMinorUnits(
          total,
          Money.multiplyMinorUnits(item.plannedPrice!, item.quantity),
        );
      }
    }
    return total;
  }
}

class _PlanningItemTile extends StatelessWidget {
  const _PlanningItemTile({
    required this.item,
    required this.currencySymbol,
    required this.selectionMode,
    required this.selected,
    required this.onToggleSelection,
    required this.onMoveToCart,
    required this.onEdit,
  });

  final Item item;
  final String currencySymbol;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onToggleSelection;
  final VoidCallback onMoveToCart;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final price = item.plannedPrice == null
        ? 'No estimate'
        : '${Money.formatMinorUnits(item.plannedPrice!, symbol: currencySymbol)} each';

    return ListTile(
      selected: selectionMode && selected,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      minLeadingWidth: 38,
      horizontalTitleGap: 8,
      visualDensity: VisualDensity.compact,
      onTap: selectionMode ? onToggleSelection : onEdit,
      onLongPress: selectionMode ? null : onToggleSelection,
      leading: selectionMode
          ? Checkbox(
              value: selected,
              visualDensity: VisualDensity.compact,
              semanticLabel: 'Select ${item.name}',
              onChanged: (_) => onToggleSelection(),
            )
          : Checkbox(
              value: false,
              visualDensity: VisualDensity.compact,
              semanticLabel: 'Add ${item.name} to cart',
              onChanged: (_) => onMoveToCart(),
            ),
      title: Text(
        item.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        'Qty ${item.quantity} • $price',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: selectionMode
          ? null
          : IconButton(
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              tooltip: 'Edit ${item.name}',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
    );
  }
}
