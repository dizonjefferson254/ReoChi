import 'package:flutter/material.dart';

import '../../data/database.dart';

typedef BulkItemSelectionBuilder =
    Widget Function(
      BuildContext context,
      bool selectionMode,
      Set<int> selectedIds,
      ValueChanged<int> onToggleSelection,
    );

class BulkItemSelection extends StatefulWidget {
  const BulkItemSelection({
    required this.items,
    required this.onDeleteSelected,
    required this.builder,
    super.key,
  });

  final List<Item> items;
  final Future<void> Function(List<int> itemIds) onDeleteSelected;
  final BulkItemSelectionBuilder builder;

  @override
  State<BulkItemSelection> createState() => _BulkItemSelectionState();
}

class _BulkItemSelectionState extends State<BulkItemSelection> {
  final Set<int> _selectedIds = <int>{};
  bool _selectionMode = false;

  @override
  void didUpdateWidget(covariant BulkItemSelection oldWidget) {
    super.didUpdateWidget(oldWidget);

    final availableIds = widget.items.map((item) => item.id).toSet();
    _selectedIds.removeWhere((id) => !availableIds.contains(id));

    if (widget.items.isEmpty) {
      _selectedIds.clear();
      _selectionMode = false;
    }
  }

  void _enterSelectionMode() {
    setState(() {
      _selectionMode = true;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(int itemId) {
    setState(() {
      _selectionMode = true;

      if (!_selectedIds.add(itemId)) {
        _selectedIds.remove(itemId);
      }
    });
  }

  void _toggleAll() {
    setState(() {
      final allSelected =
          widget.items.isNotEmpty && _selectedIds.length == widget.items.length;

      if (allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(widget.items.map((item) => item.id));
      }
    });
  }

  void _cancelSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _deleteSelected() async {
    final selectedItems = widget.items
        .where((item) => _selectedIds.contains(item.id))
        .map((item) => item.id)
        .toList(growable: false);

    if (selectedItems.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${selectedItems.length} selected items?'),
        content: const Text(
          'These items will be permanently removed from this trip. '
          'Your saved price insights and price memories will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await widget.onDeleteSelected(selectedItems);

      if (!mounted) return;

      setState(() {
        _selectionMode = false;
        _selectedIds.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deleted ${selectedItems.length} '
            '${selectedItems.length == 1 ? 'item' : 'items'}',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete selected items: $error')),
      );
    }
  }

  Widget _buildToolbar(BuildContext context) {
    if (!_selectionMode) {
      return Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _enterSelectionMode,
          icon: const Icon(Icons.checklist),
          label: const Text('Select'),
        ),
      );
    }

    final allSelected =
        widget.items.isNotEmpty && _selectedIds.length == widget.items.length;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Text(
            '${_selectedIds.length} selected',
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(
          onPressed: widget.items.isEmpty ? null : _toggleAll,
          child: Text(allSelected ? 'Deselect all' : 'Select all'),
        ),
        TextButton.icon(
          onPressed: _selectedIds.isEmpty ? null : _deleteSelected,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete selected'),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
        ),
        TextButton(onPressed: _cancelSelection, child: const Text('Cancel')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: _buildToolbar(context),
        ),
        Expanded(
          child: widget.builder(
            context,
            _selectionMode,
            Set<int>.unmodifiable(_selectedIds),
            _toggleSelection,
          ),
        ),
      ],
    );
  }
}
