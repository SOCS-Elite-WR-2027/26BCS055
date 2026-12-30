import 'package:flutter/material.dart';
import '../core/utils/date_formatter.dart';
import '../models/item.dart';
import '../providers/keykeeper_provider.dart';

class BorrowCheckoutSheet extends StatefulWidget {
  const BorrowCheckoutSheet({
    super.key,
    required this.provider,
    required this.itemDetails,
  });

  final KeyKeeperProvider provider;
  final ItemDetails itemDetails;

  static Future<bool?> show(
    BuildContext context, {
    required KeyKeeperProvider provider,
    required ItemDetails itemDetails,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BorrowCheckoutSheet(
        provider: provider,
        itemDetails: itemDetails,
      ),
    );
  }

  @override
  State<BorrowCheckoutSheet> createState() => _BorrowCheckoutSheetState();
}

class _BorrowCheckoutSheetState extends State<BorrowCheckoutSheet> {
  int? _borrowerId;
  int _quantity = 1;
  DateTime? _dueAt = DateTime.now().add(const Duration(days: 7));
  final _notesCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.provider.borrowers.isNotEmpty) {
      _borrowerId = widget.provider.borrowers.first.id;
    }
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borrowers = widget.provider.borrowers;
    final maxQty = widget.itemDetails.availableQuantity;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Check Out "${widget.itemDetails.item.name}"',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$maxQty available to lend',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _borrowerId,
                    decoration: const InputDecoration(labelText: 'Borrower *'),
                    items: borrowers
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(
                              b.relationship.isEmpty
                                  ? b.name
                                  : '${b.name} (${b.relationship})',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _borrowerId = v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'New borrower',
                  onPressed: _quickAddBorrower,
                  icon: const Icon(Icons.person_add_outlined),
                ),
              ],
            ),
            if (maxQty > 1) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text('Quantity to lend:', style: TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  IconButton(
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$_quantity', style: theme.textTheme.titleMedium),
                  IconButton(
                    onPressed: _quantity < maxQty
                        ? () => setState(() => _quantity++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Due Date',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _presetChip('Tomorrow', 1),
                _presetChip('3 Days', 3),
                _presetChip('1 Week', 7),
                _presetChip('1 Month', 30),
                ActionChip(
                  label: Text(
                    _dueAt == null ? 'Pick Date' : DateFormatter.formatDate(_dueAt!),
                  ),
                  avatar: const Icon(Icons.calendar_today, size: 16),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueAt ?? DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) setState(() => _dueAt = picked);
                  },
                ),
                if (_dueAt != null)
                  TextButton(
                    onPressed: () => setState(() => _dueAt = null),
                    child: const Text('Clear'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Checkout notes (optional)',
                hintText: 'e.g. For weekend project',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.output),
              label: const Text('Confirm Checkout'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetChip(String label, int days) {
    final target = DateTime.now().add(Duration(days: days));
    final selected = _dueAt != null &&
        _dueAt!.year == target.year &&
        _dueAt!.month == target.month &&
        _dueAt!.day == target.day;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _dueAt = target),
    );
  }

  Future<void> _quickAddBorrower() async {
    final nameCtrl = TextEditingController();
    final relCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Borrower'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full Name *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: relCtrl,
              decoration: const InputDecoration(
                labelText: 'Relationship (optional)',
                hintText: 'e.g. Neighbor, Sibling',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)'),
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
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final newId = await widget.provider.createBorrower(
        name: nameCtrl.text.trim(),
        relationship: relCtrl.text.trim(),
        phone: phoneCtrl.text.trim(),
      );
      if (mounted) setState(() => _borrowerId = newId);
    }
  }

  Future<void> _submit() async {
    if (_borrowerId == null) {
      setState(() => _error = 'Please add or select a borrower first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.provider.checkoutItem(
        itemId: widget.itemDetails.item.id!,
        borrowerId: _borrowerId!,
        quantity: _quantity,
        dueAt: _dueAt,
        notes: _notesCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
