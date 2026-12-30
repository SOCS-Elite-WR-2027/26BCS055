import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/utils/validators.dart';
import 'database_service.dart';
import 'photo_storage_service.dart';

class BackupPreview {
  const BackupPreview({
    required this.schemaVersion,
    required this.exportedAt,
    required this.locationCount,
    required this.itemCount,
    required this.borrowerCount,
    required this.photoCount,
  });

  final int schemaVersion;
  final String exportedAt;
  final int locationCount;
  final int itemCount;
  final int borrowerCount;
  final int photoCount;
}

class BackupService {
  BackupService({
    required DatabaseService db,
    required PhotoStorageService photoStorage,
    Future<Directory> Function()? backupDirectoryProvider,
  })  : _db = db,
        _photoStorage = photoStorage,
        _backupDirectoryProvider =
            backupDirectoryProvider ?? getApplicationDocumentsDirectory;

  final DatabaseService _db;
  final PhotoStorageService _photoStorage;
  final Future<Directory> Function() _backupDirectoryProvider;

  Future<Directory> getBackupsDirectory() async {
    final root = await _backupDirectoryProvider();
    final dir = Directory(p.join(root.path, 'keykeeper_backups'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Creates a local ZIP archive containing `backup.json` and all private photos.
  Future<File> exportBackupZip({String? destinationPath}) async {
    final snapshot = await _db.exportDatabaseSnapshot();
    final archive = Archive();

    final photos = (snapshot['item_photos'] as List?) ?? const [];
    final photoMapping = <String, String>{};
    var idx = 0;
    for (final raw in photos) {
      final row = Map<String, dynamic>.from(raw as Map);
      final origPath = row['file_path'] as String;
      final file = File(origPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final ext = p.extension(origPath).isEmpty ? '.jpg' : p.extension(origPath);
        final archiveName = 'photos/photo_${idx++}$ext';
        photoMapping[origPath] = archiveName;
        archive.addFile(ArchiveFile(archiveName, bytes.length, bytes));
      }
    }

    snapshot['photo_archive_map'] = photoMapping;
    final jsonBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(snapshot));
    archive.addFile(ArchiveFile('backup.json', jsonBytes.length, jsonBytes));

    final zipBytes = ZipEncoder().encode(archive);

    late File outFile;
    if (destinationPath != null) {
      outFile = File(destinationPath);
    } else {
      final dir = await getBackupsDirectory();
      final ts = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      outFile = File(p.join(dir.path, 'keykeeper_backup_$ts.zip'));
    }
    await outFile.writeAsBytes(zipBytes, flush: true);
    return outFile;
  }

  Future<BackupPreview> inspectBackupFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw ValidationException('Selected backup file does not exist.');
    }
    final snapshot = await _readSnapshotFromFile(file);
    _validateSnapshot(snapshot);
    return BackupPreview(
      schemaVersion: snapshot['schema_version'] as int,
      exportedAt: (snapshot['exported_at'] as String?) ?? 'Unknown',
      locationCount: (snapshot['locations'] as List).length,
      itemCount: (snapshot['items'] as List).length,
      borrowerCount: (snapshot['borrowers'] as List).length,
      photoCount: (snapshot['item_photos'] as List).length,
    );
  }

  Future<void> restoreBackupFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw ValidationException('Selected backup file does not exist.');
    }

    final bytes = await file.readAsBytes();
    final remappedPaths = <String, String>{};
    late Map<String, dynamic> snapshot;

    if (filePath.toLowerCase().endsWith('.json')) {
      snapshot = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      _validateSnapshot(snapshot);
    } else {
      final archive = ZipDecoder().decodeBytes(bytes);
      final jsonEntry = archive.files.cast<ArchiveFile?>().firstWhere(
            (f) => f != null && f.name == 'backup.json',
            orElse: () => null,
          );
      if (jsonEntry == null) {
        throw ValidationException('Invalid KeyKeeper backup: missing backup.json.');
      }
      snapshot = jsonDecode(utf8.decode(jsonEntry.content as List<int>))
          as Map<String, dynamic>;
      _validateSnapshot(snapshot);

      await _photoStorage.clearAllPhotos();
      final archiveMap =
          (snapshot['photo_archive_map'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{};

      for (final entry in archiveMap.entries) {
        final origPath = entry.key;
        final archiveName = entry.value as String;
        final photoFile = archive.files.cast<ArchiveFile?>().firstWhere(
              (f) => f != null && f.name == archiveName,
              orElse: () => null,
            );
        if (photoFile != null && photoFile.isFile) {
          final ext = p.extension(archiveName).isEmpty
              ? '.jpg'
              : p.extension(archiveName);
          final savedPath = await _photoStorage.savePhotoBytes(
            photoFile.content as List<int>,
            extension: ext,
          );
          remappedPaths[origPath] = savedPath;
        }
      }
    }

    await _db.importDatabaseSnapshot(
      snapshot,
      remappedPhotoPaths: remappedPaths,
    );
  }

  Future<List<File>> listSavedBackups() async {
    final dir = await getBackupsDirectory();
    if (!await dir.exists()) return [];
    final files = await dir
        .list()
        .where((e) => e is File && e.path.toLowerCase().endsWith('.zip'))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<Map<String, dynamic>> _readSnapshotFromFile(File file) async {
    final bytes = await file.readAsBytes();
    if (file.path.toLowerCase().endsWith('.json')) {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    }
    final archive = ZipDecoder().decodeBytes(bytes);
    final jsonEntry = archive.files.cast<ArchiveFile?>().firstWhere(
          (f) => f != null && f.name == 'backup.json',
          orElse: () => null,
        );
    if (jsonEntry == null) {
      throw ValidationException('Invalid KeyKeeper backup: missing backup.json.');
    }
    return jsonDecode(utf8.decode(jsonEntry.content as List<int>))
        as Map<String, dynamic>;
  }

  void _validateSnapshot(Map<String, dynamic> snapshot) {
    final version = snapshot['schema_version'];
    if (version is! int || version < 1 || version > DatabaseService.currentVersion) {
      throw ValidationException('Unsupported backup schema version: $version');
    }
    for (final requiredList in [
      'locations',
      'items',
      'borrowers',
      'borrow_records',
      'item_photos',
    ]) {
      if (snapshot[requiredList] is! List) {
        throw ValidationException('Corrupt backup: "$requiredList" is missing.');
      }
    }
  }
}
