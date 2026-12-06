import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../../domain/money.dart';
import 'price_memory_autocomplete_field.dart';

class ScannedItemDraft {
  const ScannedItemDraft({
    required this.name,
    required this.categoryId,
    required this.quantity,
    required this.actualPriceMinor,
  });

  final String name;
  final int categoryId;
  final int quantity;
  final int actualPriceMinor;
}

Future<ScannedItemDraft?> showScannedItemSheet(
  BuildContext context, {
  required List<Category> categories,
  required String currencySymbol,
  int? initialPriceMinor,
  String? initialName,
  required Future<List<PriceMemory>> Function(String query) searchPriceMemories,
}) {
  return showModalBottomSheet<ScannedItemDraft>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ScannedItemSheet(
      categories: categories,
      currencySymbol: currencySymbol,
      initialPriceMinor: initialPriceMinor,
      initialName: initialName,
      searchPriceMemories: searchPriceMemories,
    ),
  );
}

class _ScannedItemSheet extends StatefulWidget {
  const _ScannedItemSheet({
    required this.categories,
    required this.currencySymbol,
    required this.initialPriceMinor,
    required this.initialName,
    required this.searchPriceMemories,
  });

  final List<Category> categories;
  final String currencySymbol;
  final int? initialPriceMinor;
  final String? initialName;
  final Future<List<PriceMemory>> Function(String query) searchPriceMemories;

  @override
  State<_ScannedItemSheet> createState() => _ScannedItemSheetState();
}

class _ScannedItemSheetState extends State<_ScannedItemSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _quantityController;
  late final FocusNode _nameFocusNode;
  late int _categoryId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _nameFocusNode = FocusNode();
    _priceController = TextEditingController(
      text: widget.initialPriceMinor == null
          ? ''
          : Money.toEditableString(widget.initialPriceMinor!),
    );
    _quantityController = TextEditingController(text: '1');
    final others = widget.categories.where(
      (category) => category.name == 'Others',
    );
    _categoryId = others.isNotEmpty
        ? others.first.id
        : widget.categories.first.id;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.initialPriceMinor == null
                      ? 'Enter a price'
                      : 'Confirm scanned price',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Check the price, name and quantity before adding it to your cart.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _priceController,
                  autofocus: widget.initialPriceMinor == null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Actual unit price',
                    prefixText: '${widget.currencySymbol} ',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                PriceMemoryAutocompleteField(
                  controller: _nameController,
                  focusNode: _nameFocusNode,
                  categories: widget.categories,
                  currencySymbol: widget.currencySymbol,
                  searchPriceMemories: widget.searchPriceMemories,
                  labelText: 'Item name',
                  hintText: 'e.g. Rice, Milk, Cooking oil',
                  textCapitalization: TextCapitalization.words,
                  onSelected: _applyPriceMemory,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  key: ValueKey(_categoryId),
                  initialValue: _categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final category in widget.categories)
                      DropdownMenuItem<int>(
                        value: category.id,
                        child: Text(
                          '${category.icon}  ${category.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _categoryId = value);
                  },
                ),
                const SizedBox(height: 14),
                Text('Quantity', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Decrease quantity',
                      onPressed: _decrement,
                      icon: const Icon(Icons.remove),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 88,
                      child: TextField(
                        controller: _quantityController,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Increase quantity',
                      onPressed: _increment,
                      icon: const Icon(Icons.add),
                    ),
                    const Spacer(),
                    Text(
                      '× unit price',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Add to cart'),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _applyPriceMemory(PriceMemory memory) {
    setState(() {
      if (memory.categoryId != null &&
          widget.categories.any(
            (category) => category.id == memory.categoryId,
          )) {
        _categoryId = memory.categoryId!;
      }
      // A live OCR candidate takes priority over an old remembered price.
      // In the manual-entry flow, an empty price field is filled from memory.
      if (_priceController.text.trim().isEmpty) {
        _priceController.text = Money.toEditableString(memory.lastPrice);
      }
      _errorText = null;
    });
  }

  void _decrement() {
    final current = int.tryParse(_quantityController.text) ?? 1;
    if (current <= 1) return;
    setState(() => _quantityController.text = '${current - 1}');
  }

  void _increment() {
    final current = int.tryParse(_quantityController.text) ?? 1;
    if (current >= 9999) return;
    setState(() => _quantityController.text = '${current + 1}');
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Enter the item name.');
      return;
    }

    final quantity = int.tryParse(_quantityController.text.trim());
    if (quantity == null || quantity < 1 || quantity > 9999) {
      setState(() => _errorText = 'Quantity must be from 1 to 9,999.');
      return;
    }

    try {
      final price = Money.parseToMinorUnits(_priceController.text);
      Money.multiplyMinorUnits(price, quantity);
      Navigator.of(context).pop(
        ScannedItemDraft(
          name: name,
          categoryId: _categoryId,
          quantity: quantity,
          actualPriceMinor: price,
        ),
      );
    } on FormatException catch (error) {
      setState(() => _errorText = error.message);
    } on RangeError catch (error) {
      setState(() => _errorText = error.message.toString());
    } on ArgumentError catch (error) {
      setState(
        () => _errorText = error.message?.toString() ?? 'Check the quantity.',
      );
    }
  }
}
