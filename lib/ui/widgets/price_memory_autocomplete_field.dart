import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../../domain/money.dart';
import '../../domain/price_memory.dart';

class PriceMemoryAutocompleteField extends StatelessWidget {
  const PriceMemoryAutocompleteField({
    required this.controller,
    required this.focusNode,
    required this.categories,
    required this.currencySymbol,
    required this.searchPriceMemories,
    required this.onSelected,
    this.labelText = 'Item name',
    this.hintText = 'e.g. Milk',
    this.helperText =
        'Tap a previous item to reuse its last price and category.',
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.sentences,
    this.textInputAction = TextInputAction.next,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final List<Category> categories;
  final String currencySymbol;
  final Future<List<PriceMemory>> Function(String query) searchPriceMemories;
  final ValueChanged<PriceMemory> onSelected;
  final String labelText;
  final String hintText;
  final String helperText;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<PriceMemory>(
      textEditingController: controller,
      focusNode: focusNode,
      displayStringForOption: (memory) =>
          displayPriceMemoryName(memory.normalizedName),
      optionsBuilder: (value) {
        final query = value.text.trim();
        if (query.length < 2) return const <PriceMemory>[];
        return searchPriceMemories(query);
      },
      onSelected: onSelected,
      fieldViewBuilder: (context, textController, fieldFocusNode, onSubmitted) {
        return TextField(
          controller: textController,
          focusNode: fieldFocusNode,
          autofocus: autofocus,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          onSubmitted: (_) => onSubmitted(),
          decoration: InputDecoration(
            labelText: labelText,
            hintText: hintText,
            helperText: helperText,
          ),
        );
      },
      optionsViewBuilder: (context, selectOption, options) {
        final matches = options.toList(growable: false);
        final optionWidth = (MediaQuery.sizeOf(context).width - 40)
            .clamp(280.0, 480.0)
            .toDouble();
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: optionWidth,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: matches.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final memory = matches[index];
                    final category = _categoryFor(memory.categoryId);
                    final categoryLabel = category == null
                        ? 'No saved category'
                        : '${category.icon} ${category.name}';
                    return ListTile(
                      dense: true,
                      title: Text(
                        displayPriceMemoryName(memory.normalizedName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '$categoryLabel  •  Last price: '
                        '${Money.formatMinorUnits(memory.lastPrice, symbol: currencySymbol)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => selectOption(memory),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Category? _categoryFor(int? categoryId) {
    if (categoryId == null) return null;
    for (final category in categories) {
      if (category.id == categoryId) return category;
    }
    return null;
  }
}
