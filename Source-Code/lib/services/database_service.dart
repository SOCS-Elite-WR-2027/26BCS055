import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../core/constants/categories.dart';
import '../core/utils/validators.dart';
import '../models/borrower.dart';
import '../models/item.dart';
import '../models/item_photo.dart';
import '../models/location.dart';

enum ItemSortOption {
  updatedDesc('Recently Updated'),
  nameAsc('Name (A-Z)'),
  nameDesc('Name (Z-A)'),
  quantityDesc('Quantity (High-Low)'),
  createdDesc('Newest Added');

  const ItemSortOption(this.label);
  final String label;
}

enum BorrowFilterStatus {
  all('All Items'),
  available('Available'),
  borrowed('Borrowed'),
  overdue('Overdue');

  const BorrowFilterStatus(this.label);
  final String label;
}

class SearchQuery {
  const SearchQuery({
    this.text = '',
    this.category,
    this.locationId,
    this.tag,
    this.borrowStatus = BorrowFilterStatus.all,
    this.hasPhotoOnly = false,
    this.pinnedOnly = false,
    this.sort = ItemSortOption.updatedDesc,
  });

  final String text;
  final String? category;
  final int? locationId;
  final String? tag;
  final BorrowFilterStatus borrowStatus;
  final bool hasPhotoOnly;
  final bool pinnedOnly;
  final ItemSortOption sort;

  SearchQuery copyWith({
    String? text,
    String? category,
    bool clearCategory = false,
    int? locationId,
    bool clearLocation = false,
    String? tag,
    bool clearTag = false,
    BorrowFilterStatus? borrowStatus,
    bool? hasPhotoOnly,
    bool? pinnedOnly,
    ItemSortOption? sort,
  }) {
    return SearchQuery(
      text: text ?? this.text,
      category: clearCategory ? null : (category ?? this.category),
      locationId: clearLocation ? null : (locationId ?? this.locationId),
      tag: clearTag ? null : (tag ?? this.tag),
      borrowStatus: borrowStatus ?? this.borrowStatus,
      hasPhotoOnly: hasPhotoOnly ?? this.hasPhotoOnly,
      pinnedOnly: pinnedOnly ?? this.pinnedOnly,
      sort: sort ?? this.sort,
    );
  }
}

class DatabaseService {
  DatabaseService({String? dbPathOverride}) : _dbPathOverride = dbPathOverride;

