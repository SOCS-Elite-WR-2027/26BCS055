import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../models/location.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/empty_state.dart';
import '../widgets/item_card.dart';
import 'item_detail_screen.dart';
import 'item_form_screen.dart';
import 'locations_screen.dart';

class LocationDetailScreen extends StatelessWidget {
  const LocationDetailScreen({
    super.key,
    required this.provider,
    required this.locationId,
  });

  final KeyKeeperProvider provider;
  final int locationId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) {
        final location = provider.locationById[locationId];
        if (location == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Location')),
            body: const Center(child: Text('Location no longer exists.')),
          );
        }

        final children = provider.childLocationsOf(locationId);
        final items = provider.itemsDirectlyIn(locationId);
        final breadcrumb = provider.breadcrumbFor(locationId);
        final color = LocationVisuals.fromHex(location.colorHex);

        return Scaffold(
          appBar: AppBar(
            title: Text(location.name),
            actions: [
              IconButton(
                tooltip: 'Edit Location',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showLocationFormDialog(
                  context,
                  provider: provider,
                  existing: location,
                ),
              ),
              IconButton(
                tooltip: 'Delete Location',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final deleted = await confirmDeleteLocation(
                    context,
                    provider: provider,
                    location: location,
                  );
                  if (deleted && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              // Breadcrumb & header card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(location.type.defaultIcon, color: color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              breadcrumb,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${location.type.label} · ${children.length} inside · ${items.length} direct item(s)',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            if (location.notes.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                location.notes,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Quick add actions
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => showLocationFormDialog(
                        context,
                        provider: provider,
                        defaultParentId: locationId,
                      ),
                      icon: const Icon(Icons.create_new_folder_outlined),
                      label: const Text('Add Sub-Location'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ItemFormScreen(
                              provider: provider,
                              initialLocationId: locationId,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Item Here'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              if (children.isEmpty && items.isEmpty)
                EmptyStateWidget(
                  icon: Icons.inbox_outlined,
                  title: 'Nothing inside "${location.name}" yet',
                  subtitle:
                      'Add a sub-container (like a Cupboard or Drawer) or store items directly here.',
                )
              else ...[
                if (children.isNotEmpty) ...[
                  Text(
                    'Inside ${location.name} (${children.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  for (final HouseholdLocation child in children) ...[
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: LocationVisuals.fromHex(child.colorHex)
                              .withValues(alpha: 0.14),
                          child: Icon(
                            child.type.defaultIcon,
                            color: LocationVisuals.fromHex(child.colorHex),
                          ),
                        ),
                        title: Text(
                          child.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${child.type.label} · ${provider.itemCountInSubtree(child.id!)} item(s)',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => LocationDetailScreen(
                                provider: provider,
                                locationId: child.id!,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 12),
                ],
                if (items.isNotEmpty) ...[
                  Text(
                    'Items Stored Directly Here (${items.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  for (final item in items) ...[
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
            ],
          ),
        );
      },
    );
  }
}
