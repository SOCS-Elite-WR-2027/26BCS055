import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/constants/categories.dart';
import '../core/utils/validators.dart';
import '../models/item.dart';
import '../models/item_photo.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/location_picker_sheet.dart';

class ItemFormScreen extends StatefulWidget {
  const ItemFormScreen({
    super.key,
    required this.provider,
    this.existing,
    this.initialLocationId,
  });

  final KeyKeeperProvider provider;
  final ItemDetails? existing;
  final int? initialLocationId;

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _aliasesCtrl;
  late final TextEditingController _tagsCtrl;
  late final TextEditingController _notesCtrl;

  late int _quantity;
  late String _category;
  int? _locationId;
  late bool _isPinned;

  late List<ItemPhoto> _existingPhotos;
  final List<int> _removedPhotoIds = [];
  final List<String> _newPickedPaths = [];

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final item = widget.existing?.item;
    _nameCtrl = TextEditingController(text: item?.name ?? '');
    _aliasesCtrl = TextEditingController(text: item?.aliases ?? '');
    _tagsCtrl = TextEditingController(
      text: widget.existing?.tags.join(', ') ?? '',
    );
    _notesCtrl = TextEditingController(text: item?.notes ?? '');
    _quantity = item?.quantity ?? 1;
    _category = item?.category ?? AppCategories.all.first.name;
    _locationId = item?.locationId ?? widget.initialLocationId;
    _isPinned = item?.isPinned ?? false;
    _existingPhotos = List<ItemPhoto>.from(widget.existing?.photos ?? const []);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _aliasesCtrl.dispose();
    _tagsCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;
    final breadcrumb = widget.provider.breadcrumbFor(_locationId);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Item' : 'Add Item'),
        actions: [
          IconButton(
            tooltip: _isPinned ? 'Unpin' : 'Pin essential item',
            icon: Icon(_isPinned ? Icons.push_pin : Icons.push_pin_outlined),
            onPressed: () => setState(() => _isPinned = !_isPinned),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            // Photos section
            Text(
              'Private Photos (Stored Offline on Device)',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 96,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _AddPhotoTile(
                    icon: Icons.camera_alt_outlined,
                    label: 'Camera',
                    onTap: () => _pickPhoto(ImageSource.camera),
                  ),
                  const SizedBox(width: 10),
                  _AddPhotoTile(
                    icon: Icons.photo_library_outlined,
                    label: 'Gallery',
                    onTap: () => _pickPhoto(ImageSource.gallery),
                  ),
                  for (final photo in _existingPhotos) ...[
                    const SizedBox(width: 10),
                    _PhotoPreviewTile(
                      path: photo.filePath,
                      onRemove: () {
                        setState(() {
                          _existingPhotos.remove(photo);
                          if (photo.id != null) _removedPhotoIds.add(photo.id!);
                        });
                      },
                    ),
                  ],
                  for (final path in _newPickedPaths) ...[
                    const SizedBox(width: 10),
                    _PhotoPreviewTile(
                      path: path,
                      onRemove: () {
                        setState(() => _newPickedPaths.remove(path));
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),

            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Item Name *',
                hintText: 'e.g. Spare Car Key, Passport, Torque Wrench',
              ),
              validator: (val) =>
                  (val == null || val.trim().isEmpty) ? 'Enter an item name' : null,
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _aliasesCtrl,
              decoration: const InputDecoration(
                labelText: 'Aliases / Alternate Names (comma-separated)',
                hintText: 'e.g. Honda fob, spare ignition key',
              ),
            ),
            const SizedBox(height: 14),

            // Location Picker
            Card(
              child: ListTile(
                leading: const Icon(Icons.place_outlined),
                title: const Text('Storage Location'),
                subtitle: Text(breadcrumb),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final picked = await LocationPickerSheet.show(
                    context,
                    provider: widget.provider,
                    selectedLocationId: _locationId,
                    allowUnassigned: true,
                  );
                  if (picked == null) return;
                  setState(() {
                    _locationId = picked == -999999 ? null : picked;
                  });
                },
              ),
            ),
            const SizedBox(height: 14),

            // Category & Quantity
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: AppCategories.byName(_category).name,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: AppCategories.all
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.name,
                            child: Row(
                              children: [
                                Icon(c.icon, size: 18, color: c.color),
                                const SizedBox(width: 8),
                                Text(c.name),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _quantity > 1
                            ? () => setState(() => _quantity--)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Text(
                        '$_quantity',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _quantity++),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _tagsCtrl,
              decoration: const InputDecoration(
                labelText: 'Tags (comma-separated)',
                hintText: 'e.g. urgent, travel, warranty',
              ),
            ),
            if (widget.provider.tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: widget.provider.tags.take(8).map((tag) {
                  return ActionChip(
                    label: Text('#$tag'),
                    onPressed: () {
                      final current = Validators.parseTags(_tagsCtrl.text);
                      if (!current.contains(tag)) {
                        current.add(tag);
                        _tagsCtrl.text = current.join(', ');
                      }
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 14),

            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes',
                hintText: 'Serial number, pouch color, reminder...',
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pin to Home Essentials'),
              subtitle: const Text('Keep this item highlighted on the Home dashboard'),
              value: _isPinned,
              onChanged: (v) => setState(() => _isPinned = v),
            ),

            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 18),

            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(isEdit ? 'Save Changes' : 'Save Item'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked != null) {
        setState(() => _newPickedPaths.add(picked.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo selection unavailable: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.provider.saveItem(
        id: widget.existing?.item.id,
        name: _nameCtrl.text,
        aliases: _aliasesCtrl.text,
        quantity: _quantity,
        category: _category,
        notes: _notesCtrl.text,
        locationId: _locationId,
        isPinned: _isPinned,
        tags: Validators.parseTags(_tagsCtrl.text),
        pickedPhotoPaths: _newPickedPaths,
        removePhotoIds: _removedPhotoIds,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: 86,
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoPreviewTile extends StatelessWidget {
  const _PhotoPreviewTile({
    required this.path,
    required this.onRemove,
  });

  final String path;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(
            File(path),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const Center(child: Icon(Icons.broken_image_outlined)),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, size: 15, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
