import 'package:flutter/material.dart';

import '../../domain/money.dart';

class TripSetupValue {
  const TripSetupValue({required this.name, required this.budgetMinor});

  final String name;
  final int budgetMinor;
}

Future<TripSetupValue?> showTripSetupDialog(
  BuildContext context, {
  required String currencySymbol,
  String initialName = 'My grocery trip',
  int initialBudgetMinor = 0,
  String title = 'New trip',
}) {
  return showDialog<TripSetupValue>(
    context: context,
    builder: (_) => _TripSetupDialog(
      currencySymbol: currencySymbol,
      initialName: initialName,
      initialBudgetMinor: initialBudgetMinor,
      title: title,
    ),
  );
}

class _TripSetupDialog extends StatefulWidget {
  const _TripSetupDialog({
    required this.currencySymbol,
    required this.initialName,
    required this.initialBudgetMinor,
    required this.title,
  });

  final String currencySymbol;
  final String initialName;
  final int initialBudgetMinor;
  final String title;

  @override
  State<_TripSetupDialog> createState() => _TripSetupDialogState();
}

class _TripSetupDialogState extends State<_TripSetupDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _budgetController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _budgetController = TextEditingController(
      text: widget.initialBudgetMinor == 0
          ? ''
          : Money.toEditableString(widget.initialBudgetMinor),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Enter a trip name.');
      return;
    }
    if (name.length > 80) {
      setState(() => _errorText = 'Trip names must be 80 characters or fewer.');
      return;
    }

    var budget = 0;
    if (_budgetController.text.trim().isNotEmpty) {
      try {
        budget = Money.parseToMinorUnits(_budgetController.text);
      } on FormatException catch (error) {
        setState(() => _errorText = error.message);
        return;
      }
    }

    Navigator.of(context).pop(TripSetupValue(name: name, budgetMinor: budget));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Trip name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _budgetController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Budget (optional)',
                prefixText: '${widget.currencySymbol} ',
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Continue')),
      ],
    );
  }
}
