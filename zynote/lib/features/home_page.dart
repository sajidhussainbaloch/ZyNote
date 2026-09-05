import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../data/view_state.dart';
import 'editor_page.dart';
import 'notes_list_page.dart';
import 'settings_page.dart';
import 'widgets/sidebar.dart';

class HomePage extends ConsumerStatefulWidget {
  final String userId;

  const HomePage({super.key, required this.userId});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    ref.read(syncServiceProvider).start(widget.userId);
  }

  Future<void> _openEditor() async {
    final view = ref.read(noteViewProvider);
    final folderId = view is FolderView ? view.folderId : null;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditorPage(initialFolderId: folderId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 760;
        if (desktop) return _buildDesktop();
        return _buildMobile();
      },
    );
  }

  Widget _buildDesktop() {
    final collapsed = ref.watch(sidebarCollapsedProvider);
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            width: collapsed ? 64 : 280,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                right: BorderSide(
                  color: Theme.of(context).dividerColor,
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(child: Sidebar(onNavigate: () {})),
          ),
          Expanded(child: NotesListPage()),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openEditor,
        tooltip: 'New note',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildMobile() {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/zy_logo_sm.png', width: 26, height: 26),
            const SizedBox(width: 8),
            const Text('ZyNote'),
          ],
        ),
        actions: [
          const _SyncStatusIcon(),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Sidebar(
            onNavigate: () => Navigator.of(context).pop(),
            forceExpanded: true,
          ),
        ),
      ),
      body: const NotesListPage(),
      floatingActionButton: FloatingActionButton(
        onPressed: _openEditor,
        tooltip: 'New note',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _SyncStatusIcon extends ConsumerWidget {
  const _SyncStatusIcon();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineStatusProvider).value;
    final (icon, color, tooltip) = switch (online) {
      true => (Icons.cloud_done, Colors.green, 'Synced'),
      false => (Icons.cloud_off, Colors.red, 'Offline — changes sync later'),
      null => (Icons.cloud_queue, Colors.grey, 'Syncing…'),
    };
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: IconButton(
        icon: Icon(icon, color: color),
        tooltip: tooltip,
        onPressed: () {},
      ),
    );
  }
}
