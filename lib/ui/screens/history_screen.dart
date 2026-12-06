import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database.dart';
import '../../data/trip_export_store.dart';
import '../../domain/money.dart';
import '../../domain/trip_summary.dart';
import '../../domain/trip_archive.dart';
import '../../providers.dart';
import 'saved_exports_screen.dart';
import '../widgets/trip_export_name_dialog.dart';

final TripExportStore _tripExportStore = TripExportStore();

class TripHistoryScreen extends ConsumerWidget {
  const TripHistoryScreen({
    required this.onNewTrip,
    required this.onReuseTrip,
    super.key,
  });

  final VoidCallback onNewTrip;
  final ValueChanged<Trip> onReuseTrip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tripsAsync = ref.watch(finishedTripsProvider);
    final currencySymbol = ref.watch(currencySymbolProvider);

    return tripsAsync.when(
      data: (trips) {
        if (trips.isEmpty) {
          return LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight > 40
                      ? constraints.maxHeight - 40
                      : 0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.history_toggle_off,
                          size: 64,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No finished trips yet',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'When you finish a grocery trip, its budget, spending and item list will appear here. You can reuse a finished list for your next shop.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: onNewTrip,
                              icon: const Icon(Icons.add),
                              label: const Text('Start a new trip'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _importTrip(context, ref),
                              icon: const Icon(Icons.file_open_outlined),
                              label: const Text('Import trip'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _openSavedExports(context, ref),
                              icon: const Icon(Icons.folder_copy_outlined),
                              label: const Text('Saved exports'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  '${trips.length} finished ${trips.length == 1 ? 'trip' : 'trips'}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openSavedExports(context, ref),
                      icon: const Icon(Icons.folder_copy_outlined, size: 18),
                      label: const Text('Saved exports'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _importTrip(context, ref),
                      icon: const Icon(Icons.file_open_outlined, size: 18),
                      label: const Text('Import'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: onNewTrip,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('New trip'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final trip in trips)
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.secondaryContainer,
                    child: Icon(
                      Icons.shopping_bag_outlined,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                  ),
                  title: Text(
                    trip.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${_formatDate(trip.finishedAt ?? trip.createdAt)}\n'
                      '${trip.finishedItemCount ?? 0} items · Budget ${Money.formatMinorUnits(trip.budget, symbol: currencySymbol)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  trailing: SizedBox(
                    width: 142,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  Money.formatMinorUnits(
                                    trip.finishedSpent ?? 0,
                                    symbol: currencySymbol,
                                  ),
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w900),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Spent',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete this finished trip',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              _confirmDeleteTrip(context, ref, trip),
                          icon: Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                  onTap: () => _openTripDetails(context, ref, trip),
                ),
              ),
          ],
        );
      },
      loading: () => const Center(child: Text('Loading trip history…')),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load trip history: $error',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Future<void> _importTrip(BuildContext context, WidgetRef ref) async {
    try {
      final selectedFile = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'ReoChi trip archive',
            extensions: ['json'],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      if (selectedFile == null || !context.mounted) return;

      final fileLength = await selectedFile.length();
      if (fileLength > maxTripArchiveBytes) {
        throw const FormatException('The selected file is larger than 5 MB.');
      }
      final fileBytes = await selectedFile.readAsBytes();
      if (fileBytes.length > maxTripArchiveBytes) {
        throw const FormatException('The selected file is larger than 5 MB.');
      }
      await _importTripContents(context, ref, utf8.decode(fileBytes));
    } on FormatException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not import trip: ${error.message}')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not import trip: $error')));
    }
  }

  Future<void> _importTripContents(
    BuildContext context,
    WidgetRef ref,
    String archiveJson,
  ) async {
    try {
      final archive = TripArchive.decode(archiveJson);
      if (!context.mounted) return;

      final repository = ref.read(repositoryProvider);
      final possibleDuplicate = await repository.hasMatchingFinishedTrip(
        archive,
      );
      if (!context.mounted) return;

      final currentCurrency = ref.read(currencySymbolProvider);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.file_download_outlined),
          title: const Text('Import completed trip?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“${archive.tripName}” will be added to History as a new finished trip.',
                ),
                const SizedBox(height: 10),
                Text('Items: ${archive.items.length}'),
                Text(
                  'Budget: ${Money.formatMinorUnits(archive.budgetMinor, symbol: archive.currencySymbol)}',
                ),
                Text('Finished: ${_formatDate(archive.finishedAt)}'),
                const SizedBox(height: 10),
                const Text(
                  'Your current trip and existing history will not be replaced.',
                ),
                if (possibleDuplicate) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Possible duplicate: an identical trip already exists in History. You can still import another copy if this is intentional.',
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (archive.currencySymbol != currentCurrency) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Currency notice: this file uses ${archive.currencySymbol}, but ReoChi currently displays $currentCurrency. No currency conversion is performed; imported numbers will be shown using the app’s current currency setting.',
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.file_download_outlined),
              label: Text(
                possibleDuplicate ? 'Import another copy' : 'Import trip',
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;

      await repository.importFinishedTrip(archive);
      if (!context.mounted) return;
      ref.invalidate(finishedTripsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported “${archive.tripName}” into History.')),
      );
    } on FormatException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not import trip: ${error.message}')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not import trip: $error')));
    }
  }

  void _openSavedExports(BuildContext context, WidgetRef ref) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SavedExportsScreen(
          store: _tripExportStore,
          onImportArchive: (archiveJson) =>
              _importTripContents(context, ref, archiveJson),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteTrip(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete finished trip?'),
        content: Text(
          '“${trip.name}” and its saved grocery items will be permanently deleted. '
          'Other trips will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete trip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(repositoryProvider).deleteFinishedTrip(trip.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Deleted “${trip.name}”.')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete trip: $error')));
    }
  }

  Future<void> _openTripDetails(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    final shouldReuse = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => _TripHistoryDetailSheet(
        trip: trip,
        onReuse: () => Navigator.of(sheetContext).pop(true),
        // The detail sheet is a separate widget; give it a callback so it
        // can navigate through the parent History screen safely.
        onOpenSavedExports: () => _openSavedExports(context, ref),
      ),
    );
    if (shouldReuse == true && context.mounted) onReuseTrip(trip);
  }
}

