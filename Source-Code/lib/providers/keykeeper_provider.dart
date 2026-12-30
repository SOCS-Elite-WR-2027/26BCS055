import 'dart:io';
import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../models/borrower.dart';
import '../models/item.dart';
import '../models/item_photo.dart';
import '../models/location.dart';
import '../services/backup_service.dart';
import '../services/database_service.dart';
import '../services/photo_storage_service.dart';

class KeyKeeperProvider extends ChangeNotifier {
  KeyKeeperProvider({
    DatabaseService? db,
    PhotoStorageService? photoStorage,
    BackupService? backupService,
  })  : _db = db ?? DatabaseService(),
        _photoStorage = photoStorage ?? PhotoStorageService() {
    _backupService = backupService ??
        BackupService(db: _db, photoStorage: _photoStorage);
  }

  final DatabaseService _db;
  final PhotoStorageService _photoStorage;
  late final BackupService _backupService;

  DatabaseService get db => _db;
  PhotoStorageService get photoStorage => _photoStorage;
  BackupService get backupService => _backupService;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  List<HouseholdLocation> _locations = [];
  List<HouseholdLocation> get locations => _locations;
  Map<int, HouseholdLocation> get locationById => {
        for (final l in _locations)
          if (l.id != null) l.id!: l,
      };

  List<ItemDetails> _items = [];
  List<ItemDetails> get items => _items;

  List<ItemDetails> _trashedItems = [];
  List<ItemDetails> get trashedItems => _trashedItems;

  List<String> _tags = [];
  List<String> get tags => _tags;

  List<Borrower> _borrowers = [];
  List<Borrower> get borrowers => _borrowers;

  List<BorrowRecord> _borrowRecords = [];
  List<BorrowRecord> get borrowRecords => _borrowRecords;

  SearchQuery _searchQuery = const SearchQuery();
  SearchQuery get searchQuery => _searchQuery;

  List<ItemDetails> _searchResults = [];
  List<ItemDetails> get searchResults => _searchResults;

  // Derived dashboard metrics
  List<BorrowRecord> get activeBorrows =>
      _borrowRecords.where((r) => r.isActive).toList();
  List<BorrowRecord> get overdueBorrows =>
      _borrowRecords.where((r) => r.isOverdue).toList();
  List<BorrowRecord> get returnedBorrows =>
      _borrowRecords.where((r) => r.isReturned).toList();
  List<ItemDetails> get pinnedItems =>
      _items.where((i) => i.item.isPinned).toList();
  List<ItemDetails> get recentItems => _items.take(8).toList();

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final modeStr = await _db.getSetting('theme_mode');
      _themeMode = _parseThemeMode(modeStr);
      await refreshAll();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshAll() async {
    _locations = await _db.getAllLocations();
    _items = await _db.getAllItems();
    _trashedItems = await _db.getTrashedItems();
    _tags = await _db.getAllTags();
    _borrowers = await _db.getAllBorrowers();
    _borrowRecords = await _db.getBorrowRecords();
    _searchResults = await _db.searchItems(_searchQuery);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _db.setSetting('theme_mode', mode.name);
    notifyListeners();
  }

