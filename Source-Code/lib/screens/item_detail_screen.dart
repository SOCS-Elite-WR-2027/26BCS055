import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/constants/categories.dart';
import '../core/utils/date_formatter.dart';
import '../models/borrower.dart';
import '../models/item.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/borrow_checkout_sheet.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/location_picker_sheet.dart';
import '../widgets/photo_marker_viewer.dart';
import 'item_form_screen.dart';
import 'location_detail_screen.dart';

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.provider,
    required this.itemId,
  });

  final KeyKeeperProvider provider;
  final int itemId;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final ImagePicker _picker = ImagePicker();
  int _photoIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.provider,
      builder: (context, _) {
        final match = widget.provider.items
            .where((d) => d.item.id == widget.itemId)
            .toList();

        if (match.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Item Details')),
            body: const Center(
              child: Text('Item was moved to Trash or removed.'),
            ),
          );
        }

        final details = match.first;
        final item = details.item;
        final cat = AppCategories.byName(item.category);
        final scheme = Theme.of(context).colorScheme;
        final photos = details.photos;
        final safeIdx =
            photos.isEmpty ? 0 : _photoIndex.clamp(0, photos.length - 1);

        return Scaffold(
          appBar: AppBar(
            title: Text(item.name),
            actions: [
              IconButton(
                tooltip: item.isPinned ? 'Unpin' : 'Pin item',
                icon: Icon(
                  item.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  color: item.isPinned ? scheme.primary : null,
                ),
                onPressed: () =>
                    widget.provider.togglePin(item.id!, !item.isPinned),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ItemFormScreen(
                        provider: widget.provider,
                        existing: details,
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Move to Trash',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _moveToTrash(context, item),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              // Photo + interactive region markers
              if (photos.isNotEmpty) ...[
                PhotoMarkerViewer(
                  photo: photos[safeIdx],
                  markers:
                      details.markersByPhoto[photos[safeIdx].id] ?? const [],
                  onAddMarker: (x, y, label, note, colorHex) async {
                    await widget.provider.addPhotoMarker(
                      photoId: photos[safeIdx].id!,
                      x: x,
                      y: y,
                      label: label,
                      note: note,
                      colorHex: colorHex,
                    );
                  },
                  onUpdateMarker: (marker) async {
                    await widget.provider.updatePhotoMarker(marker);
                  },
                  onDeleteMarker: (markerId) async {
                    await widget.provider.deletePhotoMarker(markerId);
                  },
                ),
                if (photos.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < photos.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Text('Photo ${i + 1}'),
                              selected: i == safeIdx,
                              onSelected: (_) => setState(() => _photoIndex = i),
                            ),
                          ),
                      ],
                    ),
                  ),
              ] else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: cat.color.withValues(alpha: 0.14),
                            child: Icon(cat.icon, color: cat.color, size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'No private photo yet',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'Add a photo to pinpoint items with region markers.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => _quickAddPhoto(context, details),
                            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                            label: const Text('Photo'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Primary details card
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Chip(
                                  avatar: Icon(cat.icon, size: 16, color: cat.color),
                                  label: Text(item.category),
                                ),
                                Chip(
                                  label: Text(
                                    'Qty: ${item.quantity} (${details.availableQuantity} available)',
                                  ),
                                ),
                                if (details.isOverdue)
                                  Chip(
                                    backgroundColor: scheme.errorContainer,
                                    label: Text(
                                      'Overdue',
                                      style: TextStyle(
                                        color: scheme.onErrorContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  )
                                else if (details.isBorrowed)
                                  Chip(
                                    backgroundColor:
                                        const Color(0xFFD97706).withValues(alpha: 0.16),
                                    label: Text(
                                      'Borrowed (${details.borrowedQuantity})',
                                      style: const TextStyle(
                                        color: Color(0xFFD97706),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (item.aliasList.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Also known as: ${item.aliasList.join(', ')}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                            if (details.tags.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: details.tags
                                    .map((t) => Chip(label: Text('#$t')))
                                    .toList(),
                              ),
                            ],
                            if (item.notes.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Notes',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(item.notes),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Location card + Move button
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          child: Icon(Icons.place_outlined, color: scheme.primary),
                        ),
                        title: const Text(
                          'Storage Location',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(details.locationBreadcrumb),
                        trailing: FilledButton.tonalIcon(
                          onPressed: () => _moveItem(context, details),
                          icon: const Icon(Icons.drive_file_move_outlined, size: 18),
                          label: const Text('Move'),
                        ),
                        onTap: item.locationId != null
                            ? () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => LocationDetailScreen(
                                      provider: widget.provider,
                                      locationId: item.locationId!,
                                    ),
                                  ),
                                );
                              }
                            : () => _moveItem(context, details),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Action row: Check Out / Return + Add Photo
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: details.availableQuantity > 0
                                ? () async {
                                    await BorrowCheckoutSheet.show(
                                      context,
                                      provider: widget.provider,
                                      itemDetails: details,
                                    );
                                  }
                                : null,
                            icon: const Icon(Icons.handshake_outlined),
                            label: Text(
                              details.availableQuantity > 0
                                  ? 'Check Out'
                                  : 'All Borrowed',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () => _quickAddPhoto(context, details),
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Add Photo'),
                        ),
                      ],
                    ),

                    // Active borrows for this item
                    if (details.activeBorrows.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Active Borrows',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      for (final rec in details.activeBorrows) ...[
                        Card(
                          child: ListTile(
                            title: Text(
                              '${rec.borrowerName ?? 'Borrower'} (Qty ${rec.quantity})',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              'Borrowed ${DateFormatter.formatDate(rec.borrowedAt)} · ${DateFormatter.dueStatusLabel(rec.dueAt)}',
                            ),
                            trailing: FilledButton.tonal(
                              onPressed: () => widget.provider
                                  .returnBorrowRecord(recordId: rec.id!),
                              child: const Text('Return'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],

                    // Borrow & Event History
                    const SizedBox(height: 20),
                    FutureBuilder<List<dynamic>>(
                      future: Future.wait([
                        widget.provider.borrowHistoryForItem(item.id!),
                        widget.provider.fetchItemEvents(item.id!),
                      ]),
                      builder: (ctx, snap) {
                        if (!snap.hasData) return const SizedBox.shrink();
                        final borrowHistory =
                            snap.data![0] as List<BorrowRecord>;
                        final events = snap.data![1] as List<ItemEvent>;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (borrowHistory.isNotEmpty) ...[
                              Text(
                                'Borrowing History (${borrowHistory.length})',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              for (final rec in borrowHistory)
                                Card(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  child: ListTile(
                                    dense: true,
                                    leading: Icon(
                                      rec.isReturned
                                          ? Icons.check_circle_outline
                                          : Icons.pending_outlined,
                                    ),
                                    title: Text(rec.borrowerName ?? 'Borrower'),
                                    subtitle: Text(
                                      rec.isReturned
                                          ? 'Borrowed ${DateFormatter.formatDate(rec.borrowedAt)} · Returned ${DateFormatter.formatDate(rec.returnedAt!)}'
                                          : 'Checked out ${DateFormatter.formatDate(rec.borrowedAt)} · ${DateFormatter.dueStatusLabel(rec.dueAt)}',
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 12),
                            ],
                            if (events.isNotEmpty) ...[
                              Text(
                                'Activity Log',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              for (final ev in events.take(8))
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.circle,
                                        size: 8,
                                        color: scheme.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text(ev.description)),
                                      Text(
                                        DateFormatter.relative(ev.createdAt),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _moveItem(BuildContext context, ItemDetails details) async {
    final picked = await LocationPickerSheet.show(
      context,
      provider: widget.provider,
      selectedLocationId: details.item.locationId,
      allowUnassigned: true,
      title: 'Move "${details.item.name}"',
    );
    if (picked == null) return;
    final newLocationId = picked == -999999 ? null : picked;
    await widget.provider.moveItem(
      itemId: details.item.id!,
      newLocationId: newLocationId,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Moved to ${widget.provider.breadcrumbFor(newLocationId)}',
          ),
        ),
      );
    }
  }

  Future<void> _quickAddPhoto(BuildContext context, ItemDetails details) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo with Camera'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final file = await _picker.pickImage(source: source, imageQuality: 85);
      if (file == null) return;
      await widget.provider.saveItem(
        id: details.item.id,
        name: details.item.name,
        aliases: details.item.aliases,
        quantity: details.item.quantity,
        category: details.item.category,
        notes: details.item.notes,
        locationId: details.item.locationId,
        isPinned: details.item.isPinned,
        tags: details.tags,
        pickedPhotoPaths: [file.path],
      );
      if (mounted) {
        setState(() => _photoIndex = details.photos.length);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add photo: $e')),
        );
      }
    }
  }

  Future<void> _moveToTrash(BuildContext context, StoredItem item) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Move "${item.name}" to Trash?',
      message: 'You can restore this item later from Settings > Trash.',
      confirmLabel: 'Move to Trash',
      isDestructive: true,
    );
    if (!ok) return;
    await widget.provider.softDeleteItem(item.id!);
    if (context.mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved "${item.name}" to Trash')),
      );
    }
  }
}
