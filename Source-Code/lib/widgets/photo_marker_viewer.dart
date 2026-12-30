import 'dart:io';
import 'package:flutter/material.dart';
import '../core/constants/categories.dart';
import '../models/item_photo.dart';

/// Interactive photo viewer supporting optional manual photo-region markers.
/// Users can tap the image in "Add Marker" mode to pinpoint specific sub-items
/// or compartments, and tap existing markers to inspect or remove them.
class PhotoMarkerViewer extends StatefulWidget {
  const PhotoMarkerViewer({
    super.key,
    required this.photo,
    required this.markers,
    required this.onAddMarker,
    required this.onUpdateMarker,
    required this.onDeleteMarker,
  });

  final ItemPhoto photo;
  final List<PhotoMarker> markers;
  final Future<void> Function(
    double x,
    double y,
    String label,
    String note,
    String colorHex,
  ) onAddMarker;
  final Future<void> Function(PhotoMarker marker) onUpdateMarker;
  final Future<void> Function(int markerId) onDeleteMarker;

  @override
  State<PhotoMarkerViewer> createState() => _PhotoMarkerViewerState();
}

class _PhotoMarkerViewerState extends State<PhotoMarkerViewer> {
  bool _addingMarker = false;
  int? _selectedMarkerId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final file = File(widget.photo.filePath);
    final exists = file.existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _addingMarker
                      ? 'Tap anywhere on the photo to place a marker'
                      : '${widget.markers.length} region marker(s)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _addingMarker ? scheme.primary : scheme.onSurfaceVariant,
                    fontWeight: _addingMarker ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: exists
                    ? () => setState(() => _addingMarker = !_addingMarker)
                    : null,
                icon: Icon(_addingMarker ? Icons.close : Icons.add_location_alt_outlined, size: 18),
                label: Text(_addingMarker ? 'Cancel' : 'Add Marker'),
              ),
            ],
          ),
        ),
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _addingMarker
                    ? scheme.primary
                    : scheme.outlineVariant.withValues(alpha: 0.6),
                width: _addingMarker ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: exists
                ? LayoutBuilder(
                    builder: (ctx, constraints) {
                      return GestureDetector(
                        onTapUp: _addingMarker
                            ? (details) => _handleTap(
                                  ctx,
                                  details.localPosition,
                                  constraints.biggest,
                                )
                            : (_) => setState(() => _selectedMarkerId = null),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              file,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(Icons.broken_image_outlined, size: 48),
                              ),
                            ),
                            for (var i = 0; i < widget.markers.length; i++)
                              _buildMarkerPin(
                                ctx,
                                widget.markers[i],
                                i + 1,
                                constraints.biggest,
                              ),
                          ],
                        ),
                      );
                    },
                  )
                : const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.image_not_supported_outlined, size: 42),
                        SizedBox(height: 8),
                        Text('Photo file missing from local storage'),
                      ],
                    ),
                  ),
          ),
        ),
        if (widget.markers.isNotEmpty) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < widget.markers.length; i++)
                  _MarkerChip(
                    index: i + 1,
                    marker: widget.markers[i],
                    selected: widget.markers[i].id == _selectedMarkerId,
                    onTap: () => setState(
                      () => _selectedMarkerId = widget.markers[i].id,
                    ),
                    onDelete: widget.markers[i].id != null
                        ? () => widget.onDeleteMarker(widget.markers[i].id!)
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMarkerPin(
    BuildContext context,
    PhotoMarker marker,
    int index,
    Size size,
  ) {
    final color = LocationVisuals.fromHex(marker.colorHex);
    final isSelected = marker.id == _selectedMarkerId;
    final left = (marker.x * size.width - 16).clamp(0.0, size.width - 32);
    final top = (marker.y * size.height - 16).clamp(0.0, size.height - 32);

    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedMarkerId = marker.id);
          _showMarkerDetailsDialog(context, marker, index);
        },
        child: AnimatedScale(
          scale: isSelected ? 1.2 : 1.0,
          duration: const Duration(milliseconds: 150),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              '$index',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleTap(
    BuildContext context,
    Offset localPos,
    Size size,
  ) async {
    final x = (localPos.dx / size.width).clamp(0.0, 1.0);
    final y = (localPos.dy / size.height).clamp(0.0, 1.0);

    final labelCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var colorHex = LocationVisuals.markerColors.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Photo Region Marker'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Marker label *',
                  hintText: 'e.g. Spare garage fob',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'e.g. Left compartment',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final hex in LocationVisuals.markerColors)
                    GestureDetector(
                      onTap: () => setDialogState(() => colorHex = hex),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: LocationVisuals.fromHex(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorHex == hex
                                ? Theme.of(ctx).colorScheme.onSurface
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                ],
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
              child: const Text('Save Marker'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && labelCtrl.text.trim().isNotEmpty) {
      await widget.onAddMarker(
        x,
        y,
        labelCtrl.text.trim(),
        noteCtrl.text.trim(),
        colorHex,
      );
      if (mounted) {
        setState(() => _addingMarker = false);
      }
    }
  }

  Future<void> _showMarkerDetailsDialog(
    BuildContext context,
    PhotoMarker marker,
    int index,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('#$index · ${marker.label}'),
        content: Text(
          marker.note.isEmpty
              ? 'Pinned at (${(marker.x * 100).round()}%, ${(marker.y * 100).round()}%)'
              : marker.note,
        ),
        actions: [
          if (marker.id != null)
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await widget.onDeleteMarker(marker.id!);
              },
              child: Text(
                'Delete',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _editMarker(context, marker);
            },
            child: const Text('Edit'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _editMarker(BuildContext context, PhotoMarker marker) async {
    final labelCtrl = TextEditingController(text: marker.label);
    final noteCtrl = TextEditingController(text: marker.note);
    var colorHex = marker.colorHex;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit Region Marker'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Marker label *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final hex in LocationVisuals.markerColors)
                    GestureDetector(
                      onTap: () => setDialogState(() => colorHex = hex),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: LocationVisuals.fromHex(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorHex == hex
                                ? Theme.of(ctx).colorScheme.onSurface
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                ],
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
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && labelCtrl.text.trim().isNotEmpty) {
      await widget.onUpdateMarker(
        marker.copyWith(
          label: labelCtrl.text.trim(),
          note: noteCtrl.text.trim(),
          colorHex: colorHex,
        ),
      );
    }
  }
}

class _MarkerChip extends StatelessWidget {
  const _MarkerChip({
    required this.index,
    required this.marker,
    required this.selected,
    required this.onTap,
    this.onDelete,
  });

  final int index;
  final PhotoMarker marker;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final color = LocationVisuals.fromHex(marker.colorHex);
    return InputChip(
      selected: selected,
      avatar: CircleAvatar(
        backgroundColor: color,
        child: Text(
          '$index',
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ),
      label: Text(marker.label),
      onPressed: onTap,
      onDeleted: onDelete,
    );
  }
}
