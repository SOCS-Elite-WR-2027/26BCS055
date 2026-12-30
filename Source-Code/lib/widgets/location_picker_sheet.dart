import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../models/location.dart';
import '../providers/keykeeper_provider.dart';

/// Hierarchical location picker (Room > Cupboard > Drawer ...) that also
/// allows creating a new room or sub-location inline.
class LocationPickerSheet extends StatefulWidget {
  const LocationPickerSheet({
    super.key,
    required this.provider,
    this.selectedLocationId,
    this.allowUnassigned = true,
    this.title = 'Choose Location',
  });

  final KeyKeeperProvider provider;
  final int? selectedLocationId;
  final bool allowUnassigned;
  final String title;

  static Future<int?> show(
    BuildContext context, {
    required KeyKeeperProvider provider,
    int? selectedLocationId,
    bool allowUnassigned = true,
    String title = 'Choose Location',
  }) {
    return showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => LocationPickerSheet(
        provider: provider,
        selectedLocationId: selectedLocationId,
        allowUnassigned: allowUnassigned,
        title: title,
      ),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  static const int _unassignedSentinel = -999999;
  int? _currentParentId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final children = widget.provider.childLocationsOf(_currentParentId);
    final currentLoc = _currentParentId != null
        ? widget.provider.locationById[_currentParentId]
        : null;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (ctx, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
              child: Row(
                children: [
                  if (_currentParentId != null)
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () {
                        setState(() {
                          _currentParentId = currentLoc?.parentId;
                        });
                      },
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (_currentParentId != null)
                          Text(
                            widget.provider.breadcrumbFor(_currentParentId),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _quickCreateLocation(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(_currentParentId == null ? 'New Room' : 'Add Inside'),
                  ),
                ],
              ),
            ),
            if (currentLoc != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).pop(currentLoc.id),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text('Select "${currentLoc.name}"'),
                  ),
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(12),
                children: [
                  if (widget.allowUnassigned && _currentParentId == null)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.help_outline),
                        title: const Text('Unassigned'),
                        subtitle: const Text('Store without a specific location'),
                        trailing: widget.selectedLocationId == null
                            ? Icon(Icons.check_circle, color: scheme.primary)
                            : null,
                        onTap: () =>
                            Navigator.of(context).pop(_unassignedSentinel),
                      ),
                    ),
                  if (children.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _currentParentId == null
                              ? 'No rooms yet. Tap "New Room" above to create one.'
                              : 'No sub-locations inside ${currentLoc?.name ?? 'this spot'}.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    for (final loc in children)
                      _LocationRow(
                        location: loc,
                        subCount: widget.provider.childLocationsOf(loc.id).length,
                        isSelected: loc.id == widget.selectedLocationId,
                        onSelect: () => Navigator.of(context).pop(loc.id),
                        onDrillIn: () => setState(() => _currentParentId = loc.id),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _quickCreateLocation(BuildContext context) async {
    final nameCtrl = TextEditingController();
    var selectedType =
        _currentParentId == null ? LocationType.room : LocationType.cupboard;
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            _currentParentId == null
                ? 'New Room'
                : 'New Sub-Location',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Kitchen, Top Drawer',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<LocationType>(
                value: selectedType,
                decoration: const InputDecoration(labelText: 'Type'),
                items: LocationType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Row(
                          children: [
                            Icon(t.defaultIcon, size: 18),
                            const SizedBox(width: 8),
                            Text(t.label),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedType = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (created == true && nameCtrl.text.trim().isNotEmpty) {
      await widget.provider.createLocation(
        name: nameCtrl.text.trim(),
        type: selectedType,
        parentId: _currentParentId,
      );
      if (mounted) setState(() {});
    }
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.location,
    required this.subCount,
    required this.isSelected,
    required this.onSelect,
    required this.onDrillIn,
  });

  final HouseholdLocation location;
  final int subCount;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onDrillIn;

  @override
  Widget build(BuildContext context) {
    final color = LocationVisuals.fromHex(location.colorHex);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(location.type.defaultIcon, color: color),
        ),
        title: Text(
          location.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          subCount > 0
              ? '${location.type.label} · $subCount inside'
              : location.type.label,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected)
              Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.primary,
              ),
            IconButton(
              tooltip: 'Open inside',
              icon: const Icon(Icons.chevron_right),
              onPressed: onDrillIn,
            ),
          ],
        ),
        onTap: onSelect,
      ),
    );
  }
}
