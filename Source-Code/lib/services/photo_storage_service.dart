import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Stores household item photographs strictly inside private application storage.
class PhotoStorageService {
  PhotoStorageService({Future<Directory> Function()? rootDirectoryProvider})
      : _rootDirectoryProvider =
            rootDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _rootDirectoryProvider;

  Future<Directory> getPhotosDirectory() async {
    final root = await _rootDirectoryProvider();
    final photosDir = Directory(p.join(root.path, 'keykeeper_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    return photosDir;
  }

  /// Copies [sourcePath] into private app storage and returns the private path.
  Future<String> importPhoto(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Source photo does not exist', sourcePath);
    }
    final photosDir = await getPhotosDirectory();
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final fileName =
        'kk_${DateTime.now().microsecondsSinceEpoch}_${sourcePath.hashCode.abs()}$ext';
    final destPath = p.join(photosDir.path, fileName);
    await sourceFile.copy(destPath);
    return destPath;
  }

  /// Writes raw [bytes] (e.g. from backup restore) into private app storage.
  Future<String> savePhotoBytes(List<int> bytes, {String extension = '.jpg'}) async {
    final photosDir = await getPhotosDirectory();
    final cleanExt = extension.startsWith('.') ? extension : '.$extension';
    final fileName =
        'kk_${DateTime.now().microsecondsSinceEpoch}_${bytes.length}$cleanExt';
    final destPath = p.join(photosDir.path, fileName);
    final file = File(destPath);
    await file.writeAsBytes(bytes, flush: true);
    return destPath;
  }

  Future<void> deletePhotoFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup failures for missing/locked files.
    }
  }

  Future<void> clearAllPhotos() async {
    final dir = await getPhotosDirectory();
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        if (entity is File) {
          await entity.delete();
        }
      }
    }
  }
}