class _TripHistoryDetailSheet extends ConsumerWidget {
  const _TripHistoryDetailSheet({
    required this.trip,
    required this.onReuse,
    required this.onOpenSavedExports,
  });

  final Trip trip;
  final VoidCallback onReuse;
  final VoidCallback onOpenSavedExports;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(itemsProvider(trip.id));
    final categoriesAsync = ref.watch(categoriesProvider);
    final symbol = ref.watch(currencySymbolProvider);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.84,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    trip.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: itemsAsync.when(
              data: (items) => categoriesAsync.when(
                data: (categories) {
                  final summary = calculateTripSummary(
                    items.map(
                      (item) => TripSummaryLine(
                        quantity: item.quantity,
                        inCart: item.inCart,
                        actualPriceMinor: item.actualPrice,
                      ),
                    ),
                  );
                  final spent = trip.finishedSpent ?? summary.spentMinor;
                  final totalCount =
                      trip.finishedItemCount ?? summary.totalQuantity;
                  final purchasedCount =
                      trip.finishedCartItemCount ?? summary.cartQuantity;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SummaryLine(
                                label: 'Finished',
                                value: _formatDate(
                                  trip.finishedAt ?? trip.createdAt,
                                ),
                              ),
                              _SummaryLine(
                                label: 'Budget',
                                value: Money.formatMinorUnits(
                                  trip.budget,
                                  symbol: symbol,
                                ),
                              ),
                              _SummaryLine(
                                label: 'Spent',
                                value: Money.formatMinorUnits(
                                  spent,
                                  symbol: symbol,
                                ),
                              ),
                              _SummaryLine(
                                label: 'Items',
                                value: '$totalCount',
                              ),
                              _SummaryLine(
                                label: 'Purchased',
                                value: '$purchasedCount',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Items in this trip',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('This trip did not contain any items.'),
                        ),
                      for (final item in items)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          leading: Icon(
                            item.inCart
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                          ),
                          title: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${_categoryName(categories, item.categoryId)} · Qty ${item.quantity} · ${item.inCart ? 'In cart' : 'Not purchased'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: SizedBox(
                            width: 100,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                Money.formatMinorUnits(
                                  Money.multiplyMinorUnits(
                                    item.inCart
                                        ? (item.actualPrice ?? 0)
                                        : (item.plannedPrice ?? 0),
                                    item.quantity,
                                  ),
                                  symbol: symbol,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
                loading: () => const Center(child: Text('Loading categories…')),
                error: (error, stack) =>
                    Center(child: Text('Could not load categories: $error')),
              ),
              loading: () => const Center(child: Text('Loading trip items…')),
              error: (error, stack) =>
                  Center(child: Text('Could not load trip items: $error')),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: () => _exportTrip(context, ref, trip),
                        icon: const Icon(Icons.ios_share),
                        label: const Text('Export file'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: onReuse,
                        icon: const Icon(Icons.copy_all),
                        label: const Text('Reuse list'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportTrip(
    BuildContext context,
    WidgetRef ref,
    Trip trip,
  ) async {
    try {
      final currency = ref.read(currencySymbolProvider);
      final archive = await ref
          .read(repositoryProvider)
          .exportFinishedTrip(trip.id, currencySymbol: currency);
      if (!context.mounted) return;

      final action = await showModalBottomSheet<_TripExportAction>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Export ${trip.name}',
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.save_outlined),
                  title: const Text('Save inside ReoChi'),
                  subtitle: const Text(
                    'Keep the JSON file in Saved exports. Rename, share or import it later without leaving the app.',
                  ),
                  onTap: () => Navigator.of(
                    sheetContext,
                  ).pop(_TripExportAction.saveInsideApp),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.ios_share),
                  title: const Text('Share file now'),
                  subtitle: const Text(
                    'Send the JSON file directly using Messenger or another app.',
                  ),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(_TripExportAction.share),
                ),
              ],
            ),
          ),
        ),
      );
      if (action == null || !context.mounted) return;

      final archiveJson = archive.encode();
      final fileName = _tripArchiveFileName(
        trip.name,
        trip.finishedAt ?? trip.createdAt,
      );

      if (action == _TripExportAction.saveInsideApp) {
        final requestedName = await _promptExportName(
          context,
          TripExportStore.baseNameOf(fileName),
        );
        if (requestedName == null || !context.mounted) return;

        final savedExport = await _tripExportStore.saveArchive(
          requestedName: requestedName,
          archiveJson: archiveJson,
        );
        if (!context.mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved ${savedExport.fileName} inside ReoChi.'),
            action: SnackBarAction(
              label: 'View',
              onPressed: onOpenSavedExports,
            ),
          ),
        );
        return;
      }

