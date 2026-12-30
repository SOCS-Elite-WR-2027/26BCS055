import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../providers/keykeeper_provider.dart';
import '../services/database_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/item_card.dart';
import '../widgets/location_picker_sheet.dart';
import 'item_detail_screen.dart';
import 'item_form_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.provider});

  final KeyKeeperProvider provider;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.provider.searchQuery.text);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.provider.searchQuery;
    final results = widget.provider.searchResults;
    final hasActiveFilters = q.text.isNotEmpty ||
        q.category != null ||
        q.locationId != null ||
        q.tag != null ||
        q.borrowStatus != BorrowFilterStatus.all ||
        q.hasPhotoOnly ||
        q.pinnedOnly;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Inventory'),
        actions: [
          if (hasActiveFilters)
            TextButton(
              onPressed: () {
                _searchCtrl.clear();
                widget.provider.resetSearchFilters();
              },
              child: const Text('Reset'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search name, alias, tag, note, or location...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          widget.provider.updateSearchQuery(q.copyWith(text: ''));
                        },
                      )
                    : null,
              ),
              onChanged: (val) {
                widget.provider.updateSearchQuery(q.copyWith(text: val));
              },
            ),
          ),

          // Filter & Sort Chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                // Sort menu chip
                PopupMenuButton<ItemSortOption>(
                  onSelected: (sort) =>
                      widget.provider.updateSearchQuery(q.copyWith(sort: sort)),
                  itemBuilder: (_) => ItemSortOption.values
                      .map(
                        (s) => PopupMenuItem(value: s, child: Text(s.label)),
                      )
                      .toList(),
                  child: Chip(
                    avatar: const Icon(Icons.sort, size: 16),
                    label: Text(q.sort.label),
                  ),
                ),
                const SizedBox(width: 8),

                // Category filter
                PopupMenuButton<String?>(
                  onSelected: (cat) {
                    widget.provider.updateSearchQuery(
                      cat == null
                          ? q.copyWith(clearCategory: true)
                          : q.copyWith(category: cat),
                    );
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: null, child: Text('All Categories')),
                    for (final c in AppCategories.all)
                      PopupMenuItem(value: c.name, child: Text(c.name)),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.category_outlined, size: 16),
                    label: Text(q.category ?? 'Category'),
                  ),
                ),
                const SizedBox(width: 8),

                // Location filter
                ActionChip(
                  avatar: const Icon(Icons.place_outlined, size: 16),
                  label: Text(
                    q.locationId == null
                        ? 'Location'
                        : widget.provider.locationById[q.locationId]?.name ?? 'Location',
                  ),
                  onPressed: () async {
                    final picked = await LocationPickerSheet.show(
                      context,
                      provider: widget.provider,
                      selectedLocationId: q.locationId,
                      allowUnassigned: true,
                      title: 'Filter by Location',
                    );
                    if (picked == null) return;
                    if (picked == -999999) {
                      await widget.provider.updateSearchQuery(
                        q.copyWith(clearLocation: true),
                      );
                    } else {
                      await widget.provider.updateSearchQuery(
                        q.copyWith(locationId: picked),
                      );
                    }
                  },
                ),
                const SizedBox(width: 8),

                // Borrow status filter
                PopupMenuButton<BorrowFilterStatus>(
                  onSelected: (st) => widget.provider
                      .updateSearchQuery(q.copyWith(borrowStatus: st)),
                  itemBuilder: (_) => BorrowFilterStatus.values
                      .map((s) => PopupMenuItem(value: s, child: Text(s.label)))
                      .toList(),
                  child: Chip(
                    avatar: const Icon(Icons.handshake_outlined, size: 16),
                    label: Text(q.borrowStatus.label),
                  ),
                ),
                const SizedBox(width: 8),

                FilterChip(
                  label: const Text('Has Photo'),
                  selected: q.hasPhotoOnly,
                  onSelected: (v) =>
                      widget.provider.updateSearchQuery(q.copyWith(hasPhotoOnly: v)),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Pinned'),
                  selected: q.pinnedOnly,
                  onSelected: (v) =>
                      widget.provider.updateSearchQuery(q.copyWith(pinnedOnly: v)),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${results.length} item(s) found',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),

          Expanded(
            child: results.isEmpty
                ? EmptyStateWidget(
                    icon: Icons.search_off_outlined,
                    title: hasActiveFilters
                        ? 'No matching items'
                        : 'No items stored yet',
                    subtitle: hasActiveFilters
                        ? 'Try clearing filters or searching by an alias or location.'
                        : 'Add your first household item with a photo and location.',
                    actionLabel: hasActiveFilters ? 'Clear Filters' : 'Add Item',
                    onAction: () {
                      if (hasActiveFilters) {
                        _searchCtrl.clear();
                        widget.provider.resetSearchFilters();
                      } else {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ItemFormScreen(provider: widget.provider),
                          ),
                        );
                      }
                    },
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final item = results[i];
                      return ItemCard(
                        details: item,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ItemDetailScreen(
                                provider: widget.provider,
                                itemId: item.item.id!,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
