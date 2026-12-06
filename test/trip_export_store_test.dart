import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/data/trip_export_store.dart';
import 'package:cart_buddy/domain/trip_archive.dart';

void main() {
  late Directory documentsDirectory;
  late TripExportStore store;

  setUp(() async {
    documentsDirectory = await Directory.systemTemp.createTemp(
      'cart_buddy_exports_test_',
    );
    store = TripExportStore(
      documentsDirectoryProvider: () async => documentsDirectory,
    );
  });

  tearDown(() async {
    if (await documentsDirectory.exists()) {
      await documentsDirectory.delete(recursive: true);
    }
  });

  test('saves and lists a valid archive inside app-managed storage', () async {
    final archive = _sampleArchive();

    final saved = await store.saveArchive(
      requestedName: 'Weekly groceries',
      archiveJson: archive.encode(),
    );

    expect(saved.fileName, 'Weekly groceries.cartbuddy.json');
    expect(await File(saved.path).exists(), isTrue);

    final exports = await store.listExports();
    expect(exports, hasLength(1));
    expect(exports.single.fileName, saved.fileName);

    final restored = TripArchive.decode(
      await store.readArchive(saved.fileName),
    );
    expect(restored.tripName, 'Weekly groceries');
    expect(restored.items.single.plannedPriceMinor, 8950);
    expect(restored.items.single.actualPriceMinor, 9245);
  });

  test(
    'normalizes filename and prevents path characters escaping storage',
    () async {
      final saved = await store.saveArchive(
        requestedName: '../weekly/groceries:*?',
        archiveJson: _sampleArchive().encode(),
      );

      expect(saved.fileName, 'weekly_groceries___.cartbuddy.json');
      expect(File(saved.path).parent.path, contains('CartBuddyExports'));
    },
  );

  test('does not overwrite an existing saved export', () async {
    final archive = _sampleArchive();
    await store.saveArchive(
      requestedName: 'weekly',
      archiveJson: archive.encode(),
    );

    await expectLater(
      store.saveArchive(
        requestedName: 'weekly.cartbuddy.json',
        archiveJson: _sampleArchive(tripName: 'Different trip').encode(),
      ),
      throwsA(isA<StateError>()),
    );

    final saved = await store.readArchive('weekly.cartbuddy.json');
    expect(TripArchive.decode(saved).tripName, 'Weekly groceries');
    expect(await store.listExports(), hasLength(1));
  });

  test(
    'serializes simultaneous saves so the same filename is not overwritten',
    () async {
      Future<bool> attemptSave(String tripName) async {
        try {
          await store.saveArchive(
            requestedName: 'same name',
            archiveJson: _sampleArchive(tripName: tripName).encode(),
          );
          return true;
        } on StateError {
          return false;
        }
      }

      final results = await Future.wait([
        attemptSave('First trip'),
        attemptSave('Second trip'),
      ]);

      expect(results.where((saved) => saved), hasLength(1));
      expect(await store.listExports(), hasLength(1));
      final saved = await store.readArchive('same name.cartbuddy.json');
      expect([
        'First trip',
        'Second trip',
      ], contains(TripArchive.decode(saved).tripName));
    },
  );

  test(
    'renames a saved export without changing its archive contents',
    () async {
      final saved = await store.saveArchive(
        requestedName: 'original name',
        archiveJson: _sampleArchive().encode(),
      );

      final renamed = await store.renameExport(
        currentFileName: saved.fileName,
        requestedName: 'Family share copy',
      );

      expect(renamed.fileName, 'Family share copy.cartbuddy.json');
      expect(await File(saved.path).exists(), isFalse);
      expect(await File(renamed.path).exists(), isTrue);
      expect(
        TripArchive.decode(
          await store.readArchive(renamed.fileName),
        ).items.single.actualPriceMinor,
        9245,
      );
    },
  );

  test('refuses to rename over another export', () async {
    final first = await store.saveArchive(
      requestedName: 'first',
      archiveJson: _sampleArchive().encode(),
    );
    await store.saveArchive(
      requestedName: 'second',
      archiveJson: _sampleArchive(tripName: 'Second trip').encode(),
    );

    await expectLater(
      store.renameExport(
        currentFileName: first.fileName,
        requestedName: 'second',
      ),
      throwsA(isA<StateError>()),
    );
    expect(await File(first.path).exists(), isTrue);
    expect(await store.listExports(), hasLength(2));
  });

  test('deletes only the selected saved export', () async {
    final first = await store.saveArchive(
      requestedName: 'first',
      archiveJson: _sampleArchive().encode(),
    );
    final second = await store.saveArchive(
      requestedName: 'second',
      archiveJson: _sampleArchive(tripName: 'Second trip').encode(),
    );

    await store.deleteExport(first.fileName);

    expect(await File(first.path).exists(), isFalse);
    expect(await File(second.path).exists(), isTrue);
    expect((await store.listExports()).map((e) => e.fileName), [
      second.fileName,
    ]);
  });

  test('rejects invalid JSON before creating a saved file', () async {
    await expectLater(
      store.saveArchive(
        requestedName: 'bad archive',
        archiveJson: '{not valid json',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(await store.listExports(), isEmpty);
  });

  test(
    'rejects path traversal when reading or deleting a saved export',
    () async {
      await expectLater(
        store.readArchive('../outside.cartbuddy.json'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        store.deleteExport('../outside.cartbuddy.json'),
        throwsA(isA<FormatException>()),
      );
    },
  );
}

TripArchive _sampleArchive({String tripName = 'Weekly groceries'}) {
  final started = DateTime.utc(2026, 12, 5, 9);
  return TripArchive(
    tripName: tripName,
    budgetMinor: 300000,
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
        name: 'Milk',
        categoryName: 'Foods',
        quantity: 2,
        plannedPriceMinor: 8950,
        actualPriceMinor: 9245,
        inCart: true,
        createdAt: started,
      ),
    ],
    exportedAt: started.add(const Duration(hours: 1, minutes: 1)),
  );
}
