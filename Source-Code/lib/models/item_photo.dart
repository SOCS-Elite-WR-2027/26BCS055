class ItemPhoto {
  const ItemPhoto({
    this.id,
    required this.itemId,
    required this.filePath,
    this.caption = '',
    this.sortOrder = 0,
    required this.createdAt,
  });

  final int? id;
  final int itemId;
  final String filePath;
  final String caption;
  final int sortOrder;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'item_id': itemId,
        'file_path': filePath,
        'caption': caption,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
      };

  factory ItemPhoto.fromMap(Map<String, Object?> map) {
    return ItemPhoto(
      id: map['id'] as int?,
      itemId: map['item_id'] as int,
      filePath: map['file_path'] as String,
      caption: (map['caption'] as String?) ?? '',
      sortOrder: (map['sort_order'] as int?) ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class PhotoMarker {
  const PhotoMarker({
    this.id,
    required this.photoId,
    required this.x,
    required this.y,
    required this.label,
    this.note = '',
    this.colorHex = '#EF4444',
    required this.createdAt,
  });

  final int? id;
  final int photoId;
  final double x; // Normalized 0..1
  final double y; // Normalized 0..1
  final String label;
  final String note;
  final String colorHex;
  final DateTime createdAt;

  PhotoMarker copyWith({
    int? id,
    int? photoId,
    double? x,
    double? y,
    String? label,
    String? note,
    String? colorHex,
    DateTime? createdAt,
  }) {
    return PhotoMarker(
      id: id ?? this.id,
      photoId: photoId ?? this.photoId,
      x: x ?? this.x,
      y: y ?? this.y,
      label: label ?? this.label,
      note: note ?? this.note,
      colorHex: colorHex ?? this.colorHex,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'photo_id': photoId,
        'x': x,
        'y': y,
        'label': label,
        'note': note,
        'color_hex': colorHex,
        'created_at': createdAt.toIso8601String(),
      };

  factory PhotoMarker.fromMap(Map<String, Object?> map) {
    return PhotoMarker(
      id: map['id'] as int?,
      photoId: map['photo_id'] as int,
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      label: map['label'] as String,
      note: (map['note'] as String?) ?? '',
      colorHex: (map['color_hex'] as String?) ?? '#EF4444',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
