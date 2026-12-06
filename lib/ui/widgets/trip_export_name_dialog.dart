import 'package:flutter/material.dart';

/// Dialog for naming a trip archive saved inside ReoChi.
///
/// The dialog owns its controller so the controller remains alive until the
/// route's reverse transition has finished and the TextField is unmounted.
class TripExportNameDialog extends StatefulWidget {
  const TripExportNameDialog({required this.initialName, super.key});

  final String initialName;

  @override
  State<TripExportNameDialog> createState() => _TripExportNameDialogState();
}

class _TripExportNameDialogState extends State<TripExportNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save export inside ReoChi'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 80,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Filename',
          helperText: '.cartbuddy.json will be added automatically',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Save inside app'),
        ),
      ],
    );
  }
}
