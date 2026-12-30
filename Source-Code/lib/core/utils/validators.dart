class ValidationException implements Exception {
  ValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class Validators {
  static String requireNonEmpty(String? value, String fieldName) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      throw ValidationException('$fieldName cannot be empty.');
    }
    return trimmed;
  }

  static int requirePositiveInt(int value, String fieldName, {int max = 999999}) {
    if (value < 1) {
      throw ValidationException('$fieldName must be at least 1.');
    }
    if (value > max) {
      throw ValidationException('$fieldName cannot exceed $max.');
    }
    return value;
  }

  static double requireNormalizedCoord(double value, String axis) {
    if (value.isNaN || value < 0.0 || value > 1.0) {
      throw ValidationException('Marker $axis coordinate must be between 0.0 and 1.0.');
    }
    return value;
  }

  static List<String> parseTags(String raw) {
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }

  /// Ensures moving [locationId] under [newParentId] cannot create a cycle.
  static void validateLocationParent({
    required int? locationId,
    required int? newParentId,
    required Map<int, int?> parentMap,
  }) {
    if (locationId == null || newParentId == null) return;
    if (locationId == newParentId) {
      throw ValidationException('A location cannot be placed inside itself.');
    }
    int? cursor = newParentId;
    final visited = <int>{};
    while (cursor != null) {
      if (cursor == locationId) {
        throw ValidationException(
          'Cannot move a location inside one of its own sub-locations.',
        );
      }
      if (!visited.add(cursor)) break;
      cursor = parentMap[cursor];
    }
  }
}
