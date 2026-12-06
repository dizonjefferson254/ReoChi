import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/trip_export_store.dart';

/// Opens a previously saved archive in the existing History import workflow.
typedef SavedExportImportCallback = Future<void> Function(String archiveJson);

class SavedExportsScreen extends StatefulWidget {
  const SavedExportsScreen({
    required this.store,
    required this.onImportArchive,
    super.key,
  });

  final TripExportStore store;
  final SavedExportImportCallback onImportArchive;

  @override
  State<SavedExportsScreen> createState() => _SavedExportsScreenState();
}

class _SavedExportsScreenState extends State<SavedExportsScreen> {
  List<SavedTripExport> _exports = const [];
  Object? _loadError;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Loads the current managed files into screen state.
  ///
  /// Keeping the list as state (rather than replacing a FutureBuilder future)
  /// makes rename/delete updates deterministic: the UI is updated only after
  /// the store has completed the corresponding filesystem mutation and list.
  Future<void> _refresh() async {
    if (!mounted) return;
    if (_exports.isEmpty && !_isLoading) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final exports = await widget.store.listExports();
      if (!mounted) return;
      setState(() {
        _exports = exports;
        _loadError = null;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved exports'),
        actions: [
          IconButton(
            tooltip: 'Refresh saved exports',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _exports.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null && _exports.isEmpty) {
      return _MessageState(
        icon: Icons.error_outline,
        message: 'Could not load saved exports.\n$_loadError',
        actionLabel: 'Try again',
        onAction: _refresh,
      );
    }

    if (_exports.isEmpty) {
      return const _MessageState(
        icon: Icons.folder_open_outlined,
        message:
            'No saved exports yet. Export a finished trip and choose “Save inside ReoChi”. Your files will appear here.',
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              '${_exports.length} saved ${_exports.length == 1 ? 'file' : 'files'} · Stored privately inside ReoChi',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final export in _exports) _buildExportCard(export),
        ],
      ),
    );
  }

  Widget _buildExportCard(SavedTripExport export) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
          child: Icon(
            Icons.data_object,
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
        ),
        title: Text(
          export.fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${_formatFileSize(export.sizeInBytes)} · ${_formatDate(export.modifiedAt)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Share ${export.fileName}',
              onPressed: () => _shareExport(export),
              icon: const Icon(Icons.share_outlined),
            ),
            PopupMenuButton<_SavedExportAction>(
              tooltip: 'Manage ${export.fileName}',
              onSelected: (action) => _handleAction(action, export),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _SavedExportAction.import,
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.file_download_outlined),
                    title: Text('Import into History'),
                  ),
                ),
                PopupMenuItem(
                  value: _SavedExportAction.rename,
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.drive_file_rename_outline),
                    title: Text('Rename'),
                  ),
                ),
                PopupMenuItem(
                  value: _SavedExportAction.delete,
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.delete_outline),
                    title: Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAction(
    _SavedExportAction action,
    SavedTripExport export,
  ) async {
    switch (action) {
      case _SavedExportAction.import:
        await _importExport(export);
        return;
      case _SavedExportAction.rename:
        await _renameExport(export);
        return;
      case _SavedExportAction.delete:
        await _deleteExport(export);
        return;
    }
  }

  Future<void> _shareExport(SavedTripExport export) async {
    try {
      final renderObject = context.findRenderObject();
      final shareOrigin = renderObject is RenderBox && renderObject.hasSize
          ? renderObject.localToGlobal(Offset.zero) & renderObject.size
          : null;

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(export.path, mimeType: 'application/json')],
          title: 'Share ${export.fileName}',
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (error) {
      _showMessage('Could not share export: $error');
    }
  }

  Future<void> _importExport(SavedTripExport export) async {
    try {
      final contents = await widget.store.readArchive(export.fileName);
      if (!mounted) return;
      await widget.onImportArchive(contents);
    } catch (error) {
      _showMessage('Could not open saved export: $error');
    }
  }

  Future<void> _renameExport(SavedTripExport export) async {
    // The dialog owns its controller so it stays alive through the route's
    // reverse transition and is disposed only when its TextField unmounts.
    final requestedName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameSavedExportDialog(
        initialName: TripExportStore.baseNameOf(export.fileName),
      ),
    );
    if (requestedName == null || !mounted) return;

    try {
      final renamed = await widget.store.renameExport(
        currentFileName: export.fileName,
        requestedName: requestedName,
      );
      await _refresh();
      _showMessage('Renamed to ${renamed.fileName}.');
    } catch (error) {
      _showMessage('Could not rename export: $error');
    }
  }

  Future<void> _deleteExport(SavedTripExport export) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete saved export?'),
        content: Text(
          '“${export.fileName}” will be deleted from this device. This does not delete a trip from History.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete file'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.store.deleteExport(export.fileName);
      await _refresh();
      _showMessage('Deleted ${export.fileName}.');
    } catch (error) {
      _showMessage('Could not delete export: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _RenameSavedExportDialog extends StatefulWidget {
  const _RenameSavedExportDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameSavedExportDialog> createState() =>
      _RenameSavedExportDialogState();
}

class _RenameSavedExportDialogState extends State<_RenameSavedExportDialog> {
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
      title: const Text('Rename saved export'),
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
        FilledButton(onPressed: _submit, child: const Text('Save name')),
      ],
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 14),
              Text(message, textAlign: TextAlign.center),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 14),
                OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum _SavedExportAction { import, rename, delete }

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kilobytes = bytes / 1024;
  if (kilobytes < 1024) return '${kilobytes.toStringAsFixed(1)} KB';
  return '${(kilobytes / 1024).toStringAsFixed(1)} MB';
}

String _formatDate(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '${date.month}/${date.day}/${date.year} · $hour:$minute $period';
}
