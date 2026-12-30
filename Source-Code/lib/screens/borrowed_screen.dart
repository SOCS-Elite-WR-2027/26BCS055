import 'package:flutter/material.dart';
import '../core/utils/date_formatter.dart';
import '../models/borrower.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import 'borrower_detail_screen.dart';
import 'item_detail_screen.dart';

class BorrowedScreen extends StatefulWidget {
  const BorrowedScreen({
    super.key,
    required this.provider,
    this.initialTabIndex = 0,
  });

  final KeyKeeperProvider provider;
  final int initialTabIndex;

  @override
  State<BorrowedScreen> createState() => _BorrowedScreenState();
}

class _BorrowedScreenState extends State<BorrowedScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
  }

  @override
  void didUpdateWidget(covariant BorrowedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      _tabCtrl.animateTo(widget.initialTabIndex.clamp(0, 3));
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.provider.activeBorrows;
    final overdue = widget.provider.overdueBorrows;
    final returned = widget.provider.returnedBorrows;
    final borrowers = widget.provider.borrowers;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Borrowed & People'),
        actions: [
          IconButton(
            tooltip: 'Add Borrower',
            icon: const Icon(Icons.person_add_outlined),
            onPressed: () => _showBorrowerDialog(context),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'Active (${active.length})'),
            Tab(text: 'Overdue (${overdue.length})'),
            Tab(text: 'History (${returned.length})'),
            Tab(text: 'Borrowers (${borrowers.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _RecordsList(
            records: active,
            emptyIcon: Icons.handshake_outlined,
            emptyTitle: 'No items currently borrowed',
            emptySubtitle:
                'Open any item and tap "Check Out" to track who borrowed it and when it is due back.',
            onOpenItem: (itemId) => _openItem(context, itemId),
            onReturn: (rec) => _confirmReturn(context, rec),
          ),
          _RecordsList(
            records: overdue,
            emptyIcon: Icons.verified_outlined,
            emptyTitle: 'Nothing overdue',
            emptySubtitle: 'All borrowed items are on schedule.',
            onOpenItem: (itemId) => _openItem(context, itemId),
            onReturn: (rec) => _confirmReturn(context, rec),
          ),
          _RecordsList(
            records: returned,
            emptyIcon: Icons.history,
            emptyTitle: 'No return history yet',
            emptySubtitle: 'Returned items will appear here for future reference.',
            onOpenItem: (itemId) => _openItem(context, itemId),
            onReturn: null,
          ),
          _BorrowersTab(
            provider: widget.provider,
            onAdd: () => _showBorrowerDialog(context),
            onEdit: (b) => _showBorrowerDialog(context, existing: b),
            onDelete: (b) => _deleteBorrower(context, b),
            onOpen: (b) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BorrowerDetailScreen(
                    provider: widget.provider,
                    borrower: b,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _openItem(BuildContext context, int itemId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemDetailScreen(
          provider: widget.provider,
          itemId: itemId,
        ),
      ),
    );
  }

  Future<void> _confirmReturn(BuildContext context, BorrowRecord rec) async {
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Return "${rec.itemName ?? 'Item'}"?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Borrowed by ${rec.borrowerName ?? 'Borrower'} (Qty ${rec.quantity})'),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Return notes (optional)',
                hintText: 'e.g. Returned in good condition',
              ),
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
            child: const Text('Mark Returned'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.provider.returnBorrowRecord(
        recordId: rec.id!,
        returnNotes: noteCtrl.text,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Item marked as returned')),
        );
      }
    }
  }

  Future<void> _showBorrowerDialog(
    BuildContext context, {
    Borrower? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final relCtrl = TextEditingController(text: existing?.relationship ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Borrower' : 'Edit Borrower'),
          content: SingleChildScrollView(
            child: Column(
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
                    hintText: 'e.g. Neighbor, Friend, Relative',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone (optional)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notes (optional)'),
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
                    await widget.provider.createBorrower(
                      name: nameCtrl.text,
                      relationship: relCtrl.text,
                      phone: phoneCtrl.text,
                      notes: notesCtrl.text,
                    );
                  } else {
                    await widget.provider.updateBorrower(
                      existing.copyWith(
                        name: nameCtrl.text,
                        relationship: relCtrl.text,
                        phone: phoneCtrl.text,
                        notes: notesCtrl.text,
                      ),
                    );
                  }
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  setDialogState(() => error = e.toString());
                }
              },
              child: Text(existing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteBorrower(BuildContext context, Borrower b) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${b.name}"?',
      message: 'This will remove the borrower profile and their closed borrow records.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await widget.provider.deleteBorrower(b.id!);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }
}

class _RecordsList extends StatelessWidget {
  const _RecordsList({
    required this.records,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.onOpenItem,
    required this.onReturn,
  });

  final List<BorrowRecord> records;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final void Function(int itemId) onOpenItem;
  final void Function(BorrowRecord rec)? onReturn;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return EmptyStateWidget(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: emptySubtitle,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: records.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final rec = records[i];
        final isOverdue = rec.isOverdue;
        final color = rec.isReturned
            ? const Color(0xFF059669)
            : (isOverdue ? scheme.error : const Color(0xFFD97706));

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.14),
                      child: Icon(
                        rec.isReturned
                            ? Icons.check_circle_outline
                            : (isOverdue
                                ? Icons.warning_amber_rounded
                                : Icons.handshake_outlined),
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => onOpenItem(rec.itemId),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rec.itemName ?? 'Item #${rec.itemId}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'Borrower: ${rec.borrowerName ?? 'Unknown'} · Qty ${rec.quantity}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (onReturn != null && rec.isActive)
                      FilledButton.tonal(
                        onPressed: () => onReturn!(rec),
                        child: const Text('Return'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        'Borrowed ${DateFormatter.formatDate(rec.borrowedAt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (rec.isActive)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: color.withValues(alpha: 0.14),
                        label: Text(
                          DateFormatter.dueStatusLabel(rec.dueAt),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      )
                    else if (rec.returnedAt != null)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          'Returned ${DateFormatter.formatDate(rec.returnedAt!)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                if (rec.checkoutNotes.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Note: ${rec.checkoutNotes}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
                if (rec.returnNotes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Return note: ${rec.returnNotes}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BorrowersTab extends StatelessWidget {
  const _BorrowersTab({
    required this.provider,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onOpen,
  });

  final KeyKeeperProvider provider;
  final VoidCallback onAdd;
  final void Function(Borrower) onEdit;
  final void Function(Borrower) onDelete;
  final void Function(Borrower) onOpen;

  @override
  Widget build(BuildContext context) {
    final borrowers = provider.borrowers;
    if (borrowers.isEmpty) {
      return EmptyStateWidget(
        icon: Icons.people_outline,
        title: 'No borrowers saved yet',
        subtitle:
            'Add family members, roommates, or neighbors when you lend them keys, tools, or household items.',
        actionLabel: 'Add Borrower',
        onAction: onAdd,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: borrowers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final b = borrowers[i];
        final activeCount = provider.activeBorrows
            .where((r) => r.borrowerId == b.id)
            .length;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              child: Text(
                b.name.isNotEmpty ? b.name[0].toUpperCase() : '?',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            title: Text(
              b.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              [
                if (b.relationship.isNotEmpty) b.relationship,
                if (b.phone.isNotEmpty) b.phone,
                '$activeCount active item(s)',
              ].join(' · '),
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') onEdit(b);
                if (v == 'delete') onDelete(b);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
            onTap: () => onOpen(b),
          ),
        );
      },
    );
  }
}
