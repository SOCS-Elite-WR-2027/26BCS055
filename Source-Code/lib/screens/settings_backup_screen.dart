import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import '../core/utils/date_formatter.dart';
import '../providers/keykeeper_provider.dart';
import '../widgets/confirm_dialog.dart';

class SettingsBackupScreen extends StatefulWidget {
  const SettingsBackupScreen({super.key, required this.provider});

  final KeyKeeperProvider provider;

  @override
  State<SettingsBackupScreen> createState() => _SettingsBackupScreenState();
}

class _SettingsBackupScreenState extends State<SettingsBackupScreen> {
  bool _busy = false;
  List<File> _backups = [];

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    final files = await widget.provider.backupService.listSavedBackups();
    if (mounted) setState(() => _backups = files);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.provider,
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final trashed = widget.provider.trashedItems;

        return Scaffold(
          appBar: AppBar(title: const Text('Settings, Backup & Trash')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Appearance
              Text(
                'Appearance',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Theme Mode',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('System'),
                            icon: Icon(Icons.brightness_auto_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Light'),
                            icon: Icon(Icons.light_mode_outlined),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Dark'),
                            icon: Icon(Icons.dark_mode_outlined),
                          ),
                        ],
                        selected: {widget.provider.themeMode},
                        onSelectionChanged: (set) {
                          widget.provider.setThemeMode(set.first);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Local Backup & Restore
              Text(
                'Local Backup & Restore',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Export all locations, items, photo markers, borrowers, and private photos into a local ZIP archive. Nothing is uploaded to the cloud.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _busy ? null : _exportBackup,
                              icon: const Icon(Icons.download_outlined),
                              label: const Text('Create Backup'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _pickAndRestoreBackup,
                              icon: const Icon(Icons.restore_outlined),
                              label: const Text('Restore File'),
                            ),
                          ),
                        ],
                      ),
                      if (_backups.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Divider(),
                        Text(
                          'Saved Local Backups (${_backups.length})',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 6),
                        for (final file in _backups.take(5))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.folder_zip_outlined),
                            title: Text(
                              p.basename(file.path),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${(file.lengthSync() / 1024).toStringAsFixed(1)} KB',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Share / Save Copy',
                                  icon: const Icon(Icons.share_outlined, size: 20),
                                  onPressed: () {
                                    SharePlus.instance.share(
                                      ShareParams(files: [XFile(file.path)]),
                                    );
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Restore this backup',
                                  icon: const Icon(Icons.restore, size: 20),
                                  onPressed: () => _confirmAndRestore(file.path),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Trash / Safe Deletion Recovery
              Text(
                'Trash & Recovery (${trashed.length})',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (trashed.isEmpty)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.delete_sweep_outlined),
                    title: Text('Trash is empty'),
                    subtitle: Text('Deleted items appear here so you can recover them.'),
                  ),
                )
              else
                for (final item in trashed)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        item.item.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Deleted ${item.item.deletedAt != null ? DateFormatter.relative(item.item.deletedAt!) : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () =>
                                widget.provider.restoreItem(item.item.id!),
                            child: const Text('Restore'),
                          ),
                          IconButton(
                            tooltip: 'Delete Forever',
                            icon: Icon(Icons.delete_forever, color: scheme.error),
                            onPressed: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Permanently Delete "${item.item.name}"?',
                                message:
                                    'This removes the item and its private local photos forever.',
                                confirmLabel: 'Delete Forever',
                                isDestructive: true,
                              );
                              if (ok) {
                                await widget.provider
                                    .permanentlyDeleteItem(item.item.id!);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 20),

              // Privacy Guarantee
              Card(
                color: scheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.shield_outlined, color: scheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Offline-First & Private',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'KeyKeeper stores all records in a local SQLite database and keeps your photos inside private app storage. No account, login, analytics, or cloud upload is ever used.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _exportBackup() async {
    setState(() => _busy = true);
    try {
      final file = await widget.provider.exportBackup();
      await _loadBackups();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup saved: ${p.basename(file.path)}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndRestoreBackup() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip', 'json'],
      );
      if (result == null || result.files.single.path == null) return;
      await _confirmAndRestore(result.files.single.path!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open backup: $e')),
        );
      }
    }
  }

  Future<void> _confirmAndRestore(String path) async {
    setState(() => _busy = true);
    try {
      final preview = await widget.provider.inspectBackup(path);
      if (!mounted) return;
      final ok = await showConfirmDialog(
        context,
        title: 'Restore Backup?',
        message:
            'This replaces current data with:\n• ${preview.locationCount} locations\n• ${preview.itemCount} items\n• ${preview.borrowerCount} borrowers\n• ${preview.photoCount} photos',
        confirmLabel: 'Restore',
        isDestructive: true,
      );
      if (!ok) return;
      await widget.provider.restoreBackup(path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
