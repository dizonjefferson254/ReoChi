import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../domain/budget_calculator.dart';
import '../../domain/money.dart';
import '../../providers.dart';

class BudgetHeader extends ConsumerWidget {
  const BudgetHeader({required this.trip, required this.items, super.key});

  final Trip trip;
  final List<Item> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencySymbol = ref.watch(currencySymbolProvider);
    final summary = calculateBudget(
      budgetMinor: trip.budget,
      lines: items.map(
        (item) => BudgetLine(
          quantity: item.quantity,
          inCart: item.inCart,
          actualPriceMinor: item.actualPrice,
          plannedPriceMinor: item.plannedPrice,
        ),
      ),
    );

    final colors = Theme.of(context).colorScheme;
    final progressColor = summary.isOverBudget
        ? colors.error
        : summary.isAtWarningLevel
        ? colors.tertiary
        : colors.primary;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 0,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    'TRIP BUDGET',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _editBudget(context, ref),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: Text(trip.budget == 0 ? 'Set budget' : 'Edit'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BudgetValue(
                  label: 'Budget',
                  value: Money.formatMinorUnits(
                    trip.budget,
                    symbol: currencySymbol,
                  ),
                ),
                _BudgetValue(
                  label: 'Spent',
                  value: Money.formatMinorUnits(
                    summary.spentMinor,
                    symbol: currencySymbol,
                  ),
                ),
                _BudgetValue(
                  label: 'Remaining',
                  value: Money.formatMinorUnits(
                    summary.remainingMinor,
                    symbol: currencySymbol,
                  ),
                  valueColor: summary.isOverBudget ? colors.error : null,
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Projected total',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        'Spent + estimates; unpriced items excluded',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      Money.formatMinorUnits(
                        summary.whatIfMinor,
                        symbol: currencySymbol,
                      ),
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color:
                            trip.budget > 0 && summary.whatIfMinor > trip.budget
                            ? colors.tertiary
                            : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                minHeight: 10,
                value: summary.progress,
                backgroundColor: colors.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            ),
            const SizedBox(height: 7),
            if (summary.isOverBudget)
              Text(
                'Over budget by ${Money.formatMinorUnits(summary.overByMinor, symbol: currencySymbol)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.error,
                  fontWeight: FontWeight.w800,
                ),
              )
            else if (summary.isAtWarningLevel)
              Text(
                'You have used ${(summary.progress * 100).round()}% of your budget',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.tertiary,
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              Text(
                trip.budget == 0
                    ? 'Set a budget to track your spending.'
                    : 'Keep an eye on your spending as you shop.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editBudget(BuildContext context, WidgetRef ref) async {
    // The dialog owns its controller and releases it when its route is removed.
    final amount = await showDialog<int>(
      context: context,
      builder: (_) => _BudgetEditorDialog(
        initialBudgetMinor: trip.budget,
        currencySymbol: ref.read(currencySymbolProvider),
      ),
    );

    if (amount == null || !context.mounted) return;

    try {
      await ref.read(repositoryProvider).updateBudget(trip.id, amount);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save budget: $error')));
    }
  }
}

class _BudgetEditorDialog extends StatefulWidget {
  const _BudgetEditorDialog({
    required this.initialBudgetMinor,
    required this.currencySymbol,
  });

  final int initialBudgetMinor;
  final String currencySymbol;

  @override
  State<_BudgetEditorDialog> createState() => _BudgetEditorDialogState();
}

class _BudgetEditorDialogState extends State<_BudgetEditorDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialBudgetMinor == 0
          ? ''
          : Money.toEditableString(widget.initialBudgetMinor),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    try {
      final amount = Money.parseToMinorUnits(_controller.text);
      Navigator.of(context).pop(amount);
    } on FormatException catch (error) {
      setState(() => _errorText = error.message);
    } catch (error) {
      setState(() => _errorText = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Trip budget'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter the total amount you want to spend.'),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'Budget amount',
                prefixText: '${widget.currencySymbol} ',
                errorText: _errorText,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save budget')),
      ],
    );
  }
}

class _BudgetValue extends StatelessWidget {
  const _BudgetValue({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