      final archiveBytes = Uint8List.fromList(utf8.encode(archiveJson));
      final file = XFile.fromData(archiveBytes, mimeType: 'application/json');
      final renderObject = context.findRenderObject();
      final shareOrigin = renderObject is RenderBox && renderObject.hasSize
          ? renderObject.localToGlobal(Offset.zero) & renderObject.size
          : null;

      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          fileNameOverrides: [fileName],
          title: 'Export ${trip.name}',
          text: archive.toReadableText(),
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not export trip: $error')));
    }
  }

  Future<String?> _promptExportName(
    BuildContext context,
    String suggestedName,
  ) {
    return showDialog<String>(
      context: context,
      builder: (_) => TripExportNameDialog(initialName: suggestedName),
    );
  }

  String _categoryName(List<Category> categories, int id) {
    for (final category in categories) {
      if (category.id == id) return '${category.icon} ${category.name}';
    }
    return 'Others';
  }
}

enum _TripExportAction { saveInsideApp, share }

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '${date.month}/${date.day}/${date.year} · $hour:$minute $period';
}

String _tripArchiveFileName(String tripName, DateTime date) {
  final slug = tripName
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final safeSlug = slug.isEmpty ? 'trip' : slug;
  final dateStamp =
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
  return 'cart_buddy_${safeSlug}_$dateStamp.cartbuddy.json';
}
