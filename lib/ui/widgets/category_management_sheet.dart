import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../providers.dart';

Future<void> showCategoryManagementSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const CategoryManagementSheet(),
  );
}

class CategoryManagementSheet extends ConsumerWidget {
  const CategoryManagementSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sheetHeight = math.min(constraints.maxHeight * 0.86, 620.0);
          return SizedBox(
            height: sheetHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Categories',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Drag to reorder. Deleting a category moves its items to Others.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () => _addCategory(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Add category'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: categoriesAsync.when(
                      data: (categories) => ReorderableListView.builder(
                        itemCount: categories.length,
                        onReorderItem: (oldIndex, newIndex) async {
                          final reordered = [...categories];
                          final moved = reordered.removeAt(oldIndex);
                          reordered.insert(newIndex, moved);
                          await ref
                              .read(repositoryProvider)
                              .reorderCategories(
                                reordered
                                    .map((category) => category.id)
                                    .toList(),
                              );
                        },
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final protected = category.name == 'Others';
                          return ListTile(
                            key: ValueKey(category.id),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            minLeadingWidth: 32,
                            horizontalTitleGap: 8,
                            leading: SizedBox(
                              width: 28,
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
                            ),
                            subtitle: category.isDefault
                                ? const Text(
                                    'Default category',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : null,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  constraints: const BoxConstraints.tightFor(
                                    width: 48,
                                    height: 48,
                                  ),
                                  padding: EdgeInsets.zero,
                                  tooltip: 'Rename ${category.name}',
                                  onPressed: protected
                                      ? null
                                      : () => _renameCategory(
                                          context,
                                          ref,
                                          category,
                                        ),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  constraints: const BoxConstraints.tightFor(
                                    width: 48,
                                    height: 48,
                                  ),
                                  padding: EdgeInsets.zero,
                                  tooltip: 'Delete ${category.name}',
                                  onPressed: protected
                                      ? null
                                      : () => _deleteCategory(
                                          context,
                                          ref,
                                          category,
                                        ),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                                const SizedBox(
                                  width: 28,
                                  child: Icon(Icons.drag_handle),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      loading: () =>
                          const Center(child: Text('Loading categories…')),
                      error: (error, stack) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Could not load categories: $error',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addCategory(BuildContext context, WidgetRef ref) async {
    final name = await _askForName(context, title: 'New category');
    if (name == null || name.trim().isEmpty) return;
    try {
      await ref.read(repositoryProvider).addCategory(name.trim());
    } catch (error) {
      if (context.mounted) _showError(context, error);
    }
  }

  Future<void> _renameCategory(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) async {
    final name = await _askForName(
      context,
      title: 'Rename category',
      initialValue: category.name,
    );
    if (name == null || name.trim().isEmpty) return;
    try {
      await ref
          .read(repositoryProvider)
          .renameCategory(category.id, name.trim());
    } catch (error) {
      if (context.mounted) _showError(context, error);
    }
  }

  Future<void> _deleteCategory(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text('Delete ${category.name}?'),
        content: const Text('Items in this category will be moved to Others.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(repositoryProvider).deleteCategory(category.id);
    } catch (error) {
      if (context.mounted) _showError(context, error);
    }
  }

  Future<String?> _askForName(
    BuildContext context, {
    required String title,
    String initialValue = '',
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _CategoryNameDialog(title: title, initialValue: initialValue),
    );
  }

  void _showError(BuildContext context, Object error) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error.toString())));
  }
}

class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({required this.title, required this.initialValue});

  final String title;
  final String initialValue;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        maxLength: 40,
        onSubmitted: (_) => Navigator.pop(context, _controller.text),
        decoration: const InputDecoration(labelText: 'Category name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
