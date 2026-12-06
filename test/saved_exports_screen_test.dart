import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/trip_export_store.dart';
import 'package:cart_buddy/domain/trip_archive.dart';
import 'package:cart_buddy/ui/screens/saved_exports_screen.dart';

void main() {
  late _MemoryTripExportStore store;

  setUp(() async {
    store = _MemoryTripExportStore();
    await store.saveArchive(
      requestedName: 'sample trip',
      archiveJson: _sampleArchive().encode(),
    );
  });

  Future<void> pumpUi(WidgetTester tester) async {
    // The test store is in-memory. Advance a bounded number of frames instead
    // of pumpAndSettle so a perpetual loading indicator cannot cause a timeout.
    await tester.pump();
    // Complete route/menu transitions without waiting for an always-live
    // loading indicator or text-field caret timer to become idle.
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
  }

  testWidgets('lists a saved export and renames it inside the app', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: SavedExportsScreen(store: store, onImportArchive: (_) async {}),
      ),
    );
    await pumpUi(tester);

    expect(find.text('sample trip.cartbuddy.json'), findsOneWidget);
    expect(find.byTooltip('Share sample trip.cartbuddy.json'), findsOneWidget);

    await tester.tap(find.byTooltip('Manage sample trip.cartbuddy.json'));
    await pumpUi(tester);
    await tester.tap(find.text('Rename'));
    await pumpUi(tester);

    await tester.enterText(find.byType(TextField), 'renamed inside app');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'renamed inside app',
    );
    await tester.tap(find.text('Save name'));
    await pumpUi(tester);

    // Verify the mutation independently of the widget so a stale render
    // cannot disguise a failed store rename.
    final savedExports = await store.listExports();
    expect(savedExports, hasLength(1));
    expect(savedExports.single.fileName, 'renamed inside app.cartbuddy.json');

    // The list is state-driven; allow its setState rebuild to render.
    await tester.pump();
    expect(find.text('renamed inside app.cartbuddy.json'), findsOneWidget);
    expect(find.text('sample trip.cartbuddy.json'), findsNothing);

    // Explicitly unmount the ScaffoldMessenger so its SnackBar timer is
    // cancelled before the widget-test fake clock checks pending timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('passes a saved archive to the History import flow', (
    tester,
  ) async {
    var imported = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: SavedExportsScreen(
          store: store,
          onImportArchive: (contents) async {
            final archive = TripArchive.decode(contents);
            expect(archive.tripName, 'Saved trip sample');
            imported = true;
          },
        ),
      ),
    );
    await pumpUi(tester);

    await tester.tap(find.byTooltip('Manage sample trip.cartbuddy.json'));
    await pumpUi(tester);
    await tester.tap(find.text('Import into History'));
    await pumpUi(tester);

    expect(imported, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

/// A deterministic store for widget tests. File-system behavior is covered by
/// trip_export_store_test.dart; these tests focus on the screen's interaction.
class _MemoryTripExportStore extends TripExportStore {
  _MemoryTripExportStore()
    : super(documentsDirectoryProvider: () async => Directory.systemTemp);

  final Map<String, String> _archives = {};
  final DateTime _modifiedAt = DateTime.utc(2026, 12, 5, 12);

  @override
  Future<SavedTripExport> saveArchive({
    required String requestedName,
    required String archiveJson,
  }) async {
    final archive = TripArchive.decode(archiveJson);
    final fileName = TripExportStore.normalizeFileName(requestedName);
    if (_archives.containsKey(fileName)) {
      throw StateError('An export named "$fileName" already exists.');
    }
    _archives[fileName] = archive.encode();
    return _describe(fileName);
  }

  @override
  Future<List<SavedTripExport>> listExports() async {
    final result = _archives.keys.map(_describe).toList()
      ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return List.unmodifiable(result);
  }

  @override
  Future<String> readArchive(String fileName) async {
    final contents = _archives[fileName];
    if (contents == null) {
      throw FileSystemException('Saved export not found.');
    }
    TripArchive.decode(contents);
    return contents;
  }

  @override
  Future<SavedTripExport> renameExport({
    required String currentFileName,
    required String requestedName,
  }) async {
    final contents = _archives[currentFileName];
    if (contents == null) {
      throw FileSystemException('Saved export not found.');
    }
    final newFileName = TripExportStore.normalizeFileName(requestedName);
    if (newFileName != currentFileName && _archives.containsKey(newFileName)) {
      throw StateError('An export named "$newFileName" already exists.');
    }
    _archives.remove(currentFileName);
    _archives[newFileName] = contents;
    return _describe(newFileName);
  }

  @override
  Future<void> deleteExport(String fileName) async {
    _archives.remove(fileName);
  }

  SavedTripExport _describe(String fileName) {
    final contents = _archives[fileName]!;
    return SavedTripExport(
      fileName: fileName,
      path: 'memory://$fileName',
      sizeInBytes: utf8.encode(contents).length,
      modifiedAt: _modifiedAt,
    );
  }
}

TripArchive _sampleArchive() {
  final started = DateTime.utc(2026, 12, 5, 9);
  return TripArchive(
    tripName: 'Saved trip sample',
    budgetMinor: 150000,
    createdAt: started,
    finishedAt: started.add(const Duration(hours: 1)),
    currencySymbol: '₱',
    categories: const [
      TripArchiveCategory(
        name: 'Foods',
        icon: '🥬',
        sortOrder: 0,
        isDefault: true,
      ),
    ],
    items: [
      TripArchiveItem(
        name: 'Rice',
        categoryName: 'Foods',
        quantity: 1,
        plannedPriceMinor: 6500,
        actualPriceMinor: 6500,
        inCart: true,
        createdAt: started,
      ),
    ],
    exportedAt: started.add(const Duration(hours: 1, minutes: 1)),
  );
}
