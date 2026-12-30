import 'borrower.dart';
import 'item_photo.dart';

class StoredItem {
  const StoredItem({
    this.id,
    required this.name,
    this.aliases = '',
    this.quantity = 1,
    this.category = 'Other',
    this.notes = '',
    this.locationId,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final int? id;
  final String name;
  final String aliases;
  final int quantity;
  final String category;
  final String notes;
  final int? locationId;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  List<String> get aliasList => aliases
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  StoredItem copyWith({
    int? id,
    String? name,
    String? aliases,
    int? quantity,
    String? category,
    String? notes,
    int? locationId,
    bool clearLocation = false,
    bool? isPinned,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return StoredItem(
      id: id ?? this.id,
      name: name ?? this.name,
      aliases: aliases ?? this.aliases,
      quantity: quantity ?? this.quantity,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      locationId: clearLocation ? null : (locationId ?? this.locationId),
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'aliases': aliases,
        'quantity': quantity,
        'category': category,
        'notes': notes,
        'location_id': locationId,
        'is_pinned': isPinned ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'deleted_at': deletedAt?.toIso8601String(),
      };

  factory StoredItem.fromMap(Map<String, Object?> map) {
    return StoredItem(
      id: map['id'] as int?,
      name: map['name'] as String,
      aliases: (map['aliases'] as String?) ?? '',
      quantity: (map['quantity'] as int?) ?? 1,
      category: (map['category'] as String?) ?? 'Other',
      notes: (map['notes'] as String?) ?? '',
      locationId: map['location_id'] as int?,
      isPinned: ((map['is_pinned'] as int?) ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      deletedAt: map['deleted_at'] != null
          ? DateTime.parse(map['deleted_at'] as String)
          : null,
    );
  }
}

class ItemEvent {
  const ItemEvent({
    this.id,
    required this.itemId,
    required this.eventType,
    required this.description,
    required this.createdAt,
  });

  final int? id;
  final int itemId;
  final String eventType;
  final String description;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'item_id': itemId,
        'event_type': eventType,
        'description': description,
        'created_at': createdAt.toIso8601String(),
      };

  factory ItemEvent.fromMap(Map<String, Object?> map) {
    return ItemEvent(
      id: map['id'] as int?,
      itemId: map['item_id'] as int,
      eventType: map['event_type'] as String,
      description: map['description'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class ItemDetails {
  const ItemDetails({
    required this.item,
    required this.tags,
    required this.photos,
    required this.markersByPhoto,
    required this.activeBorrows,
    required this.locationBreadcrumb,
  });

  final StoredItem item;
  final List<String> tags;
  final List<ItemPhoto> photos;
  final Map<int, List<PhotoMarker>> markersByPhoto;
  final List<BorrowRecord> activeBorrows;
  final String locationBreadcrumb;

  int get borrowedQuantity =>
      activeBorrows.fold<int>(0, (sum, r) => sum + r.quantity);

  int get availableQuantity =>
      (item.quantity - borrowedQuantity).clamp(0, item.quantity);

  bool get isBorrowed => activeBorrows.isNotEmpty;
  bool get isOverdue => activeBorrows.any((r) => r.isOverdue);

  String? get primaryPhotoPath =>
      photos.isNotEmpty ? photos.first.filePath : null;
}
