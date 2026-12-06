import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/app_backup_store.dart';
import '../../domain/app_backup.dart';

enum _BackupAction { restore, share, delete }

/// Manage complete, local backups of the Cart Buddy database.
///
/// This is deliberately separate from SavedExportsScreen, which manages the
/// existing single-trip `.cartbuddy.json` archive format.
class AppBackupManagerScreen extends StatefulWidget {
  const AppBackupManagerScreen({required this.store, super.key});

  final AppBackupStore store;

  @override
  State<AppBackupManagerScreen> createState() => _AppBackupManagerScreenState();
}

class _AppBackupManagerScreenState extends State<AppBackupManagerScreen> {
  List<SavedAppBackup> _backups = const [];
  Object? _loadError;
  bool _isLoading = true;
  bool _isWorking = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    if (_backups.isEmpty && !_isLoading) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final backups = await widget.store.listBackups();
      if (!mounted) return;
      setState(() {
        _backups = backups;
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
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & restore'),
        actions: [
          IconButton(
            tooltip: 'Refresh backups',
            onPressed: _isWorking ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading && _backups.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Card(
                    color: colors.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 34,
                            color: colors.onPrimaryContainer,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Keep your shopping data safe',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: colors.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'A full backup includes active and finished trips, items, categories, saved prices, and app preferences.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onPrimaryContainer),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isWorking ? null : _createBackup,
                              icon: const Icon(Icons.add_to_drive_outlined),
                              label: const Text('New backup'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _isWorking ? null : _restoreFromFile,
                              icon: const Icon(Icons.file_open_outlined),
                              label: const Text('Restore from a file'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.onPrimaryContainer,
                                side: BorderSide(
                                  color: colors.onPrimaryContainer.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Saved full backups',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        '${_backups.length}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loadError != null && _backups.isEmpty)
                    _EmptyState(
                      icon: Icons.error_outline,
                      message: 'Could not load saved backups.\n$_loadError',
                      actionLabel: 'Try again',
                      onAction: _refresh,
                    )
                  else if (_backups.isEmpty)
                    const _EmptyState(
                      icon: Icons.backup_outlined,
                      message:
                          'No full backups yet. Create one to protect your trips, categories, saved prices, and preferences.',
                    )
                  else
                    for (final backup in _backups) _buildBackupCard(backup),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Backups are stored privately on this device as JSON files. They are not encrypted. Anyone you share a backup file with may be able to read its contents. Keep a copy somewhere safe.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isWorking) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildBackupCard(SavedAppBackup backup) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
          child: Icon(
            Icons.backup_outlined,
            color: Theme.of(context).colorScheme.onSecondaryContainer,
          ),
        ),
        title: Text(
          backup.fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${_formatFileSize(backup.sizeInBytes)} · ${_formatDate(backup.modifiedAt)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: PopupMenuButton<_BackupAction>(
          tooltip: 'Manage ${backup.fileName}',
          enabled: !_isWorking,
          onSelected: (action) => _handleAction(action, backup),
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: _BackupAction.restore,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.settings_backup_restore_outlined),
                title: Text('Restore this backup'),
              ),
            ),
            PopupMenuItem(
              value: _BackupAction.share,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.share_outlined),
                title: Text('Share backup file'),
              ),
            ),
            PopupMenuItem(
              value: _BackupAction.delete,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.delete_outline),
                title: Text('Delete backup'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAction(
    _BackupAction action,
    SavedAppBackup backup,
  ) async {
    switch (action) {
      case _BackupAction.restore:
        await _restoreSavedBackup(backup);
        return;
      case _BackupAction.share:
        await _shareBackup(backup);
        return;
      case _BackupAction.delete:
        await _deleteBackup(backup);
        return;
    }
  }

  Future<void> _createBackup() async {
    final requestedName = await showDialog<String>(
      context: context,
      builder: (_) => _BackupNameDialog(initialName: _suggestedBackupName()),
    );
    if (requestedName == null || !mounted) return;

    await _runWorking(() async {
      final saved = await widget.store.saveBackup(requestedName: requestedName);
      await _refresh();
      _showMessage('Created ${saved.fileName}.');
    }, errorPrefix: 'Could not create backup');
  }

  Future<void> _restoreSavedBackup(SavedAppBackup backup) async {
    try {
      final contents = await widget.store.readBackup(backup.fileName);
      final decoded = AppBackup.decode(contents);
      if (!mounted) return;
      final confirmed = await _confirmRestore(decoded, backup.fileName);
      if (confirmed != true || !mounted) return;

      await _runWorking(() async {
        await widget.store.restoreBackupFile(backup.fileName, confirmed: true);
        _showMessage('Restored ${backup.fileName}.');
      }, errorPrefix: 'Could not restore backup');
    } catch (error) {
      _showMessage('Could not read backup: $error');
    }
  }

  Future<void> _restoreFromFile() async {
    try {
      final selectedFile = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Full app backup',
            extensions: ['json'],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      if (selectedFile == null || !mounted) return;

      final fileLength = await selectedFile.length();
      if (fileLength > maxAppBackupBytes) {
        throw const FormatException(
          'The selected backup is larger than 20 MB.',
        );
      }
      final bytes = await selectedFile.readAsBytes();
      if (bytes.length > maxAppBackupBytes) {
        throw const FormatException(
          'The selected backup is larger than 20 MB.',
        );
      }
      final contents = utf8.decode(bytes);
      final backup = AppBackup.decode(contents);
      if (!mounted) return;

      final confirmed = await _confirmRestore(backup, selectedFile.name);
      if (confirmed != true || !mounted) return;

      await _runWorking(() async {
        await widget.store.restoreBackupJson(contents, confirmed: true);
        _showMessage('Backup restored successfully.');
      }, errorPrefix: 'Could not restore backup');
    } catch (error) {
      _showMessage('Could not import backup: $error');
    }
  }

  Future<bool?> _confirmRestore(AppBackup backup, String fileName) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: const Text('Replace all app data?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Restore "$fileName"?'),
              const SizedBox(height: 12),
              Text(_backupSummary(backup)),
              const SizedBox(height: 12),
              const Text(
                'This replaces the current trips, items, categories, saved prices, and preferences on this device. It does not merge data. Your current data will be lost unless you create a backup first.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Restore and replace'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareBackup(SavedAppBackup backup) async {
    try {
      final renderObject = context.findRenderObject();
      final shareOrigin = renderObject is RenderBox && renderObject.hasSize
          ? renderObject.localToGlobal(Offset.zero) & renderObject.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(backup.path, mimeType: 'application/json')],
          title: 'Share ${backup.fileName}',
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (error) {
      _showMessage('Could not share backup: $error');
    }
  }

  Future<void> _deleteBackup(SavedAppBackup backup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete full backup?'),
        content: Text(
          '"${backup.fileName}" will be deleted from this device. This does not delete your current trips or app data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete backup'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _runWorking(() async {
      await widget.store.deleteBackup(backup.fileName);
      await _refresh();
      _showMessage('Deleted ${backup.fileName}.');
    }, errorPrefix: 'Could not delete backup');
  }

  Future<void> _runWorking(
    Future<void> Function() action, {
    required String errorPrefix,
  }) async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    try {
      await action();
    } catch (error) {
      _showMessage('$errorPrefix: $error');
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  static String _suggestedBackupName() {
    final now = DateTime.now();
    final date =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final time =
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}';
    return 'Family backup $date $time';
  }

  static String _backupSummary(AppBackup backup) =>
      '${backup.trips.length} trips · ${backup.items.length} items · '
      '${backup.categories.length} categories · '
      '${backup.priceMemories.length} saved prices';

  static String _formatDate(DateTime value) {
    final local = value.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  static String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

class _BackupNameDialog extends StatefulWidget {
  const _BackupNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_BackupNameDialog> createState() => _BackupNameDialogState();
}

class _BackupNameDialogState extends State<_BackupNameDialog> {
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

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.backup_outlined),
      title: const Text('Create full backup'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Choose a name for this backup.'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Backup name',
              hintText: 'Family backup',
              suffixText: '.json',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Only enter a name. ReoChi adds the full .cartbuddy-backup.json extension automatically.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Create backup')),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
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
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      child: Column(
        children: [
          Icon(icon, size: 42, color: colors.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
