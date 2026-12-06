import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../../domain/money.dart';
import 'price_memory_autocomplete_field.dart';

class ItemEditorValue {
  const ItemEditorValue({
    required this.name,
    required this.quantity,
    required this.categoryId,
    required this.priceMinor,
  });

  final String name;
  final int quantity;
  final int categoryId;
  final int? priceMinor;
}

Future<ItemEditorValue?> showItemEditorSheet(
  BuildContext context, {
  required List<Category> categories,
  Item? item,
  bool editingCartItem = false,
  String currencySymbol = '₱',
  required Future<List<PriceMemory>> Function(String query) searchPriceMemories,
}) {
  return showModalBottomSheet<ItemEditorValue>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ItemEditorSheet(
      categories: categories,
      item: item,
      editingCartItem: editingCartItem,
      currencySymbol: currencySymbol,
      searchPriceMemories: searchPriceMemories,
    ),
  );
}

class ItemEditorSheet extends StatefulWidget {
  const ItemEditorSheet({
    required this.categories,
    this.item,
    this.editingCartItem = false,
    this.currencySymbol = '₱',
    required this.searchPriceMemories,
    super.key,
  });

  final List<Category> categories;
  final Item? item;
  final bool editingCartItem;
  final String currencySymbol;
  final Future<List<PriceMemory>> Function(String query) searchPriceMemories;

  @override
  State<ItemEditorSheet> createState() => _ItemEditorSheetState();
}

class _ItemEditorSheetState extends State<ItemEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;
  late final TextEditingController _priceController;
  late final FocusNode _nameFocusNode;
  late int _categoryId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _nameController = TextEditingController(text: item?.name ?? '');
    _nameFocusNode = FocusNode();
    _quantityController = TextEditingController(
      text: (item?.quantity ?? 1).toString(),
    );
    final initialPrice = widget.editingCartItem
        ? item?.actualPrice
        : item?.plannedPrice;
    _priceController = TextEditingController(
      text: initialPrice == null ? '' : Money.toEditableString(initialPrice),
    );
    _categoryId = item?.categoryId ?? widget.categories.first.id;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.item != null;
    final priceLabel = widget.editingCartItem
        ? 'Actual unit price'
        : 'Estimated unit price';
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isEditing ? 'Edit item' : 'Add to shopping list',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              PriceMemoryAutocompleteField(
                controller: _nameController,
                focusNode: _nameFocusNode,
                categories: widget.categories,
                currencySymbol: widget.currencySymbol,
                searchPriceMemories: widget.searchPriceMemories,
                autofocus: !isEditing,
                labelText: 'Item name',
                hintText: 'e.g. Milk',
                onSelected: _applyPriceMemory,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(labelText: 'Quantity'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filledTonal(
                    tooltip: 'Decrease quantity',
                    onPressed: () => _changeQuantity(-1),
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Increase quantity',
                    onPressed: () => _changeQuantity(1),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                key: ValueKey(_categoryId),
                initialValue: _categoryId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: widget.categories
                    .map(
                      (category) => DropdownMenuItem<int>(
                        value: category.id,
                        child: Text(
                          '${category.icon}  ${category.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _categoryId = value);
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: priceLabel,
                  prefixText: '${widget.currencySymbol} ',
                  hintText: 'Optional',
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.check),
                  label: Text(isEditing ? 'Save changes' : 'Add item'),
                ),
              ),
            ],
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
      _priceController.text = Money.toEditableString(memory.lastPrice);
      _errorText = null;
    });
  }

  void _changeQuantity(int delta) {
    final current = int.tryParse(_quantityController.text) ?? 1;
    final next = (current + delta).clamp(1, 9999);
    _quantityController.value = TextEditingValue(
      text: next.toString(),
      selection: TextSelection.collapsed(offset: next.toString().length),
    );
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Enter an item name.');
      return;
    }
    final quantity = int.tryParse(_quantityController.text.trim());
    if (quantity == null || quantity < 1 || quantity > 9999) {
      setState(() => _errorText = 'Quantity must be between 1 and 9,999.');
      return;
    }

    int? priceMinor;
    if (_priceController.text.trim().isNotEmpty) {
      try {
        priceMinor = Money.parseToMinorUnits(_priceController.text);
        Money.multiplyMinorUnits(priceMinor, quantity);
      } on FormatException catch (error) {
        setState(() => _errorText = error.message);
        return;
      } on RangeError catch (error) {
        setState(() => _errorText = error.message.toString());
        return;
      }
    } else if (widget.editingCartItem) {
      setState(() => _errorText = 'Enter the actual price for this cart item.');
      return;
    }

    Navigator.pop(
      context,
      ItemEditorValue(
        name: name,
        quantity: quantity,
        categoryId: _categoryId,
        priceMinor: priceMinor,
      ),
    );
  }
}
