import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../core/utils/date_formatter.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/item_card.dart';
import 'item_detail_screen.dart';
import 'item_form_screen.dart';
import 'location_detail_screen.dart';
import 'settings_backup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.provider,
    required this.onNavigateTab,
  });

  final KeyKeeperProvider provider;
  final void Function(int tabIndex, {bool focusOverdue}) onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = provider.items;
    final rooms = provider.childLocationsOf(null);
    final activeBorrows = provider.activeBorrows;
    final overdueBorrows = provider.overdueBorrows;
    final pinned = provider.pinnedItems;
    final recent = provider.recentItems;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.vpn_key_rounded, color: Colors.white, size: 19),
            ),
            const SizedBox(width: 10),
            const Text('KeyKeeper'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings & Backup',
            icon: const Icon(Icons.tune_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsBackupScreen(provider: provider),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.refreshAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            // Instant Search Entry
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onNavigateTab(2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Search items, aliases, rooms, tags...',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Offline',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Overdue alert banner
            if (overdueBorrows.isNotEmpty) ...[
              Card(
                color: scheme.errorContainer,
                child: ListTile(
                  leading: Icon(Icons.warning_amber_rounded, color: scheme.error),
                  title: Text(
                    '${overdueBorrows.length} overdue item(s)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: scheme.onErrorContainer,
                    ),
                  ),
                  subtitle: Text(
                    'Tap to review overdue loans and mark returns',
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                  trailing: Icon(Icons.chevron_right, color: scheme.onErrorContainer),
                  onTap: () => onNavigateTab(3, focusOverdue: true),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // KPI Summary Cards
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.85,
              children: [
                _KpiCard(
                  label: 'Total Items',
                  value: '${items.length}',
                  icon: Icons.inventory_2_outlined,
                  color: scheme.primary,
                  onTap: () => onNavigateTab(2),
                ),
                _KpiCard(
                  label: 'Locations',
                  value: '${provider.locations.length}',
                  icon: Icons.meeting_room_outlined,
                  color: const Color(0xFF2563EB),
                  onTap: () => onNavigateTab(1),
                ),
                _KpiCard(
                  label: 'Borrowed Out',
                  value: '${activeBorrows.length}',
                  icon: Icons.handshake_outlined,
                  color: const Color(0xFFD97706),
                  onTap: () => onNavigateTab(3),
                ),
                _KpiCard(
                  label: 'Overdue',
                  value: '${overdueBorrows.length}',
                  icon: Icons.schedule_outlined,
                  color: overdueBorrows.isEmpty
                      ? const Color(0xFF059669)
                      : scheme.error,
                  onTap: () => onNavigateTab(3, focusOverdue: true),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Quick Actions
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilledButton.icon(
                    onPressed: () => _openAddItem(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Item'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => onNavigateTab(1),
                    icon: const Icon(Icons.account_tree_outlined),
                    label: const Text('Browse Rooms'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SettingsBackupScreen(provider: provider),
                        ),
                      );
                    },
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Backup'),
                  ),
                ],
              ),
            ),

            // Onboarding welcome card when household is empty
            if (items.isEmpty && provider.locations.isEmpty) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome to KeyKeeper',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Keep track of spare keys, documents, tools, and borrowed items completely offline on your device. Start by adding a room or item, or load sample household data to explore.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _openAddItem(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Add First Item'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => provider.loadDemoHousehold(),
                            icon: const Icon(Icons.auto_awesome_outlined),
                            label: const Text('Load Sample Household'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Rooms quick strip
            if (rooms.isNotEmpty) ...[
              const SizedBox(height: 20),
              _SectionHeader(
                title: 'Rooms',
                actionLabel: 'See all',
                onAction: () => onNavigateTab(1),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: rooms.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (ctx, i) {
                    final room = rooms[i];
                    final color = LocationVisuals.fromHex(room.colorHex);
                    final count = provider.itemCountInSubtree(room.id!);
                    return SizedBox(
                      width: 148,
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LocationDetailScreen(
                                  provider: provider,
                                  locationId: room.id!,
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(room.type.defaultIcon, color: color, size: 20),
                                    const Spacer(),
                                    Text(
                                      '$count',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: color,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  room.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Pinned Items
            if (pinned.isNotEmpty) ...[
              const SizedBox(height: 20),
              _SectionHeader(title: 'Pinned Essentials (${pinned.length})'),
              const SizedBox(height: 8),
              for (final item in pinned) ...[
                ItemCard(
                  details: item,
                  onTap: () => _openDetail(context, item.item.id!),
                ),
                const SizedBox(height: 8),
              ],
            ],

            // Active Borrows preview
            if (activeBorrows.isNotEmpty) ...[
              const SizedBox(height: 16),
              _SectionHeader(
                title: 'Currently Borrowed',
                actionLabel: 'Manage',
                onAction: () => onNavigateTab(3),
              ),
              const SizedBox(height: 8),
              for (final rec in activeBorrows.take(3)) ...[
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (rec.isOverdue
                              ? scheme.error
                              : const Color(0xFFD97706))
                          .withValues(alpha: 0.14),
                      child: Icon(
                        rec.isOverdue ? Icons.warning_amber : Icons.person_outline,
                        color: rec.isOverdue
                            ? scheme.error
                            : const Color(0xFFD97706),
                      ),
                    ),
                    title: Text(
                      rec.itemName ?? 'Item #${rec.itemId}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${rec.borrowerName ?? 'Borrower'} · ${DateFormatter.dueStatusLabel(rec.dueAt)}',
                    ),
                    trailing: TextButton(
                      onPressed: () =>
                          provider.returnBorrowRecord(recordId: rec.id!),
                      child: const Text('Return'),
                    ),
                    onTap: () => _openDetail(context, rec.itemId),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],

            // Recently Updated Items
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 16),
              _SectionHeader(
                title: 'Recently Updated',
                actionLabel: 'All items',
                onAction: () => onNavigateTab(2),
              ),
              const SizedBox(height: 8),
              for (final item in recent) ...[
                ItemCard(
                  details: item,
                  onTap: () => _openDetail(context, item.item.id!),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'home_add_item_fab',
        onPressed: () => _openAddItem(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
    );
  }

  void _openAddItem(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemFormScreen(provider: provider),
      ),
    );
  }

  void _openDetail(BuildContext context, int itemId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemDetailScreen(provider: provider, itemId: itemId),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}
