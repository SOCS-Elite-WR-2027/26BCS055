class Borrower {
  const Borrower({
    this.id,
    required this.name,
    this.phone = '',
    this.relationship = '',
    this.notes = '',
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String phone;
  final String relationship;
  final String notes;
  final DateTime createdAt;

  Borrower copyWith({
    int? id,
    String? name,
    String? phone,
    String? relationship,
    String? notes,
    DateTime? createdAt,
  }) {
    return Borrower(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      relationship: relationship ?? this.relationship,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'relationship': relationship,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory Borrower.fromMap(Map<String, Object?> map) {
    return Borrower(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: (map['phone'] as String?) ?? '',
      relationship: (map['relationship'] as String?) ?? '',
      notes: (map['notes'] as String?) ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class BorrowRecord {
  const BorrowRecord({
    this.id,
    required this.itemId,
    required this.borrowerId,
    this.quantity = 1,
    required this.borrowedAt,
    this.dueAt,
    this.returnedAt,
    this.checkoutNotes = '',
    this.returnNotes = '',
    this.borrowerName,
    this.itemName,
  });

  final int? id;
  final int itemId;
  final int borrowerId;
  final int quantity;
  final DateTime borrowedAt;
  final DateTime? dueAt;
  final DateTime? returnedAt;
  final String checkoutNotes;
  final String returnNotes;

  // Optional joined display fields
  final String? borrowerName;
  final String? itemName;

  bool get isReturned => returnedAt != null;
  bool get isActive => returnedAt == null;

  bool get isOverdue {
    if (isReturned || dueAt == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueAt!.year, dueAt!.month, dueAt!.day);
    return dueDay.isBefore(today);
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'item_id': itemId,
        'borrower_id': borrowerId,
        'quantity': quantity,
        'borrowed_at': borrowedAt.toIso8601String(),
        'due_at': dueAt?.toIso8601String(),
        'returned_at': returnedAt?.toIso8601String(),
        'checkout_notes': checkoutNotes,
        'return_notes': returnNotes,
      };

  factory BorrowRecord.fromMap(Map<String, Object?> map) {
    return BorrowRecord(
      id: map['id'] as int?,
      itemId: map['item_id'] as int,
      borrowerId: map['borrower_id'] as int,
      quantity: (map['quantity'] as int?) ?? 1,
      borrowedAt: DateTime.parse(map['borrowed_at'] as String),
      dueAt: map['due_at'] != null ? DateTime.parse(map['due_at'] as String) : null,
      returnedAt: map['returned_at'] != null
          ? DateTime.parse(map['returned_at'] as String)
          : null,
      checkoutNotes: (map['checkout_notes'] as String?) ?? '',
      returnNotes: (map['return_notes'] as String?) ?? '',
      borrowerName: map['borrower_name'] as String?,
      itemName: map['item_name'] as String?,
    );
  }
}
