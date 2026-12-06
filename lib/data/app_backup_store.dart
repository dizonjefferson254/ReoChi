import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/app_backup.dart';
import 'database.dart';

class SavedAppBackup {
  const SavedAppBackup({
    required this.fileName,
    required this.path,
    required this.sizeInBytes,
    required this.modifiedAt,
  });

  final String fileName;
  final String path;
  final int sizeInBytes;
  final DateTime modifiedAt;
}

/// Creates and restores complete local database backups. Backup files are
/// separate from single-trip `.cartbuddy.json` exports.
class AppBackupStore {
  AppBackupStore(
    this.database, {
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const String fileExtension = '.cartbuddy-backup.json';
  static const String _folderName = 'CartBuddyBackups';
  static const int _maxBaseNameLength = 80;

  final AppDatabase database;
  final Future<Directory> Function() _documentsDirectoryProvider;
  Future<void> _mutationQueue = Future<void>.value();

  Future<T> _runMutation<T>(Future<T> Function() action) async {
    final previous = _mutationQueue;
    final release = Completer<void>();
    _mutationQueue = release.future;
    await previous;
    try {
      return await action();
    } finally {
      release.complete();
    }
  }

  /// Reads every table in one transaction so the snapshot is internally
  /// consistent even if a trip is being edited while backup creation starts.
  Future<String> createBackupJson({DateTime? exportedAt}) async {
    return database.transaction(() async {
      final trips = await database.select(database.trips).get();
      final categories = await database.select(database.categories).get();
      final items = await database.select(database.items).get();
      final memories = await database.select(database.priceMemories).get();
      final priceHistory = await database.select(database.priceHistories).get();
      final settings = await (database.select(
        database.appSettings,
      )..where((row) => row.id.equals(1))).getSingleOrNull();
      if (settings == null) {
        throw StateError(
          'App settings are missing. The backup was not created.',
        );
      }

      final backup = AppBackup(
        exportedAt: exportedAt ?? DateTime.now(),
        trips: trips
            .map(
              (row) => BackupTrip(
                id: row.id,
                name: row.name,
                budgetMinor: row.budget,
                status: row.status,
                createdAt: row.createdAt,
                finishedAt: row.finishedAt,
                finishedSpentMinor: row.finishedSpent,
                finishedItemCount: row.finishedItemCount,
                finishedCartItemCount: row.finishedCartItemCount,
                starterListPrepared: row.starterListPrepared,
              ),
            )
            .toList(growable: false),
        categories: categories
            .map(
              (row) => BackupCategory(
                id: row.id,
                name: row.name,
                icon: row.icon,
                sortOrder: row.sortOrder,
                isDefault: row.isDefault,
              ),
            )
            .toList(growable: false),
        items: items
            .map(
              (row) => BackupItem(
                id: row.id,
                tripId: row.tripId,
                name: row.name,
                categoryId: row.categoryId,
                quantity: row.quantity,
                plannedPriceMinor: row.plannedPrice,
                actualPriceMinor: row.actualPrice,
                inCart: row.inCart,
                createdAt: row.createdAt,
              ),
            )
            .toList(growable: false),
        priceMemories: memories
            .map(
              (row) => BackupPriceMemory(
                normalizedName: row.normalizedName,
                lastPriceMinor: row.lastPrice,
                categoryId: row.categoryId,
              ),
            )
            .toList(growable: false),
        priceHistory: priceHistory
            .map(
              (row) => BackupPriceObservation(
                normalizedName: row.normalizedName,
                priceMinor: row.priceMinor,
                categoryId: row.categoryId,
                tripId: row.tripId,
                observedAt: row.observedAt,
              ),
            )
            .toList(growable: false),
        settings: BackupSettings(
          id: settings.id,
          currencySymbol: settings.currencySymbol,
          themeMode: settings.themeMode,
        ),
      );
      return backup.encode();
    });
  }

  /// Replaces local records only after the caller has explicitly confirmed.
  /// The entire replacement is one SQLite transaction; any insertion failure
  /// rolls back the deletes as well, leaving the previous database intact.
  Future<void> restoreBackupJson(
    String source, {
    required bool confirmed,
  }) async {
    if (!confirmed) {
      throw StateError(
        'Restore was cancelled because confirmation was not given.',
      );
    }
    final backup = AppBackup.decode(source);

    await database.transaction(() async {
      await database.delete(database.items).go();
      await database.delete(database.priceHistories).go();
      await database.delete(database.priceMemories).go();
      await database.delete(database.trips).go();
      await database.delete(database.categories).go();
      await database.delete(database.appSettings).go();

      for (final row in backup.categories) {
        await database
            .into(database.categories)
            .insert(
              CategoriesCompanion.insert(
                id: Value(row.id),
                name: row.name,
                icon: Value(row.icon),
                sortOrder: Value(row.sortOrder),
                isDefault: Value(row.isDefault),
              ),
            );
      }

      for (final row in backup.trips) {
        await database
            .into(database.trips)
            .insert(
              TripsCompanion.insert(
                id: Value(row.id),
                name: row.name,
                budget: Value(row.budgetMinor),
                status: Value(row.status),
                createdAt: Value(row.createdAt),
                finishedAt: Value(row.finishedAt),
                finishedSpent: Value(row.finishedSpentMinor),
                finishedItemCount: Value(row.finishedItemCount),
                finishedCartItemCount: Value(row.finishedCartItemCount),
                starterListPrepared: Value(row.starterListPrepared),
              ),
            );
      }

      for (final row in backup.items) {
        await database
            .into(database.items)
            .insert(
              ItemsCompanion.insert(
                id: Value(row.id),
                tripId: row.tripId,
                name: row.name,
                categoryId: row.categoryId,
                quantity: Value(row.quantity),
                plannedPrice: Value(row.plannedPriceMinor),
                actualPrice: Value(row.actualPriceMinor),
                inCart: Value(row.inCart),
                createdAt: Value(row.createdAt),
              ),
            );
      }

      for (final row in backup.priceMemories) {
        await database
            .into(database.priceMemories)
            .insert(
              PriceMemoriesCompanion.insert(
                normalizedName: row.normalizedName,
                lastPrice: row.lastPriceMinor,
                categoryId: Value(row.categoryId),
              ),
            );
      }

      for (final row in backup.priceHistory) {
        await database
            .into(database.priceHistories)
            .insert(
              PriceHistoriesCompanion.insert(
                normalizedName: row.normalizedName,
                priceMinor: row.priceMinor,
                categoryId: Value(row.categoryId),
                tripId: Value(row.tripId),
                observedAt: Value(row.observedAt),
              ),
            );
      }

      await database
          .into(database.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              id: Value(backup.settings.id),
              currencySymbol: Value(backup.settings.currencySymbol),
              themeMode: Value(backup.settings.themeMode),
            ),
          );
    });
  }

  static String normalizeFileName(String input) {
    var baseName = input.trim();
    if (baseName.toLowerCase().endsWith(fileExtension)) {
      baseName = baseName.substring(0, baseName.length - fileExtension.length);
    }
    baseName = baseName
        .replaceAll(RegExp(r'[\x00-\x1F\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'^[._\s]+|[.\s]+$'), '');
    if (baseName.isEmpty) {
      throw const FormatException('Enter a filename for this backup.');
    }
    if (baseName.length > _maxBaseNameLength) {
      baseName = baseName
          .substring(0, _maxBaseNameLength)
          .replaceAll(RegExp(r'[.\s]+$'), '');
    }
    if (baseName.isEmpty) {
      throw const FormatException('Enter a filename for this backup.');
    }
    return '$baseName$fileExtension';
  }

  Future<Directory> _backupsDirectory() async {
    final documents = await _documentsDirectoryProvider();
    final directory = Directory(
      '${documents.path}${Platform.pathSeparator}$_folderName',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<SavedAppBackup> saveBackup({required String requestedName}) =>
      _runMutation(() async {
        final json = await createBackupJson();
        final fileName = normalizeFileName(requestedName);
        final directory = await _backupsDirectory();
        final target = File(
          '${directory.path}${Platform.pathSeparator}$fileName',
        );
        if (await target.exists()) {
          throw StateError('A backup named "$fileName" already exists.');
        }
        final temporary = File(
          '${target.path}.tmp-${DateTime.now().microsecondsSinceEpoch}',
        );
        try {
          await temporary.writeAsString(json, encoding: utf8, flush: true);
          if (await target.exists()) {
            throw StateError('A backup named "$fileName" already exists.');
          }
          await temporary.rename(target.path);
        } catch (_) {
          if (await temporary.exists()) await temporary.delete();
          rethrow;
        }
        return _describe(target);
      });

  Future<List<SavedAppBackup>> listBackups() async {
    final directory = await _backupsDirectory();
    final backups = <SavedAppBackup>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final fileName = entity.uri.pathSegments.isEmpty
          ? entity.path
          : entity.uri.pathSegments.last;
      if (!fileName.toLowerCase().endsWith(fileExtension)) continue;
      final stat = await entity.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      backups.add(
        SavedAppBackup(
          fileName: fileName,
          path: entity.path,
          sizeInBytes: stat.size,
          modifiedAt: stat.modified,
        ),
      );
    }
    backups.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return List.unmodifiable(backups);
  }

  Future<String> readBackup(String fileName) async {
    final file = await _resolveFile(fileName);
    final stat = await file.stat();
    if (stat.type != FileSystemEntityType.file) {
      throw FileSystemException('This backup is unavailable.');
    }
    if (stat.size > maxAppBackupBytes) {
      throw const FormatException('This backup is larger than 20 MB.');
    }
    final contents = await file.readAsString(encoding: utf8);
    AppBackup.decode(contents);
    return contents;
  }

  Future<void> restoreBackupFile(
    String fileName, {
    required bool confirmed,
  }) async {
    if (!confirmed) {
      throw StateError(
        'Restore was cancelled because confirmation was not given.',
      );
    }
    final contents = await readBackup(fileName);
    await restoreBackupJson(contents, confirmed: true);
  }

  Future<void> deleteBackup(String fileName) => _runMutation(() async {
    final file = await _resolveFile(fileName);
    if (await file.exists()) await file.delete();
  });

  Future<File> _resolveFile(String fileName) async {
    if (fileName.contains('/') ||
        fileName.contains('\\') ||
        !fileName.toLowerCase().endsWith(fileExtension)) {
      throw const FormatException('Invalid Cart Buddy backup filename.');
    }
    final directory = await _backupsDirectory();
    return File('${directory.path}${Platform.pathSeparator}$fileName');
  }

  Future<SavedAppBackup> _describe(File file) async {
    final stat = await file.stat();
    final fileName = file.uri.pathSegments.isEmpty
        ? file.path
        : file.uri.pathSegments.last;
    return SavedAppBackup(
      fileName: fileName,
      path: file.path,
      sizeInBytes: stat.size,
      modifiedAt: stat.modified,
    );
  }
}