  ThemeMode _parseThemeMode(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  // ---------------------------------------------------------------------------
  // Locations
  // ---------------------------------------------------------------------------

  List<HouseholdLocation> childLocationsOf(int? parentId) {
    return _locations.where((l) => l.parentId == parentId).toList();
  }

  String breadcrumbFor(int? locationId) {
    return _db.buildBreadcrumb(locationId, locationById);
  }

  int itemCountInSubtree(int locationId) {
    final ids = _db.collectSubtreeIds(locationId, _locations);
    return _items.where((d) => ids.contains(d.item.locationId)).length;
  }

  List<ItemDetails> itemsDirectlyIn(int? locationId) {
    return _items.where((d) => d.item.locationId == locationId).toList();
  }

  Future<int> createLocation({
    required String name,
    required LocationType type,
    int? parentId,
    String colorHex = '#0F766E',
    String notes = '',
  }) async {
    final id = await _db.createLocation(
      name: name,
      type: type,
      parentId: parentId,
      colorHex: colorHex,
      notes: notes,
    );
    await refreshAll();
    return id;
  }

  Future<void> updateLocation(HouseholdLocation location) async {
    await _db.updateLocation(location);
    await refreshAll();
  }

  Future<void> deleteLocation(
    int locationId, {
    int? reassignToLocationId,
  }) async {
    await _db.deleteLocation(
      locationId,
      reassignToLocationId: reassignToLocationId,
    );
    await refreshAll();
  }

  // ---------------------------------------------------------------------------
  // Items & Search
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
    List<String> pickedPhotoPaths = const [],
    List<int> removePhotoIds = const [],
  }) async {
    final privatePaths = <String>[];
    for (final src in pickedPhotoPaths) {
      privatePaths.add(await _photoStorage.importPhoto(src));
    }

    // Collect old photo paths to remove after DB succeeds
    final pathsToDelete = <String>[];
    if (id != null && removePhotoIds.isNotEmpty) {
      final existing = await _db.getItemDetails(id);
      if (existing != null) {
        for (final photo in existing.photos) {
          if (photo.id != null && removePhotoIds.contains(photo.id)) {
            pathsToDelete.add(photo.filePath);
          }
        }
      }
    }

    final savedId = await _db.saveItem(
      id: id,
      name: name,
      aliases: aliases,
      quantity: quantity,
      category: category,
      notes: notes,
      locationId: locationId,
      isPinned: isPinned,
      tags: tags,
      newPhotoPaths: privatePaths,
      removePhotoIds: removePhotoIds,
    );

    for (final p in pathsToDelete) {
      await _photoStorage.deletePhotoFile(p);
    }

    await refreshAll();
    return savedId;
  }

  Future<void> moveItem({
    required int itemId,
    required int? newLocationId,
  }) async {
    final label = breadcrumbFor(newLocationId);
    await _db.moveItem(
      itemId: itemId,
      newLocationId: newLocationId,
      locationLabel: label,
    );
    await refreshAll();
  }

  Future<void> togglePin(int itemId, bool isPinned) async {
    await _db.togglePin(itemId, isPinned);
    await refreshAll();
  }

  Future<void> softDeleteItem(int itemId) async {
    await _db.softDeleteItem(itemId);
    await refreshAll();
  }

  Future<void> restoreItem(int itemId) async {
    await _db.restoreItem(itemId);
    await refreshAll();
  }

  Future<void> permanentlyDeleteItem(int itemId) async {
    final paths = await _db.permanentlyDeleteItem(itemId);
    for (final p in paths) {
      await _photoStorage.deletePhotoFile(p);
    }
    await refreshAll();
  }

  Future<ItemDetails?> fetchItemDetails(int itemId) {
    return _db.getItemDetails(itemId);
  }

  Future<List<ItemEvent>> fetchItemEvents(int itemId) {
    return _db.getItemEvents(itemId);
  }

  Future<void> updateSearchQuery(SearchQuery query) async {
    _searchQuery = query;
    _searchResults = await _db.searchItems(_searchQuery);
    notifyListeners();
  }

  Future<void> resetSearchFilters() async {
    _searchQuery = const SearchQuery();
    _searchResults = await _db.searchItems(_searchQuery);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Photo Markers
  // ---------------------------------------------------------------------------

  Future<void> addPhotoMarker({
    required int photoId,
    required double x,
    required double y,
    required String label,
    String note = '',
    String colorHex = '#EF4444',
  }) async {
    await _db.addPhotoMarker(
      photoId: photoId,
      x: x,
      y: y,
      label: label,
      note: note,
      colorHex: colorHex,
    );
    await refreshAll();
  }

  Future<void> updatePhotoMarker(PhotoMarker marker) async {
    await _db.updatePhotoMarker(marker);
    await refreshAll();
  }

  Future<void> deletePhotoMarker(int markerId) async {
    await _db.deletePhotoMarker(markerId);
    await refreshAll();
  }

  // ---------------------------------------------------------------------------
  // Borrowers & Checkout / Return
  // ---------------------------------------------------------------------------

  Future<int> createBorrower({
    required String name,
    String phone = '',
    String relationship = '',
    String notes = '',
  }) async {
    final id = await _db.createBorrower(
      name: name,
      phone: phone,
      relationship: relationship,
      notes: notes,
    );
    await refreshAll();
    return id;
  }

  Future<void> updateBorrower(Borrower borrower) async {
    await _db.updateBorrower(borrower);
    await refreshAll();
  }

  Future<void> deleteBorrower(int borrowerId) async {
    await _db.deleteBorrower(borrowerId);
    await refreshAll();
  }

  Future<int> checkoutItem({
    required int itemId,
    required int borrowerId,
    int quantity = 1,
    DateTime? dueAt,
    String notes = '',
  }) async {
    final id = await _db.checkoutItem(
      itemId: itemId,
      borrowerId: borrowerId,
      quantity: quantity,
      dueAt: dueAt,
      notes: notes,
    );
    await refreshAll();
    return id;
  }

  Future<void> returnBorrowRecord({
    required int recordId,
    String returnNotes = '',
  }) async {
    await _db.returnBorrowRecord(
      recordId: recordId,
      returnNotes: returnNotes,
    );
    await refreshAll();
  }

  Future<List<BorrowRecord>> borrowHistoryForItem(int itemId) {
    return _db.getBorrowRecords(itemId: itemId);
  }

  Future<List<BorrowRecord>> borrowHistoryForBorrower(int borrowerId) {
    return _db.getBorrowRecords(borrowerId: borrowerId);
  }

  // ---------------------------------------------------------------------------
  // Backup & Sample Data
  // ---------------------------------------------------------------------------

  Future<File> exportBackup({String? destinationPath}) {
    return _backupService.exportBackupZip(destinationPath: destinationPath);
  }

  Future<BackupPreview> inspectBackup(String filePath) {
    return _backupService.inspectBackupFile(filePath);
  }

  Future<void> restoreBackup(String filePath) async {
    await _backupService.restoreBackupFile(filePath);
    final modeStr = await _db.getSetting('theme_mode');
    _themeMode = _parseThemeMode(modeStr);
    await refreshAll();
  }

  Future<void> loadDemoHousehold() async {
    final hallwayId = await _db.createLocation(
      name: 'Entry Hallway',
      type: LocationType.room,
      colorHex: '#0F766E',
      notes: 'Main entrance area',
    );
    final keyCabinetId = await _db.createLocation(
      name: 'Wall Key Cabinet',
      type: LocationType.cabinet,
      parentId: hallwayId,
      colorHex: '#D97706',
    );
    final kitchenId = await _db.createLocation(
      name: 'Kitchen',
      type: LocationType.room,
      colorHex: '#2563EB',
    );
    final pantryCupboardId = await _db.createLocation(
      name: 'Pantry Cupboard',
      type: LocationType.cupboard,
      parentId: kitchenId,
      colorHex: '#2563EB',
    );
    final topDrawerId = await _db.createLocation(
      name: 'Top Utility Drawer',
      type: LocationType.drawer,
      parentId: pantryCupboardId,
      colorHex: '#7C3AED',
    );
    final studyId = await _db.createLocation(
      name: 'Home Study',
      type: LocationType.room,
      colorHex: '#059669',
    );
    final safeBoxId = await _db.createLocation(
      name: 'Fireproof Document Box',
      type: LocationType.box,
      parentId: studyId,
      colorHex: '#DC2626',
    );

    await _db.saveItem(
      name: 'Spare Front Door Keys',
      aliases: 'house key, entrance spare',
      quantity: 2,
      category: 'Keys',
      notes: 'Brass Schlage keys with blue rubber cap',
      locationId: keyCabinetId,
      isPinned: true,
      tags: ['urgent', 'spare'],
    );
    await _db.saveItem(
      name: 'Passport & Birth Certificates',
      aliases: 'travel docs, id folder',
      quantity: 3,
      category: 'Documents',
      notes: 'Inside clear waterproof sleeve',
      locationId: safeBoxId,
      isPinned: true,
      tags: ['important', 'travel'],
    );
    final drillId = await _db.saveItem(
      name: 'Cordless Drill Kit',
      aliases: 'power drill, driver',
      quantity: 1,
      category: 'Tools',
      notes: '18V battery + charger + bit case',
      locationId: topDrawerId,
      tags: ['diy', 'garage'],
    );
    final neighborId = await _db.createBorrower(
      name: 'Alex Morgan',
      phone: '555-0148',
      relationship: 'Neighbor',
      notes: 'House #14 next door',
    );
    await _db.checkoutItem(
      itemId: drillId,
      borrowerId: neighborId,
      quantity: 1,
      borrowedAt: DateTime.now().subtract(const Duration(days: 5)),
      dueAt: DateTime.now().subtract(const Duration(days: 1)),
      notes: 'Hanging bookshelf brackets',
    );

    await refreshAll();
  }
}
