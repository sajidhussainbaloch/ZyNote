import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/theme.dart';
import '../data/models/note.dart';
import '../data/models/user_settings.dart';
import '../data/providers.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  String? _lastSyncedAt;
  bool _exporting = false;
  String? _exportPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTheme());
  }

  Future<void> _loadTheme() async {
    final uid = ref.read(authServiceProvider).currentUser?.id;
    if (uid == null) return;
    final row = await ref.read(appDatabaseProvider).getSettings(uid);
    if (row == null) return;
    ref.read(themeModeProvider.notifier).state = _themeMode(row.theme);
  }

  ThemeMode _themeMode(String value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  String _themeValue(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };

  Future<void> _setTheme(String value) async {
    final uid = ref.read(authServiceProvider).currentUser?.id;
    if (uid == null) return;
    ref.read(themeModeProvider.notifier).state = _themeMode(value);
    await ref
        .read(syncServiceProvider)
        .saveSettings(UserSettingsModel.createDefault(uid, theme: value));
  }

  Future<void> _syncNow() async {
    final sync = ref.read(syncServiceProvider);
    await sync.pullAll();
    await sync.pushAllPending();
    if (mounted) {
      setState(() {
        _lastSyncedAt = DateFormat('h:mm a').format(DateTime.now());
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Synced')));
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final notes = (await db.getAllNotes()).map(NoteModel.fromRow).toList();
      final buffer = StringBuffer();
      for (final note in notes) {
        if (note.deletedAt != null) continue;
        buffer.writeln('# ${note.title.isEmpty ? 'Untitled' : note.title}');
        buffer.writeln();
        buffer.writeln(_deltaToText(note.body));
        buffer.writeln();
        buffer.writeln('---');
        buffer.writeln();
      }
      final dir = await _exportDirectory();
      final file = File(p.join(dir.path, 'zynote-export.md'));
      await file.writeAsString(buffer.toString());
      if (mounted) {
        setState(() => _exportPath = file.path);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<Directory> _exportDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads;
    } catch (_) {}
    return getApplicationDocumentsDirectory();
  }

  String _deltaToText(String bodyJson) {
    try {
      final delta = jsonDecode(bodyJson) as List;
      return delta.map((op) => (op['insert'] ?? '').toString()).join().trim();
    } catch (_) {
      return bodyJson;
    }
  }

  Future<void> _signOut() async {
    await ref.read(authServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final user = ref.watch(authServiceProvider).currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _Header(icon: Icons.person_outline, title: 'Account'),
          ListTile(
            title: Text(user?.email ?? 'Signed out'),
            subtitle: const Text('Email / password account'),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: _signOut,
          ),
          const Divider(),
          _Header(icon: Icons.palette_outlined, title: 'Appearance'),
          RadioGroup<String>(
            groupValue: _themeValue(themeMode),
            onChanged: (v) {
              if (v != null) _setTheme(v);
            },
            child: const Column(
              children: [
                RadioListTile<String>(
                  value: 'system',
                  title: Text('System'),
                  subtitle: Text('Follow device setting'),
                ),
                RadioListTile<String>(value: 'light', title: Text('Light')),
                RadioListTile<String>(value: 'dark', title: Text('Dark')),
              ],
            ),
          ),
          const Divider(),
          _Header(icon: Icons.sync_outlined, title: 'Sync'),
          ListTile(
            leading: const Icon(Icons.cloud_done_outlined),
            title: Text(
              _lastSyncedAt != null
                  ? 'Last synced at $_lastSyncedAt'
                  : 'Synced on open',
            ),
            subtitle: const Text('Offline changes sync when back online.'),
          ),
          ListTile(
            leading: const Icon(Icons.sync),
            title: const Text('Sync now'),
            onTap: _syncNow,
          ),
          const Divider(),
          _Header(icon: Icons.data_object_outlined, title: 'Data'),
          ListTile(
            leading: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
            title: const Text('Export all notes'),
            subtitle: Text(
              _exportPath != null
                  ? 'Saved to $_exportPath'
                  : 'Plain text / markdown',
            ),
            onTap: _exporting ? null : _export,
          ),
          const Divider(),
          _Header(icon: Icons.info_outline, title: 'About'),
          const ListTile(
            leading: Icon(Icons.sticky_note_2_outlined),
            title: Text('ZyNote'),
            subtitle: Text('Version 1.0.0'),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Fieldnotes — warm, quiet notes that sync across your devices.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.muted),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final IconData icon;
  final String title;

  const _Header({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.accentSecondary),
          const SizedBox(width: 8),
          Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.accentSecondary,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
