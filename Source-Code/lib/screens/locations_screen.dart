import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../models/location.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/item_card.dart';
import 'item_detail_screen.dart';
import 'location_detail_screen.dart';

class LocationsScreen extends StatelessWidget {
  const LocationsScreen({super.key, required this.provider});

  final KeyKeeperProvider provider;

  @override
  Widget build(BuildContext context) {
    final rooms = provider.childLocationsOf(null);
    final unassigned = provider.itemsDirectlyIn(null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Locations'),
        actions: [
          IconButton(
            tooltip: 'Add Room',
            icon: const Icon(Icons.add_home_outlined),
            onPressed: () => showLocationFormDialog(context, provider: provider),
          ),
        ],
      ),
      body: rooms.isEmpty && unassigned.isEmpty
          ? EmptyStateWidget(
              icon: Icons.meeting_room_outlined,
              title: 'No rooms yet',
              subtitle:
                  'Organize your home into Rooms, Cupboards, Drawers, and Boxes so you always know where things live.',
              actionLabel: 'Create First Room',
              onAction: () => showLocationFormDialog(context, provider: provider),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                if (rooms.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Rooms & Storage Areas (${rooms.length})',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  for (final room in rooms) ...[
                    _LocationCard(
                      provider: provider,
                      location: room,
                      onOpen: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => LocationDetailScreen(
                              provider: provider,
                              locationId: room.id!,
                            ),
                          ),
                        );
                      },
                      onEdit: () => showLocationFormDialog(
                        context,
                        provider: provider,
                        existing: room,
                      ),
                      onDelete: () => confirmDeleteLocation(
                        context,
                        provider: provider,
                        location: room,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                if (unassigned.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Unassigned Items (${unassigned.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  for (final item in unassigned) ...[
                    ItemCard(
                      details: item,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ItemDetailScreen(
                              provider: provider,
                              itemId: item.item.id!,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'locations_add_room_fab',
        onPressed: () => showLocationFormDialog(context, provider: provider),
        icon: const Icon(Icons.add),
        label: const Text('New Room'),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.provider,
    required this.location,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final KeyKeeperProvider provider;
  final HouseholdLocation location;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = LocationVisuals.fromHex(location.colorHex);
    final subCount = provider.childLocationsOf(location.id).length;
    final itemCount = provider.itemCountInSubtree(location.id!);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(location.type.defaultIcon, color: color),
        ),
        title: Text(
          location.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${location.type.label} · $subCount sub-location(s) · $itemCount item(s)',
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) {
            if (v == 'edit') onEdit();
            if (v == 'delete') onDelete();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
        onTap: onOpen,
      ),
    );
  }
}

Future<void> showLocationFormDialog(
  BuildContext context, {
  required KeyKeeperProvider provider,
  HouseholdLocation? existing,
  int? defaultParentId,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  var selectedType = existing?.type ??
      (defaultParentId == null ? LocationType.room : LocationType.cupboard);
  var selectedColor = existing?.colorHex ?? LocationVisuals.toHex(LocationVisuals.palette.first);
  String? error;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(
          existing != null
              ? 'Edit ${existing.name}'
              : (defaultParentId == null ? 'Add Room' : 'Add Sub-Location'),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Location Name *',
                  hintText: 'e.g. Living Room, Upper Cupboard',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<LocationType>(
                value: selectedType,
                decoration: const InputDecoration(labelText: 'Container Type'),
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
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'e.g. Left side of hallway',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final color in LocationVisuals.palette)
                    GestureDetector(
                      onTap: () => setDialogState(
                        () => selectedColor = LocationVisuals.toHex(color),
                      ),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selectedColor == LocationVisuals.toHex(color)
                                ? Theme.of(ctx).colorScheme.onSurface
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                if (existing == null) {
                  await provider.createLocation(
                    name: nameCtrl.text,
                    type: selectedType,
                    parentId: defaultParentId,
                    colorHex: selectedColor,
                    notes: notesCtrl.text,
                  );
                } else {
                  await provider.updateLocation(
                    existing.copyWith(
                      name: nameCtrl.text,
                      type: selectedType,
                      colorHex: selectedColor,
                      notes: notesCtrl.text,
                    ),
                  );
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              } catch (e) {
                setDialogState(() => error = e.toString());
              }
            },
            child: Text(existing == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmDeleteLocation(
  BuildContext context, {
  required KeyKeeperProvider provider,
  required HouseholdLocation location,
}) async {
  final subCount = provider.childLocationsOf(location.id).length;
  final directItems = provider.itemsDirectlyIn(location.id).length;
  final ok = await showConfirmDialog(
    context,
    title: 'Delete "${location.name}"?',
    message:
        'This location has $subCount sub-location(s) and $directItems direct item(s). Any sub-locations will move up one level and items will become Unassigned.',
    confirmLabel: 'Delete',
    isDestructive: true,
  );
  if (ok) {
    await provider.deleteLocation(location.id!);
  }
  return ok;
}
