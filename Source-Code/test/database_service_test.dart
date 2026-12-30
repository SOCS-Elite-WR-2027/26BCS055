import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:keykeeper/core/constants/categories.dart';
import 'package:keykeeper/core/utils/validators.dart';
import 'package:keykeeper/services/database_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late String dbPath;
  late DatabaseService dbService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('kk_db_test_');
    dbPath = p.join(tempDir.path, 'test_keykeeper.db');
    dbService = DatabaseService(dbPathOverride: dbPath);
  });

  tearDown(() async {
    await dbService.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('v1 to v2 database migration preserves records and adds new schema', () async {
    final migPath = p.join(tempDir.path, 'mig_v1.db');
    final v1Db = await openDatabase(
      migPath,
      version: 1,
      onCreate: (db, _) => DatabaseService.createV1Schema(db),
    );
    await v1Db.insert('items', {
      'name': 'Legacy Attic Key',
      'aliases': 'roof key',
      'quantity': 1,
      'category': 'Keys',
      'notes': '',
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
    await v1Db.close();

    final upgraded = DatabaseService(dbPathOverride: migPath);
    final items = await upgraded.getAllItems();
    expect(items.length, 1);
    expect(items.first.item.name, 'Legacy Attic Key');
    expect(items.first.item.isPinned, isFalse);

    await upgraded.togglePin(items.first.item.id!, true);
    final pinned = await upgraded.getItemDetails(items.first.item.id!);
    expect(pinned!.item.isPinned, isTrue);
    await upgraded.close();
  });

  test('nested locations, breadcrumb, cycle validation, and item movement', () async {
    final kitchenId = await dbService.createLocation(
      name: 'Kitchen',
      type: LocationType.room,
    );
    final cupboardId = await dbService.createLocation(
      name: 'Pantry Cupboard',
      type: LocationType.cupboard,
      parentId: kitchenId,
    );
    final drawerId = await dbService.createLocation(
      name: 'Top Drawer',
      type: LocationType.drawer,
      parentId: cupboardId,
    );
    final studyId = await dbService.createLocation(
      name: 'Study',
      type: LocationType.room,
    );

    // Prevent placing Kitchen inside Top Drawer (cycle)
    final kitchen = await dbService.getLocation(kitchenId);
    await expectLater(
      dbService.updateLocation(kitchen!.copyWith(parentId: drawerId)),
      throwsA(isA<ValidationException>()),
    );

    final itemId = await dbService.saveItem(
      name: 'Spare Mailbox Key',
      aliases: 'post key, letterbox',
      quantity: 2,
      category: 'Keys',
      locationId: drawerId,
      tags: ['mail', 'spare'],
    );

    var details = await dbService.getItemDetails(itemId);
    expect(details!.locationBreadcrumb, 'Kitchen > Pantry Cupboard > Top Drawer');
    expect(details.tags, containsAll(['mail', 'spare']));

    // Edit existing item fields
    await dbService.saveItem(
      id: itemId,
      name: 'Spare Front & Mailbox Keys',
      aliases: 'post key, letterbox, porch',
      quantity: 3,
      category: 'Keys',
      notes: 'Labeled with yellow ring',
      locationId: drawerId,
      tags: ['mail', 'front-door'],
    );
    details = await dbService.getItemDetails(itemId);
    expect(details!.item.name, 'Spare Front & Mailbox Keys');
    expect(details.item.quantity, 3);
    expect(details.item.notes, 'Labeled with yellow ring');
    expect(details.tags, containsAll(['mail', 'front-door']));

    await dbService.moveItem(
      itemId: itemId,
      newLocationId: studyId,
      locationLabel: 'Study',
    );

    details = await dbService.getItemDetails(itemId);
    expect(details!.locationBreadcrumb, 'Study');

    final events = await dbService.getItemEvents(itemId);
    expect(events.any((e) => e.eventType == 'moved'), isTrue);
  });

  test('search filters, sorting, soft delete recovery, and persistence across restart', () async {
    final garageId = await dbService.createLocation(
      name: 'Garage',
      type: LocationType.room,
    );
    final toolBoxId = await dbService.createLocation(
      name: 'Red Toolbox',
      type: LocationType.box,
      parentId: garageId,
    );

    final itemA = await dbService.saveItem(
      name: 'Socket Wrench Set',
      aliases: 'ratchet, spanner',
      quantity: 12,
      category: 'Tools',
      locationId: toolBoxId,
      isPinned: true,
      tags: ['auto'],
    );
    final itemB = await dbService.saveItem(
      name: 'Spare Car Fob',
      aliases: 'Honda Civic key',
      quantity: 1,
      category: 'Keys',
      locationId: garageId,
      tags: ['auto', 'urgent'],
    );

    // Search by alias matches Spare Car Fob
    final byAlias = await dbService.searchItems(const SearchQuery(text: 'Honda'));
    expect(byAlias.length, 1);
    expect(byAlias.first.item.id, itemB);

    // Subtree filter on Garage returns both Garage and Red Toolbox items
    final byRoom = await dbService.searchItems(SearchQuery(locationId: garageId));
    expect(byRoom.length, 2);

    // Sort by name A-Z
    final sorted = await dbService.searchItems(
      const SearchQuery(sort: ItemSortOption.nameAsc),
    );
    expect(sorted.map((d) => d.item.id).toList(), [itemA, itemB]);

    // Soft delete and restore
    await dbService.softDeleteItem(itemA);
    expect((await dbService.getAllItems()).length, 1);
    expect((await dbService.getTrashedItems()).length, 1);
    await dbService.restoreItem(itemA);
    expect((await dbService.getAllItems()).length, 2);

    // Restart simulation: close and re-open DB
    await dbService.close();
    final reopened = DatabaseService(dbPathOverride: dbPath);
    final persisted = await reopened.getAllItems();
    expect(persisted.length, 2);
    await reopened.close();
  });

  test('borrowing, overdue detection, return, and photo marker validation', () async {
    final fakePhoto = File(p.join(tempDir.path, 'sample.jpg'));
    await fakePhoto.writeAsBytes([1, 2, 3, 4]);

    final itemId = await dbService.saveItem(
      name: 'Extension Ladder',
      quantity: 2,
      category: 'Tools',
      newPhotoPaths: [fakePhoto.path],
    );

    var details = await dbService.getItemDetails(itemId);
    final photoId = details!.photos.first.id!;

    // Invalid marker coordinate throws
    await expectLater(
      dbService.addPhotoMarker(
        photoId: photoId,
        x: 1.5,
        y: 0.5,
        label: 'Latch',
      ),
      throwsA(isA<ValidationException>()),
    );

    final markerId = await dbService.addPhotoMarker(
      photoId: photoId,
      x: 0.4,
      y: 0.6,
      label: 'Safety lock',
    );
    details = await dbService.getItemDetails(itemId);
    expect(details!.markersByPhoto[photoId]?.length, 1);
    await dbService.deletePhotoMarker(markerId);

    final borrowerId = await dbService.createBorrower(
      name: 'Sam Rivera',
      relationship: 'Neighbor',
    );

    // Overdue checkout
    final recId = await dbService.checkoutItem(
      itemId: itemId,
      borrowerId: borrowerId,
      quantity: 1,
      borrowedAt: DateTime.now().subtract(const Duration(days: 6)),
      dueAt: DateTime.now().subtract(const Duration(days: 2)),
    );

    details = await dbService.getItemDetails(itemId);
    expect(details!.availableQuantity, 1);
    expect(details.isOverdue, isTrue);

    // Cannot over-borrow
    await expectLater(
      dbService.checkoutItem(
        itemId: itemId,
        borrowerId: borrowerId,
        quantity: 2,
      ),
      throwsA(isA<ValidationException>()),
    );

    // Cannot delete borrower while item is active
    await expectLater(
      dbService.deleteBorrower(borrowerId),
      throwsA(isA<ValidationException>()),
    );

    // Return item
    await dbService.returnBorrowRecord(
      recordId: recId,
      returnNotes: 'Clean and intact',
    );
    details = await dbService.getItemDetails(itemId);
    expect(details!.availableQuantity, 2);
    expect(details.isBorrowed, isFalse);
  });
}
