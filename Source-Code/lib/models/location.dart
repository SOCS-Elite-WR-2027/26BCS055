import '../core/constants/categories.dart';

class HouseholdLocation {
  const HouseholdLocation({
    this.id,
    required this.name,
    required this.type,
    this.parentId,
    this.colorHex = '#0F766E',
    this.notes = '',
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final LocationType type;
  final int? parentId;
  final String colorHex;
  final String notes;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  HouseholdLocation copyWith({
    int? id,
    String? name,
    LocationType? type,
    int? parentId,
    bool clearParent = false,
    String? colorHex,
    String? notes,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return HouseholdLocation(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      parentId: clearParent ? null : (parentId ?? this.parentId),
      colorHex: colorHex ?? this.colorHex,
      notes: notes ?? this.notes,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type.key,
        'parent_id': parentId,
        'color_hex': colorHex,
        'notes': notes,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory HouseholdLocation.fromMap(Map<String, Object?> map) {
    return HouseholdLocation(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: LocationType.fromKey(map['type'] as String?),
      parentId: map['parent_id'] as int?,
      colorHex: (map['color_hex'] as String?) ?? '#0F766E',
      notes: (map['notes'] as String?) ?? '',
      sortOrder: (map['sort_order'] as int?) ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
