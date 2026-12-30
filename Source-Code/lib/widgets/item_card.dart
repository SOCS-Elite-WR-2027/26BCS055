import 'dart:io';
import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../models/item.dart';

class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.details,
    required this.onTap,
    this.trailing,
  });

  final ItemDetails details;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = details.item;
    final cat = AppCategories.byName(item.category);
    final photoPath = details.primaryPhotoPath;
    final hasFile = photoPath != null && File(photoPath).existsSync();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail or category icon badge
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: hasFile
                    ? Image.file(
                        File(photoPath),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            Icon(cat.icon, color: cat.color, size: 28),
                      )
                    : Icon(cat.icon, color: cat.color, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (item.isPinned) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.push_pin,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            details.locationBreadcrumb,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _StatusPill(
                          label: item.category,
                          color: cat.color,
                        ),
                        _StatusPill(
                          label: 'Qty ${item.quantity}',
                          color: scheme.secondary,
                        ),
                        if (details.isOverdue)
                          _StatusPill(
                            label: 'Overdue',
                            color: scheme.error,
                            filled: true,
                          )
                        else if (details.isBorrowed)
                          _StatusPill(
                            label:
                                'Borrowed (${details.borrowedQuantity})',
                            color: const Color(0xFFD97706),
                            filled: true,
                          ),
                        if (details.markersByPhoto.values.any((m) => m.isNotEmpty))
                          _StatusPill(
                            label: 'Markers',
                            color: scheme.primary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: filled ? Colors.white : color,
        ),
      ),
    );
  }
}
