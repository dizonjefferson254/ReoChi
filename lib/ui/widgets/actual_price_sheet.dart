import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../../domain/money.dart';

Future<int?> showActualPriceSheet(
  BuildContext context,
  Item item, {
  String currencySymbol = '₱',
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) =>
        ActualPriceSheet(item: item, currencySymbol: currencySymbol),
  );
}

class ActualPriceSheet extends StatefulWidget {
  const ActualPriceSheet({
    required this.item,
    required this.currencySymbol,
    super.key,
  });

  final Item item;
  final String currencySymbol;

  @override
  State<ActualPriceSheet> createState() => _ActualPriceSheetState();
}

class _ActualPriceSheetState extends State<ActualPriceSheet> {
  late final TextEditingController _priceController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final initial = widget.item.plannedPrice ?? widget.item.actualPrice;
    _priceController = TextEditingController(
      text: initial == null ? '' : Money.toEditableString(initial),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add ${widget.item.name} to cart',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the actual price for one item. Quantity: ${widget.item.quantity}',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _priceController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onSubmitted: (_) => _confirm(),
                decoration: InputDecoration(
                  labelText: 'Actual unit price',
                  prefixText: '${widget.currencySymbol} ',
                  errorText: _errorText,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: _confirm,
                  icon: const Icon(Icons.shopping_cart_checkout),
                  label: const Text('Add to cart'),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirm() {
    try {
      final amount = Money.parseToMinorUnits(_priceController.text);
      Money.multiplyMinorUnits(amount, widget.item.quantity);
      Navigator.pop(context, amount);
    } on FormatException catch (error) {
      setState(() => _errorText = error.message);
    } on RangeError catch (error) {
      setState(() => _errorText = error.message.toString());
    }
  }
}
