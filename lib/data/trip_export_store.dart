import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/trip_archive.dart';

/// A trip archive kept in Cart Buddy's private application documents folder.
class SavedTripExport {
  const SavedTripExport({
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

/// Stores portable trip archives inside the app instead of opening a system
/// file picker whenever a user saves or renames an export.
class TripExportStore {
  TripExportStore({Future<Directory> Function()? documentsDirectoryProvider})
    : _documentsDirectoryProvider =
          documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const String fileExtension = '.cartbuddy.json';
  static const String _folderName = 'CartBuddyExports';
  static const int _maxBaseNameLength = 80;

  final Future<Directory> Function() _documentsDirectoryProvider;
  Future<void> _mutationQueue = Future<void>.value();

  /// Serializes file mutations so two quick Save taps cannot overwrite the
  /// same filename between the existence check and the final rename.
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

  /// A convenient initial name. The user can edit it before saving.
  static String suggestedBaseName(TripArchive archive) {
    final date = archive.finishedAt.toLocal();
    final stamp =
        '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
    return '${archive.tripName}_$stamp';
  }

  /// Returns a safe filename and always applies the Cart Buddy extension.
  /// Path separators and characters forbidden by common filesystems are
  /// replaced, so user input can never select a location outside the app folder.
  static String normalizeFileName(String input) {
    var baseName = input.trim();
    if (baseName.toLowerCase().endsWith(fileExtension)) {
      baseName = baseName.substring(0, baseName.length - fileExtension.length);
    }

    baseName = baseName
        .replaceAll(RegExp(r'[\x00-\x1F\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'^[._\s]+|[.\s]+$'), '');

    if (baseName.isEmpty) {
      throw const FormatException('Enter a filename for this export.');
    }

    if (baseName.length > _maxBaseNameLength) {
      baseName = baseName
          .substring(0, _maxBaseNameLength)
          .replaceAll(RegExp(r'[.\s]+$'), '');
    }
    if (baseName.isEmpty) {
      throw const FormatException('Enter a filename for this export.');
    }

    return '$baseName$fileExtension';
  }

  static String baseNameOf(String fileName) {
    if (!fileName.toLowerCase().endsWith(fileExtension)) return fileName;
    return fileName.substring(0, fileName.length - fileExtension.length);
  }

  Future<Directory> _exportsDirectory() async {
    final documentsDirectory = await _documentsDirectoryProvider();
    final exportsDirectory = Directory(
      _joinPath(documentsDirectory.path, _folderName),
    );
    await exportsDirectory.create(recursive: true);
    return exportsDirectory;
  }

  Future<List<SavedTripExport>> listExports() async {
    final directory = await _exportsDirectory();
    final exports = <SavedTripExport>[];

    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final fileName = _lastPathComponent(entity.path);
      if (!fileName.toLowerCase().endsWith(fileExtension)) continue;

      final stat = await entity.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      exports.add(
        SavedTripExport(
          fileName: fileName,
          path: entity.path,
          sizeInBytes: stat.size,
          modifiedAt: stat.modified,
        ),
      );
    }

    exports.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return List.unmodifiable(exports);
  }

  Future<SavedTripExport> saveArchive({
    required String requestedName,
    required String archiveJson,
  }) => _runMutation(() async {
    // Decode before writing so invalid or non-Cart-Buddy content can never be
    // added to the managed export collection.
    final archive = TripArchive.decode(archiveJson);
    final fileName = normalizeFileName(requestedName);
    final directory = await _exportsDirectory();
    final target = File(_joinPath(directory.path, fileName));

    if (await target.exists()) {
      throw StateError(
        'An export named "$fileName" already exists. Choose another name.',
      );
    }

    final temporary = File(
      '${target.path}.tmp-${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      await temporary.writeAsString(
        archive.encode(),
        encoding: utf8,
        flush: true,
      );
      // Recheck immediately before the rename so an existing export is not
      // intentionally replaced if another save completes while this one writes.
      if (await target.exists()) {
        throw StateError(
          'An export named "$fileName" already exists. Choose another name.',
        );
      }
      await temporary.rename(target.path);
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    }

    return _describe(target);
  });

  Future<SavedTripExport> renameExport({
    required String currentFileName,
    required String requestedName,
  }) => _runMutation(() async {
    final currentFile = await _resolveFile(currentFileName);
    if (!await currentFile.exists()) {
      throw FileSystemException('This saved export no longer exists.');
    }

    final newFileName = normalizeFileName(requestedName);
    if (newFileName == currentFileName) return _describe(currentFile);

    final directory = await _exportsDirectory();
    final target = File(_joinPath(directory.path, newFileName));
    if (await target.exists()) {
      throw StateError(
        'An export named "$newFileName" already exists. Choose another name.',
      );
    }

    final renamedFile = await currentFile.rename(target.path);
    return _describe(renamedFile);
  });

  Future<void> deleteExport(String fileName) => _runMutation(() async {
    final file = await _resolveFile(fileName);
    if (!await file.exists()) return;
    await file.delete();
  });

  Future<String> readArchive(String fileName) async {
    final file = await _resolveFile(fileName);
    final stat = await file.stat();
    if (stat.type != FileSystemEntityType.file) {
      throw FileSystemException('This saved export is unavailable.');
    }
    if (stat.size > maxTripArchiveBytes) {
      throw const FormatException('This saved export is larger than 5 MB.');
    }

    final contents = await file.readAsString(encoding: utf8);
    // Revalidate on every read because files can be corrupted outside the app.
    TripArchive.decode(contents);
    return contents;
  }

  Future<File> _resolveFile(String fileName) async {
    if (fileName.contains('/') ||
        fileName.contains('\\') ||
        !fileName.toLowerCase().endsWith(fileExtension)) {
      throw const FormatException('Invalid Cart Buddy export filename.');
    }
    final directory = await _exportsDirectory();
    return File(_joinPath(directory.path, fileName));
  }

  Future<SavedTripExport> _describe(File file) async {
    final stat = await file.stat();
    return SavedTripExport(
      fileName: _lastPathComponent(file.path),
      path: file.path,
      sizeInBytes: stat.size,
      modifiedAt: stat.modified,
    );
  }

  static String _joinPath(String parent, String child) =>
      '$parent${Platform.pathSeparator}$child';

  static String _lastPathComponent(String path) =>
      path.split(Platform.pathSeparator).last;
}