  static const int currentVersion = 2;
  final String? _dbPathOverride;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final path = _dbPathOverride ??
        p.join(await getDatabasesPath(), 'keykeeper_v1.db');
    _db = await openDatabase(
      path,
      version: currentVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await createV1Schema(db);
        if (version >= 2) {
          await migrateV1ToV2(db);
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2 && newVersion >= 2) {
          await migrateV1ToV2(db);
        }
      },
    );
    return _db!;
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  /// Initial v1 schema (preserved for testable v1 -> v2 migration path).
  static Future<void> createV1Schema(Database db) async {
    await db.execute('''
      CREATE TABLE locations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'room',
        parent_id INTEGER REFERENCES locations(id) ON DELETE SET NULL,
        color_hex TEXT NOT NULL DEFAULT '#0F766E',
        notes TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        aliases TEXT NOT NULL DEFAULT '',
        quantity INTEGER NOT NULL DEFAULT 1,
        category TEXT NOT NULL DEFAULT 'Other',
        notes TEXT NOT NULL DEFAULT '',
        location_id INTEGER REFERENCES locations(id) ON DELETE SET NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE tags (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE
      )
    ''');

    await db.execute('''
      CREATE TABLE item_tags (
        item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
        tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
        PRIMARY KEY (item_id, tag_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE item_photos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
        file_path TEXT NOT NULL,
        caption TEXT NOT NULL DEFAULT '',
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE photo_markers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        photo_id INTEGER NOT NULL REFERENCES item_photos(id) ON DELETE CASCADE,
        x REAL NOT NULL,
        y REAL NOT NULL,
        label TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        color_hex TEXT NOT NULL DEFAULT '#EF4444',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE borrowers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        relationship TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE borrow_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
        borrower_id INTEGER NOT NULL REFERENCES borrowers(id) ON DELETE CASCADE,
        quantity INTEGER NOT NULL DEFAULT 1,
        borrowed_at TEXT NOT NULL,
        due_at TEXT,
        returned_at TEXT,
        checkout_notes TEXT NOT NULL DEFAULT '',
        return_notes TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  /// v1 -> v2 migration: adds pinned items support, item audit events table, and indexes.
  static Future<void> migrateV1ToV2(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(items)');
    final hasPinned = columns.any((c) => c['name'] == 'is_pinned');
    if (!hasPinned) {
      await db.execute(
        'ALTER TABLE items ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0',
      );
    }

    await db.execute('''
      CREATE TABLE IF NOT EXISTS item_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
        event_type TEXT NOT NULL,
        description TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_location ON items(location_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_deleted ON items(deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_borrow_item_returned ON borrow_records(item_id, returned_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_locations_parent ON locations(parent_id)',
    );
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------------------------------------------------------------------
  // Locations (Room > Cupboard > Drawer ...)
  // ---------------------------------------------------------------------------

  Future<List<HouseholdLocation>> getAllLocations() async {
    final db = await database;
    final rows = await db.query(
      'locations',
      orderBy: 'sort_order ASC, name COLLATE NOCASE ASC',
    );
    return rows.map(HouseholdLocation.fromMap).toList();
  }

  Future<HouseholdLocation?> getLocation(int id) async {
    final db = await database;
    final rows = await db.query(
      'locations',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return HouseholdLocation.fromMap(rows.first);
  }

  Future<int> createLocation({
    required String name,
    required LocationType type,
    int? parentId,
    String colorHex = '#0F766E',
    String notes = '',
  }) async {
    final cleanName = Validators.requireNonEmpty(name, 'Location name');
    final db = await database;
    if (parentId != null) {
      final parent = await getLocation(parentId);
      if (parent == null) {
        throw ValidationException('Selected parent location does not exist.');
      }
    }
    final now = DateTime.now();
    return db.insert('locations', {
      'name': cleanName,
      'type': type.key,
      'parent_id': parentId,
      'color_hex': colorHex,
      'notes': notes.trim(),
      'sort_order': 0,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
  }

  Future<void> updateLocation(HouseholdLocation location) async {
    if (location.id == null) {
      throw ValidationException('Location id is required for update.');
    }
    final cleanName = Validators.requireNonEmpty(location.name, 'Location name');
    final all = await getAllLocations();
    final parentMap = <int, int?>{
      for (final loc in all)
        if (loc.id != null) loc.id!: loc.parentId,
    };
    Validators.validateLocationParent(
      locationId: location.id,
      newParentId: location.parentId,
      parentMap: parentMap,
    );
    final db = await database;
    await db.update(
      'locations',
      {
        'name': cleanName,
        'type': location.type.key,
        'parent_id': location.parentId,
        'color_hex': location.colorHex,
        'notes': location.notes.trim(),
        'sort_order': location.sortOrder,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [location.id],
    );
  }

  /// Safely deletes a location. Child locations move up to [location.parentId]
  /// (or root) and items in this location become Unassigned (or reassigned if [reassignToLocationId] is passed).
  Future<void> deleteLocation(
    int locationId, {
    int? reassignToLocationId,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'locations',
        where: 'id = ?',
        whereArgs: [locationId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final currentParentId = rows.first['parent_id'] as int?;

      await txn.update(
        'locations',
        {
          'parent_id': currentParentId,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'parent_id = ?',
        whereArgs: [locationId],
      );

      await txn.update(
        'items',
        {
          'location_id': reassignToLocationId,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'location_id = ?',
        whereArgs: [locationId],
      );

      await txn.delete('locations', where: 'id = ?', whereArgs: [locationId]);
    });
  }

  String buildBreadcrumb(
    int? locationId,
    Map<int, HouseholdLocation> locationById,
  ) {
    if (locationId == null) return 'Unassigned';
    final parts = <String>[];
    final visited = <int>{};
    int? cursor = locationId;
    while (cursor != null && visited.add(cursor)) {
      final loc = locationById[cursor];
      if (loc == null) break;
      parts.add(loc.name);
      cursor = loc.parentId;
    }
    if (parts.isEmpty) return 'Unassigned';
    return parts.reversed.join(' > ');
  }

  Set<int> collectSubtreeIds(
    int rootLocationId,
    List<HouseholdLocation> allLocations,
  ) {
    final childrenMap = <int?, List<HouseholdLocation>>{};
    for (final loc in allLocations) {
      childrenMap.putIfAbsent(loc.parentId, () => []).add(loc);
    }
    final result = <int>{};
    final queue = <int>[rootLocationId];
    while (queue.isNotEmpty) {
      final id = queue.removeLast();
      if (!result.add(id)) continue;
      for (final child in childrenMap[id] ?? const <HouseholdLocation>[]) {
        if (child.id != null) queue.add(child.id!);
      }
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // Items, Tags, Photos, Markers, Audit Events
  // ---------------------------------------------------------------------------

  Future<int> saveItem({
    int? id,
    required String name,
    String aliases = '',
    int quantity = 1,
    String category = 'Other',
    String notes = '',
    int? locationId,
    bool isPinned = false,
    List<String> tags = const [],
    List<String> newPhotoPaths = const [],
    List<int> removePhotoIds = const [],
  }) async {
    final cleanName = Validators.requireNonEmpty(name, 'Item name');
    final cleanQty = Validators.requirePositiveInt(quantity, 'Quantity');
    final cleanCategory = category.trim().isEmpty ? 'Other' : category.trim();
    final db = await database;
    final now = DateTime.now();

    return db.transaction<int>((txn) async {
      late int itemId;
      if (id == null) {
        itemId = await txn.insert('items', {
          'name': cleanName,
          'aliases': aliases.trim(),
          'quantity': cleanQty,
          'category': cleanCategory,
          'notes': notes.trim(),
          'location_id': locationId,
          'is_pinned': isPinned ? 1 : 0,
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
          'deleted_at': null,
        });
        await _recordEventTxn(
          txn,
          itemId: itemId,
          type: 'created',
          description: 'Item added to KeyKeeper',
        );
      } else {
        itemId = id;
        final existingRows = await txn.query(
          'items',
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        final previousLocationId = existingRows.isNotEmpty
            ? existingRows.first['location_id'] as int?
            : null;
        await txn.update(
          'items',
          {
            'name': cleanName,
            'aliases': aliases.trim(),
            'quantity': cleanQty,
            'category': cleanCategory,
            'notes': notes.trim(),
            'location_id': locationId,
            'is_pinned': isPinned ? 1 : 0,
            'updated_at': now.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        if (previousLocationId != locationId) {
          await _recordEventTxn(
            txn,
            itemId: itemId,
            type: 'moved',
            description: 'Storage location updated',
          );
        } else {
          await _recordEventTxn(
            txn,
            itemId: itemId,
            type: 'updated',
            description: 'Item details updated',
          );
        }
      }

      // Sync tags
      await txn.delete('item_tags', where: 'item_id = ?', whereArgs: [itemId]);
      final cleanTags = tags
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toSet();
      for (final tagName in cleanTags) {
        final existing = await txn.query(
          'tags',
          where: 'name = ? COLLATE NOCASE',
          whereArgs: [tagName],
          limit: 1,
        );
        int tagId;
        if (existing.isNotEmpty) {
          tagId = existing.first['id'] as int;
        } else {
          tagId = await txn.insert('tags', {'name': tagName});
        }
        await txn.insert(
          'item_tags',
          {'item_id': itemId, 'tag_id': tagId},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      // Remove deleted photos
      if (removePhotoIds.isNotEmpty) {
        final placeholders = List.filled(removePhotoIds.length, '?').join(',');
        await txn.delete(
          'item_photos',
          where: 'item_id = ? AND id IN ($placeholders)',
          whereArgs: [itemId, ...removePhotoIds],
        );
      }

      // Add new photos
      final existingPhotos = await txn.query(
        'item_photos',
        where: 'item_id = ?',
        whereArgs: [itemId],
      );
      var order = existingPhotos.length;
      for (final path in newPhotoPaths) {
        await txn.insert('item_photos', {
          'item_id': itemId,
          'file_path': path,
          'caption': '',
          'sort_order': order++,
          'created_at': now.toIso8601String(),
        });
      }

      return itemId;
    });
  }

  Future<void> moveItem({
    required int itemId,
    required int? newLocationId,
    String? locationLabel,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'items',
        {
          'location_id': newLocationId,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [itemId],
      );
      await _recordEventTxn(
        txn,
        itemId: itemId,
        type: 'moved',
        description: locationLabel != null
            ? 'Moved to $locationLabel'
            : (newLocationId == null
                ? 'Moved to Unassigned'
                : 'Moved to location #$newLocationId'),
      );
    });
  }

  Future<void> softDeleteItem(int itemId) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'items',
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [itemId],
      );
      await _recordEventTxn(
        txn,
        itemId: itemId,
        type: 'trashed',
        description: 'Moved to Trash',
      );
    });
  }

  Future<void> restoreItem(int itemId) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'items',
        {'deleted_at': null, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [itemId],
      );
      await _recordEventTxn(
        txn,
        itemId: itemId,
        type: 'restored',
        description: 'Restored from Trash',
      );
    });
  }

  /// Permanently deletes an item and returns its photo paths for file cleanup.
  Future<List<String>> permanentlyDeleteItem(int itemId) async {
    final db = await database;
    final photos = await db.query(
      'item_photos',
      columns: ['file_path'],
      where: 'item_id = ?',
      whereArgs: [itemId],
    );
    final paths = photos.map((r) => r['file_path'] as String).toList();
    await db.delete('items', where: 'id = ?', whereArgs: [itemId]);
    return paths;
  }

  Future<void> togglePin(int itemId, bool isPinned) async {
    final db = await database;
    await db.update(
      'items',
      {
        'is_pinned': isPinned ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  Future<ItemDetails?> getItemDetails(int itemId) async {
    final db = await database;
    final rows = await db.query(
      'items',
      where: 'id = ?',
      whereArgs: [itemId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final locations = await getAllLocations();
    final locMap = {
      for (final l in locations)
        if (l.id != null) l.id!: l,
    };
    final enriched = await _hydrateItems(db, rows, locMap);
    return enriched.isEmpty ? null : enriched.first;
  }

  Future<List<ItemDetails>> getAllItems({bool includeDeleted = false}) async {
    final db = await database;
    final rows = await db.query(
      'items',
      where: includeDeleted ? null : 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    final locations = await getAllLocations();
    final locMap = {
      for (final l in locations)
        if (l.id != null) l.id!: l,
    };
    return _hydrateItems(db, rows, locMap);
  }

  Future<List<ItemDetails>> getTrashedItems() async {
    final db = await database;
    final rows = await db.query(
      'items',
      where: 'deleted_at IS NOT NULL',
      orderBy: 'deleted_at DESC',
    );
    final locations = await getAllLocations();
    final locMap = {
      for (final l in locations)
        if (l.id != null) l.id!: l,
    };
    return _hydrateItems(db, rows, locMap);
  }

  Future<List<ItemDetails>> searchItems(SearchQuery query) async {
    final all = await getAllItems();
    final allLocations = await getAllLocations();
    Set<int>? locationScope;
    if (query.locationId != null) {
      locationScope = collectSubtreeIds(query.locationId!, allLocations);
    }
    final q = query.text.trim().toLowerCase();

    final filtered = all.where((details) {
      final item = details.item;
      if (query.category != null &&
          query.category!.isNotEmpty &&
          item.category.toLowerCase() != query.category!.toLowerCase()) {
        return false;
      }
      if (locationScope != null && !locationScope.contains(item.locationId)) {
        return false;
      }
      if (query.tag != null &&
          query.tag!.isNotEmpty &&
          !details.tags.any(
            (t) => t.toLowerCase() == query.tag!.toLowerCase(),
          )) {
        return false;
      }
      if (query.hasPhotoOnly && details.photos.isEmpty) {
        return false;
      }
      if (query.pinnedOnly && !item.isPinned) {
        return false;
      }
      switch (query.borrowStatus) {
        case BorrowFilterStatus.all:
          break;
        case BorrowFilterStatus.available:
          if (details.availableQuantity <= 0) return false;
          break;
        case BorrowFilterStatus.borrowed:
          if (!details.isBorrowed) return false;
          break;
        case BorrowFilterStatus.overdue:
          if (!details.isOverdue) return false;
          break;
      }

      if (q.isNotEmpty) {
        final haystack = [
          item.name,
          item.aliases,
          item.notes,
          item.category,
          details.locationBreadcrumb,
          ...details.tags,
        ].join(' ').toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (query.sort) {
        case ItemSortOption.updatedDesc:
          return b.item.updatedAt.compareTo(a.item.updatedAt);
        case ItemSortOption.nameAsc:
          return a.item.name.toLowerCase().compareTo(b.item.name.toLowerCase());
        case ItemSortOption.nameDesc:
          return b.item.name.toLowerCase().compareTo(a.item.name.toLowerCase());
        case ItemSortOption.quantityDesc:
          return b.item.quantity.compareTo(a.item.quantity);
        case ItemSortOption.createdDesc:
          return b.item.createdAt.compareTo(a.item.createdAt);
      }
    });

    return filtered;
  }

  Future<List<String>> getAllTags() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT t.name
      FROM tags t
      INNER JOIN item_tags it ON it.tag_id = t.id
      INNER JOIN items i ON i.id = it.item_id
      WHERE i.deleted_at IS NULL
      ORDER BY t.name COLLATE NOCASE ASC
    ''');
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<List<ItemEvent>> getItemEvents(int itemId) async {
    final db = await database;
    final rows = await db.query(
      'item_events',
      where: 'item_id = ?',
      whereArgs: [itemId],
      orderBy: 'created_at DESC',
    );
    return rows.map(ItemEvent.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Photo Markers
  // ---------------------------------------------------------------------------

  Future<int> addPhotoMarker({
    required int photoId,
    required double x,
    required double y,
    required String label,
    String note = '',
    String colorHex = '#EF4444',
  }) async {
    final cleanLabel = Validators.requireNonEmpty(label, 'Marker label');
    final cx = Validators.requireNormalizedCoord(x, 'X');
    final cy = Validators.requireNormalizedCoord(y, 'Y');
    final db = await database;
    return db.insert('photo_markers', {
      'photo_id': photoId,
      'x': cx,
      'y': cy,
      'label': cleanLabel,
      'note': note.trim(),
      'color_hex': colorHex,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updatePhotoMarker(PhotoMarker marker) async {
    if (marker.id == null) {
      throw ValidationException('Marker id is required.');
    }
    final cleanLabel = Validators.requireNonEmpty(marker.label, 'Marker label');
    final cx = Validators.requireNormalizedCoord(marker.x, 'X');
    final cy = Validators.requireNormalizedCoord(marker.y, 'Y');
    final db = await database;
    await db.update(
      'photo_markers',
      {
        'x': cx,
        'y': cy,
        'label': cleanLabel,
        'note': marker.note.trim(),
        'color_hex': marker.colorHex,
      },
      where: 'id = ?',
      whereArgs: [marker.id],
    );
  }

  Future<void> deletePhotoMarker(int markerId) async {
    final db = await database;
    await db.delete('photo_markers', where: 'id = ?', whereArgs: [markerId]);
  }

  // ---------------------------------------------------------------------------
  // Borrowers & Borrow Records
  // ---------------------------------------------------------------------------

  Future<List<Borrower>> getAllBorrowers() async {
    final db = await database;
    final rows = await db.query('borrowers', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(Borrower.fromMap).toList();
  }

  Future<int> createBorrower({
    required String name,
    String phone = '',
    String relationship = '',
    String notes = '',
  }) async {
    final cleanName = Validators.requireNonEmpty(name, 'Borrower name');
    final db = await database;
    return db.insert('borrowers', {
      'name': cleanName,
      'phone': phone.trim(),
      'relationship': relationship.trim(),
      'notes': notes.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateBorrower(Borrower borrower) async {
    if (borrower.id == null) {
      throw ValidationException('Borrower id is required.');
    }
    final cleanName = Validators.requireNonEmpty(borrower.name, 'Borrower name');
    final db = await database;
    await db.update(
      'borrowers',
      {
        'name': cleanName,
        'phone': borrower.phone.trim(),
        'relationship': borrower.relationship.trim(),
        'notes': borrower.notes.trim(),
      },
      where: 'id = ?',
      whereArgs: [borrower.id],
    );
  }

  Future<void> deleteBorrower(int borrowerId) async {
    final db = await database;
    final active = await db.query(
      'borrow_records',
      where: 'borrower_id = ? AND returned_at IS NULL',
      whereArgs: [borrowerId],
      limit: 1,
    );
    if (active.isNotEmpty) {
      throw ValidationException(
        'Cannot delete a borrower who still has unreturned items.',
      );
    }
    await db.delete('borrowers', where: 'id = ?', whereArgs: [borrowerId]);
  }

  Future<int> checkoutItem({
    required int itemId,
    required int borrowerId,
    int quantity = 1,
    DateTime? borrowedAt,
    DateTime? dueAt,
    String notes = '',
  }) async {
    final qty = Validators.requirePositiveInt(quantity, 'Borrow quantity');
    final details = await getItemDetails(itemId);
    if (details == null || details.item.isDeleted) {
      throw ValidationException('Item not found.');
    }
    if (qty > details.availableQuantity) {
      throw ValidationException(
        'Only ${details.availableQuantity} unit(s) available to borrow.',
      );
    }

    final db = await database;
    final borrowers = await db.query(
      'borrowers',
      where: 'id = ?',
      whereArgs: [borrowerId],
      limit: 1,
    );
    if (borrowers.isEmpty) {
      throw ValidationException('Borrower not found.');
    }
    final borrowerName = borrowers.first['name'] as String;
    final now = borrowedAt ?? DateTime.now();

    return db.transaction<int>((txn) async {
      final recordId = await txn.insert('borrow_records', {
        'item_id': itemId,
        'borrower_id': borrowerId,
        'quantity': qty,
        'borrowed_at': now.toIso8601String(),
        'due_at': dueAt?.toIso8601String(),
        'returned_at': null,
        'checkout_notes': notes.trim(),
        'return_notes': '',
      });
      await _recordEventTxn(
        txn,
        itemId: itemId,
        type: 'borrowed',
        description: 'Checked out ($qty) to $borrowerName',
      );
      return recordId;
    });
  }

  Future<void> returnBorrowRecord({
    required int recordId,
    String returnNotes = '',
    DateTime? returnedAt,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.rawQuery('''
        SELECT br.*, b.name AS borrower_name
        FROM borrow_records br
        INNER JOIN borrowers b ON b.id = br.borrower_id
        WHERE br.id = ?
        LIMIT 1
      ''', [recordId]);
      if (rows.isEmpty) {
        throw ValidationException('Borrow record not found.');
      }
      final row = rows.first;
      if (row['returned_at'] != null) return;
      final now = (returnedAt ?? DateTime.now()).toIso8601String();
      await txn.update(
        'borrow_records',
        {
          'returned_at': now,
          'return_notes': returnNotes.trim(),
        },
        where: 'id = ?',
        whereArgs: [recordId],
      );
      await _recordEventTxn(
        txn,
        itemId: row['item_id'] as int,
        type: 'returned',
        description: 'Returned by ${row['borrower_name']}',
      );
    });
  }

  Future<List<BorrowRecord>> getBorrowRecords({
    bool activeOnly = false,
    int? itemId,
    int? borrowerId,
  }) async {
    final db = await database;
    final where = <String>['i.deleted_at IS NULL'];
    final args = <Object?>[];
    if (activeOnly) {
      where.add('br.returned_at IS NULL');
    }
    if (itemId != null) {
      where.add('br.item_id = ?');
      args.add(itemId);
    }
    if (borrowerId != null) {
      where.add('br.borrower_id = ?');
      args.add(borrowerId);
    }

    final rows = await db.rawQuery('''
      SELECT br.*, b.name AS borrower_name, i.name AS item_name
      FROM borrow_records br
      INNER JOIN borrowers b ON b.id = br.borrower_id
      INNER JOIN items i ON i.id = br.item_id
      WHERE ${where.join(' AND ')}
      ORDER BY CASE WHEN br.returned_at IS NULL THEN 0 ELSE 1 END,
               COALESCE(br.due_at, br.borrowed_at) ASC,
               br.borrowed_at DESC
    ''', args);
    return rows.map(BorrowRecord.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Backup Export / Import helpers
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> exportDatabaseSnapshot() async {
    final db = await database;
    return {
      'schema_version': currentVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'locations': await db.query('locations'),
      'items': await db.query('items'),
      'tags': await db.query('tags'),
      'item_tags': await db.query('item_tags'),
      'item_photos': await db.query('item_photos'),
      'photo_markers': await db.query('photo_markers'),
      'borrowers': await db.query('borrowers'),
      'borrow_records': await db.query('borrow_records'),
      'item_events': await db.query('item_events'),
      'app_settings': await db.query('app_settings'),
    };
  }

  Future<void> importDatabaseSnapshot(
    Map<String, dynamic> snapshot, {
    Map<String, String> remappedPhotoPaths = const {},
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.execute('PRAGMA foreign_keys = OFF');
      try {
        for (final table in [
          'item_events',
          'borrow_records',
          'borrowers',
          'photo_markers',
          'item_photos',
          'item_tags',
          'tags',
          'items',
          'locations',
          'app_settings',
        ]) {
          await txn.delete(table);
        }

        Future<void> insertRows(
          String table, {
          Map<String, Object?> Function(Map<String, Object?>)? transform,
        }) async {
          final list = (snapshot[table] as List?) ?? const [];
          for (final raw in list) {
            final row = Map<String, Object?>.from(raw as Map);
            final mapped = transform != null ? transform(row) : row;
            await txn.insert(table, mapped);
          }
        }

        await insertRows('locations');
        await insertRows('items');
        await insertRows('tags');
        await insertRows('item_tags');
        await insertRows(
          'item_photos',
          transform: (row) {
            final orig = row['file_path'] as String;
            if (remappedPhotoPaths.containsKey(orig)) {
              row['file_path'] = remappedPhotoPaths[orig];
            }
            return row;
          },
        );
        await insertRows('photo_markers');
        await insertRows('borrowers');
        await insertRows('borrow_records');
        await insertRows('item_events');
        await insertRows('app_settings');
      } finally {
        await txn.execute('PRAGMA foreign_keys = ON');
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Internal Hydration & Helpers
  // ---------------------------------------------------------------------------

  Future<void> _recordEventTxn(
    Transaction txn, {
    required int itemId,
    required String type,
    required String description,
  }) async {
    await txn.insert('item_events', {
      'item_id': itemId,
      'event_type': type,
      'description': description,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<ItemDetails>> _hydrateItems(
    Database db,
    List<Map<String, Object?>> itemRows,
    Map<int, HouseholdLocation> locationById,
  ) async {
    if (itemRows.isEmpty) return [];
    final items = itemRows.map(StoredItem.fromMap).toList();
    final ids = items.map((e) => e.id!).toList();
    final placeholders = List.filled(ids.length, '?').join(',');

    // Tags
    final tagRows = await db.rawQuery('''
      SELECT it.item_id, t.name
      FROM item_tags it
      INNER JOIN tags t ON t.id = it.tag_id
      WHERE it.item_id IN ($placeholders)
      ORDER BY t.name COLLATE NOCASE ASC
    ''', ids);
    final tagsByItem = <int, List<String>>{};
    for (final row in tagRows) {
      final itemId = row['item_id'] as int;
      tagsByItem.putIfAbsent(itemId, () => []).add(row['name'] as String);
    }

    // Photos
    final photoRows = await db.query(
      'item_photos',
      where: 'item_id IN ($placeholders)',
      whereArgs: ids,
      orderBy: 'sort_order ASC, id ASC',
    );
    final photosByItem = <int, List<ItemPhoto>>{};
    final photoIds = <int>[];
    for (final row in photoRows) {
      final photo = ItemPhoto.fromMap(row);
      photosByItem.putIfAbsent(photo.itemId, () => []).add(photo);
      if (photo.id != null) photoIds.add(photo.id!);
    }

    // Markers
    final markersByPhoto = <int, List<PhotoMarker>>{};
    if (photoIds.isNotEmpty) {
      final photoPlaceholders = List.filled(photoIds.length, '?').join(',');
      final markerRows = await db.query(
        'photo_markers',
        where: 'photo_id IN ($photoPlaceholders)',
        whereArgs: photoIds,
        orderBy: 'id ASC',
      );
      for (final row in markerRows) {
        final marker = PhotoMarker.fromMap(row);
        markersByPhoto.putIfAbsent(marker.photoId, () => []).add(marker);
      }
    }

    // Active borrows
    final borrowRows = await db.rawQuery('''
      SELECT br.*, b.name AS borrower_name
      FROM borrow_records br
      INNER JOIN borrowers b ON b.id = br.borrower_id
      WHERE br.item_id IN ($placeholders) AND br.returned_at IS NULL
      ORDER BY br.borrowed_at DESC
    ''', ids);
    final borrowsByItem = <int, List<BorrowRecord>>{};
    for (final row in borrowRows) {
      final rec = BorrowRecord.fromMap(row);
      borrowsByItem.putIfAbsent(rec.itemId, () => []).add(rec);
    }

    return items.map((item) {
      final id = item.id!;
      final photos = photosByItem[id] ?? const <ItemPhoto>[];
      final itemMarkers = <int, List<PhotoMarker>>{};
      for (final photo in photos) {
        if (photo.id != null && markersByPhoto.containsKey(photo.id)) {
          itemMarkers[photo.id!] = markersByPhoto[photo.id!]!;
        }
      }
      return ItemDetails(
        item: item,
        tags: tagsByItem[id] ?? const <String>[],
        photos: photos,
        markersByPhoto: itemMarkers,
        activeBorrows: borrowsByItem[id] ?? const <BorrowRecord>[],
        locationBreadcrumb: buildBreadcrumb(item.locationId, locationById),
      );
    }).toList();
  }
}
