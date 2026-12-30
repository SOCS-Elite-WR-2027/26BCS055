import 'package:flutter/material.dart';
import '../core/utils/date_formatter.dart';
import '../models/borrower.dart';
import '../providers/keykeeper_provider.dart';
import 'item_detail_screen.dart';

class BorrowerDetailScreen extends StatelessWidget {
  const BorrowerDetailScreen({
    super.key,
    required this.provider,
    required this.borrower,
  });

  final KeyKeeperProvider provider;
  final Borrower borrower;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(borrower.name)),
      body: FutureBuilder<List<BorrowRecord>>(
        future: provider.borrowHistoryForBorrower(borrower.id!),
        builder: (ctx, snap) {
          final records = snap.data ?? [];
          final active = records.where((r) => r.isActive).toList();
          final returned = records.where((r) => r.isReturned).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        borrower.name,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (borrower.relationship.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Relationship: ${borrower.relationship}'),
                      ],
                      if (borrower.phone.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Phone: ${borrower.phone}'),
                      ],
                      if (borrower.notes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(borrower.notes),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Currently Borrowed (${active.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              if (active.isEmpty)
                const Card(
                  child: ListTile(
                    title: Text('No items currently borrowed.'),
                  ),
                )
              else
                for (final rec in active) ...[
                  Card(
                    child: ListTile(
                      title: Text(rec.itemName ?? 'Item #${rec.itemId}'),
                      subtitle: Text(
                        'Qty ${rec.quantity} · ${DateFormatter.dueStatusLabel(rec.dueAt)}',
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () async {
                          await provider.returnBorrowRecord(recordId: rec.id!);
                          if (context.mounted) {
                            (context as Element).markNeedsBuild();
                          }
                        },
                        child: const Text('Return'),
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ItemDetailScreen(
                              provider: provider,
                              itemId: rec.itemId,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              const SizedBox(height: 16),
              Text(
                'Past History (${returned.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              if (returned.isEmpty)
                const Card(
                  child: ListTile(title: Text('No returned history yet.')),
                )
              else
                for (final rec in returned) ...[
                  Card(
                    child: ListTile(
                      title: Text(rec.itemName ?? 'Item #${rec.itemId}'),
                      subtitle: Text(
                        'Borrowed ${DateFormatter.formatDate(rec.borrowedAt)} · Returned ${DateFormatter.formatDate(rec.returnedAt!)}',
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ItemDetailScreen(
                              provider: provider,
                              itemId: rec.itemId,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          );
        },
      ),
    );
  }
}
