import 'package:cart_buddy/data/app_backup_store.dart';
import 'package:cart_buddy/data/database.dart';
import 'package:cart_buddy/domain/app_backup.dart';
import 'package:cart_buddy/ui/screens/app_backup_manager_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late _MemoryAppBackupStore store;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    store = _MemoryAppBackupStore(database);
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpManager(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AppBackupManagerScreen(store: store)),
    );
    await _pumpUntilFound(tester, find.text('Keep your shopping data safe'));
  }

  testWidgets('creates and lists a named full backup', (tester) async {
    await pumpManager(tester);

    await tester.tap(find.text('New backup'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Saturday snapshot');
    await tester.tap(find.text('Create backup'));

    const expectedName = 'Saturday snapshot.cartbuddy-backup.json';
    await _pumpUntilFound(tester, find.text(expectedName));

    expect(find.text(expectedName), findsOneWidget);
    expect(store.savedBackups, hasLength(1));
    expect(store.savedBackups.single.fileName, expectedName);
  });

  testWidgets('restore asks for confirmation and cancel does not restore', (
    tester,
  ) async {
    final saved = await store.saveBackup(requestedName: 'Before changes');
    await pumpManager(tester);

    await tester.tap(find.byTooltip('Manage ${saved.fileName}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore this backup'));
    await _pumpUntilFound(tester, find.text('Replace all app data?'));

    expect(find.text('Restore and replace'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(store.restoreCount, 0);
  });

  testWidgets('confirmed restore calls the store after confirmation', (
    tester,
  ) async {
    final saved = await store.saveBackup(requestedName: 'Restore point');
    await pumpManager(tester);

    await tester.tap(find.byTooltip('Manage ${saved.fileName}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore this backup'));
    await _pumpUntilFound(tester, find.text('Replace all app data?'));
    await tester.tap(find.text('Restore and replace'));

    await _pumpUntilFound(tester, find.text('Restored ${saved.fileName}.'));
    expect(store.restoreCount, 1);
  });

  testWidgets('deletes only the selected saved backup', (tester) async {
    final saved = await store.saveBackup(requestedName: 'Disposable backup');
    await pumpManager(tester);

    await tester.tap(find.byTooltip('Manage ${saved.fileName}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete backup').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete backup').last);

    await _pumpUntilFound(tester, find.text('Deleted ${saved.fileName}.'));
    expect(store.savedBackups, isEmpty);
  });
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  // Uses Flutter's fake clock only. No real filesystem waits or runAsync loop.
  for (var frame = 0; frame < 30; frame++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('Widget did not appear after 30 test frames: $finder');
}

class _MemoryAppBackupStore extends AppBackupStore {
  _MemoryAppBackupStore(super.database);

  final Map<String, SavedAppBackup> _saved = {};
  final Map<String, String> _contents = {};
  int restoreCount = 0;

  List<SavedAppBackup> get savedBackups =>
      _saved.values.toList(growable: false);

  AppBackup _sampleBackup() => AppBackup(
    exportedAt: DateTime.utc(2026, 12, 6),
    trips: const [],
    categories: const [
      BackupCategory(
        id: 1,
        name: 'Foods',
        icon: 'restaurant',
        sortOrder: 0,
        isDefault: true,
      ),
    ],
    items: const [],
    priceMemories: const [],
    priceHistory: const [],
    settings: const BackupSettings(
      id: 1,
      currencySymbol: '₱',
      themeMode: 'system',
    ),
  );

  @override
  Future<List<SavedAppBackup>> listBackups() async => savedBackups;

  @override
  Future<SavedAppBackup> saveBackup({required String requestedName}) async {
    final fileName = AppBackupStore.normalizeFileName(requestedName);
    if (_saved.containsKey(fileName)) {
      throw StateError('A backup named "$fileName" already exists.');
    }
    final contents = _sampleBackup().encode();
    final saved = SavedAppBackup(
      fileName: fileName,
      path: 'memory:///$fileName',
      sizeInBytes: contents.length,
      modifiedAt: DateTime.utc(2026, 12, 6),
    );
    _contents[fileName] = contents;
    _saved[fileName] = saved;
    return saved;
  }

  @override
  Future<String> readBackup(String fileName) async {
    final contents = _contents[fileName];
    if (contents == null) throw StateError('Backup not found.');
    return contents;
  }

  @override
  Future<void> restoreBackupFile(
    String fileName, {
    required bool confirmed,
  }) async {
    if (!confirmed) throw StateError('Confirmation required.');
    AppBackup.decode(await readBackup(fileName));
    restoreCount++;
  }

  @override
  Future<void> restoreBackupJson(
    String source, {
    required bool confirmed,
  }) async {
    if (!confirmed) throw StateError('Confirmation required.');
    AppBackup.decode(source);
    restoreCount++;
  }

  @override
  Future<void> deleteBackup(String fileName) async {
    _saved.remove(fileName);
    _contents.remove(fileName);
  }
}
