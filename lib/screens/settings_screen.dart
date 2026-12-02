import 'package:flutter/material.dart';
import 'package:restart_app/restart_app.dart';
import '../services/backup_service.dart';


class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final BackupService _backup = BackupService();
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Backup & Restore',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Export your data to a file, then upload it to Google Drive, '
                'email it to yourself, or copy it anywhere. Use Import to restore '
                'from a file you previously exported.',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 20),

          // ---- EXPORT ----
          Card(
            child: ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('Export backup'),
              subtitle: const Text('Save a .db file to this device'),
              enabled: !_busy,
              onTap: _busy ? null : _handleExport,
            ),
          ),

          // ---- IMPORT ----
          Card(
            child: ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Import backup'),
              subtitle: const Text(
                'Replace all current data with a backup file',
                style: TextStyle(color: Colors.red),
              ),
              enabled: !_busy,
              onTap: _busy ? null : _handleImport,
            ),
          ),

          if (_busy) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }

  Future<void> _handleExport() async {
    setState(() => _busy = true);
    final path = await _backup.exportDatabase();
    if (!mounted) return;
    setState(() => _busy = false);

    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Export failed.')),
      );
      return;
    }

    // Show where the file was saved.
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup saved'),
        content: SelectableText(
          'Saved to:\n\n$path\n\nYou can now find this file with your '
              'Files app, or upload it to Google Drive.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleImport() async {
    // Confirm before overwriting everything.
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import backup?'),
        content: const Text(
          'This will REPLACE all current expenses, credits, and loans with '
              'the selected backup file. This cannot be undone.\n\n'
              'The app will restart after importing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Replace data'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _busy = true);
    final ok = await _backup.importDatabase();
    if (!mounted) return;
    setState(() => _busy = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Import failed. Make sure the file is a valid backup.'),
        ),
      );
      return;
    }

    // Restart the app so the new database is loaded.
    await Restart.restartApp();
  }
}