import 'package:flutter/material.dart';

enum LocationType {
  room('room', 'Room', Icons.meeting_room_outlined),
  cupboard('cupboard', 'Cupboard', Icons.kitchen_outlined),
  drawer('drawer', 'Drawer', Icons.inbox_outlined),
  shelf('shelf', 'Shelf', Icons.shelves),
  box('box', 'Box / Bin', Icons.inventory_2_outlined),
  cabinet('cabinet', 'Cabinet', Icons.door_sliding_outlined),
  other('other', 'Other', Icons.place_outlined);

  const LocationType(this.key, this.label, this.defaultIcon);
  final String key;
  final String label;
  final IconData defaultIcon;

  static LocationType fromKey(String? value) {
    return LocationType.values.firstWhere(
      (e) => e.key == value,
      orElse: () => LocationType.other,
    );
  }
}

class AppCategories {
  static const List<CategorySpec> all = [
    CategorySpec('Keys', Icons.vpn_key_outlined, Color(0xFFD97706)),
    CategorySpec('Documents', Icons.description_outlined, Color(0xFF2563EB)),
    CategorySpec('Electronics', Icons.devices_outlined, Color(0xFF7C3AED)),
    CategorySpec('Tools', Icons.handyman_outlined, Color(0xFF059669)),
    CategorySpec('Medicine', Icons.medical_services_outlined, Color(0xFFDC2626)),
    CategorySpec('Valuables', Icons.diamond_outlined, Color(0xFFDB2777)),
    CategorySpec('Kitchen', Icons.restaurant_outlined, Color(0xFFEA580C)),
    CategorySpec('Clothing', Icons.checkroom_outlined, Color(0xFF0891B2)),
    CategorySpec('Seasonal', Icons.ac_unit_outlined, Color(0xFF4F46E5)),
    CategorySpec('Other', Icons.category_outlined, Color(0xFF64748B)),
  ];

  static CategorySpec byName(String? name) {
    return all.firstWhere(
      (c) => c.name.toLowerCase() == (name ?? '').toLowerCase(),
      orElse: () => all.last,
    );
  }
}

class CategorySpec {
  const CategorySpec(this.name, this.icon, this.color);
  final String name;
  final IconData icon;
  final Color color;
}

class LocationVisuals {
  static const List<Color> palette = [
    Color(0xFF0F766E), // Teal
    Color(0xFF2563EB), // Blue
    Color(0xFFD97706), // Amber
    Color(0xFF7C3AED), // Violet
    Color(0xFF059669), // Emerald
    Color(0xFFDC2626), // Red
    Color(0xFFDB2777), // Pink
    Color(0xFF475569), // Slate
  ];

  static const List<String> markerColors = [
    '#EF4444', // Red
    '#F59E0B', // Amber
    '#10B981', // Emerald
    '#3B82F6', // Blue
    '#8B5CF6', // Violet
    '#EC4899', // Pink
  ];

  static Color fromHex(String? hex, {Color fallback = const Color(0xFF0F766E)}) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceFirst('#', '');
    final parsed = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return parsed != null ? Color(parsed) : fallback;
  }

  static String toHex(Color color) {
    final argb = color.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
