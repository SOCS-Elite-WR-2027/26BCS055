import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:keykeeper/core/constants/categories.dart';
import 'package:keykeeper/services/backup_service.dart';
import 'package:keykeeper/services/database_service.dart';
import 'package:keykeeper/services/photo_storage_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('private photo storage and full ZIP backup & restore roundtrip', () async {
    final tempDir = await Directory.systemTemp.createTemp('kk_backup_test_');
    try {
      final dbPath = p.join(tempDir.path, 'kk.db');
      final db = DatabaseService(dbPathOverride: dbPath);
      final photoStorage = PhotoStorageService(
        rootDirectoryProvider: () async => tempDir,
      );
      final backupService = BackupService(
        db: db,
        photoStorage: photoStorage,
        backupDirectoryProvider: () async => tempDir,
      );

      // External photo copied into private app storage
      final externalPhoto = File(p.join(tempDir.path, 'camera_capture.jpg'));
      await externalPhoto.writeAsBytes([10, 20, 30, 40, 50]);
      final privatePath = await photoStorage.importPhoto(externalPhoto.path);
      expect(privatePath, contains('keykeeper_photos'));
      expect(File(privatePath).existsSync(), isTrue);

      final roomId = await db.createLocation(
        name: 'Bedroom',
        type: LocationType.room,
      );
      final itemId = await db.saveItem(
        name: 'Safe Box Key',
        quantity: 1,
        category: 'Keys',
        locationId: roomId,
        newPhotoPaths: [privatePath],
      );
      final details = await db.getItemDetails(itemId);
      await db.addPhotoMarker(
        photoId: details!.photos.first.id!,
        x: 0.25,
        y: 0.75,
        label: 'Master key',
      );

      // Export ZIP backup
      final zipFile = await backupService.exportBackupZip();
      expect(await zipFile.exists(), isTrue);

      final preview = await backupService.inspectBackupFile(zipFile.path);
      expect(preview.locationCount, 1);
      expect(preview.itemCount, 1);
      expect(preview.photoCount, 1);

      // Wipe database & photos, then restore
      await db.permanentlyDeleteItem(itemId);
      await db.deleteLocation(roomId);
      await photoStorage.clearAllPhotos();
      expect((await db.getAllItems()), isEmpty);

      await backupService.restoreBackupFile(zipFile.path);

      final restoredItems = await db.getAllItems();
      expect(restoredItems.length, 1);
      expect(restoredItems.first.item.name, 'Safe Box Key');
      expect(restoredItems.first.locationBreadcrumb, 'Bedroom');
      expect(restoredItems.first.photos.length, 1);
      final restoredPhoto = File(restoredItems.first.photos.first.filePath);
      expect(await restoredPhoto.exists(), isTrue);
      expect(await restoredPhoto.readAsBytes(), [10, 20, 30, 40, 50]);
      final photoId = restoredItems.first.photos.first.id!;
      expect(restoredItems.first.markersByPhoto[photoId]?.first.label, 'Master key');

      await db.close();
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
