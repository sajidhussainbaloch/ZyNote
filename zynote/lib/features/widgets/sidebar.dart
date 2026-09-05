import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/models/folder.dart';
import '../../data/providers.dart';
import '../../data/view_state.dart';
import '../settings_page.dart';

/// Shared navigation column: search, smart views, folder tabs, footer.
/// Used as the desktop sidebar (collapsible rail) and inside the mobile drawer.
class Sidebar extends ConsumerWidget {
  final void Function() onNavigate;
  final bool forceExpanded;

  const Sidebar({
    super.key,
    required this.onNavigate,
    this.forceExpanded = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collapsed = !forceExpanded && ref.watch(sidebarCollapsedProvider);
    if (collapsed) return _CollapsedSidebar(onNavigate: onNavigate);
    return _ExpandedSidebar(onNavigate: onNavigate);
  }
}

class _ExpandedSidebar extends ConsumerWidget {
  final void Function() onNavigate;

  const _ExpandedSidebar({required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(noteViewProvider);
    final folders = ref.watch(foldersStreamProvider).value ?? const [];
    final colors = FieldnotesColors.of(context);
    final uid = ref.watch(authServiceProvider).currentUser?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
          child: Row(
            children: [
              Image.asset(
                'assets/images/zy_logo_sm.png',
                width: 30,
                height: 30,
              ),
              const SizedBox(width: 10),
              Text(
                'ZyNote',
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(color: colors.accent),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 20),
                tooltip: 'Collapse sidebar',
                onPressed: () =>
                    ref.read(sidebarCollapsedProvider.notifier).state = true,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SearchField(),
        ),
        const SizedBox(height: 8),
        _SmartViewTile(
          icon: Icons.inbox_outlined,
          label: 'All Notes',
          selected: view is AllNotesView,
          onTap: () {
            ref.read(noteViewProvider.notifier).state = const AllNotesView();
            ref.read(searchQueryProvider.notifier).state = '';
            onNavigate();
          },
        ),
        _SmartViewTile(
          icon: Icons.push_pin_outlined,
          label: 'Pinned',
          selected: view is PinnedView,
          onTap: () {
            ref.read(noteViewProvider.notifier).state = const PinnedView();
            ref.read(searchQueryProvider.notifier).state = '';
            onNavigate();
          },
        ),
        _SmartViewTile(
          icon: Icons.delete_outline,
          label: 'Trash',
          selected: view is TrashView,
          onTap: () {
            ref.read(noteViewProvider.notifier).state = const TrashView();
            ref.read(searchQueryProvider.notifier).state = '';
            onNavigate();
          },
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(
                'FOLDERS',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                tooltip: 'New folder',
                onPressed: () => _createFolder(context, ref, uid),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Flexible(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final folder in folders)
                FolderTab(
                  folder: folder,
                  selected: view is FolderView && view.folderId == folder.id,
                  onTap: () {
                    ref.read(noteViewProvider.notifier).state = FolderView(
                      folderId: folder.id,
                      folderName: folder.name,
                    );
                    ref.read(searchQueryProvider.notifier).state = '';
                    onNavigate();
                  },
                  onLongPress: () => _folderMenu(context, ref, uid, folder),
                ),
              if (folders.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'No folders yet.\nTap + to create one.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Settings'),
          onTap: () {
            onNavigate();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
          },
        ),
      ],
    );
  }

  Future<void> _createFolder(
    BuildContext context,
    WidgetRef ref,
    String? uid,
  ) async {
    if (uid == null) return;
    final result = await showDialog<_FolderResult>(
      context: context,
      builder: (context) =>
          const _FolderDialog(title: 'New folder', submitLabel: 'Create'),
    );
    if (result == null) return;
    await ref
        .read(syncServiceProvider)
        .createFolder(
          FolderModel.createNew(uid, name: result.name, color: result.color),
        );
  }

  Future<void> _folderMenu(
    BuildContext context,
    WidgetRef ref,
    String? uid,
    FolderModel folder,
  ) async {
    if (uid == null) return;
    final action = await showModalBottomSheet<_FolderAction>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, _FolderAction.rename),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete folder'),
              subtitle: const Text('Notes move to "All Notes"'),
              onTap: () => Navigator.pop(context, _FolderAction.delete),
            ),
          ],
        ),
      ),
    );
    if (action == null) return;
    if (!context.mounted) return;
    if (action == _FolderAction.delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Delete "${folder.name}"?'),
          content: const Text(
            'Notes in this folder will be kept and moved to '
            '"All Notes".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!context.mounted) return;
      if (confirmed == true) {
        await ref.read(syncServiceProvider).deleteFolder(folder.id);
      }
    } else {
      final result = await showDialog<_FolderResult>(
        context: context,
        builder: (context) => _FolderDialog(
          title: 'Edit folder',
          submitLabel: 'Save',
          initialName: folder.name,
          initialColor: folder.color,
        ),
      );
      if (!context.mounted) return;
      if (result != null && result.name.trim().isNotEmpty) {
        await ref
            .read(syncServiceProvider)
            .saveFolder(
              folder.copyWith(
                name: result.name.trim(),
                color: result.color,
                updatedAt: DateTime.now(),
              ),
            );
      }
    }
  }
}

/// Narrow 64px icon rail for the collapsed desktop sidebar.
class _CollapsedSidebar extends ConsumerWidget {
  final void Function() onNavigate;

  const _CollapsedSidebar({required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(noteViewProvider);
    final folders = ref.watch(foldersStreamProvider).value ?? const [];
    final uid = ref.watch(authServiceProvider).currentUser?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),
        IconButton(
          icon: const Icon(Icons.chevron_right, size: 20),
          tooltip: 'Expand sidebar',
          onPressed: () =>
              ref.read(sidebarCollapsedProvider.notifier).state = false,
        ),
        const SizedBox(height: 4),
        _RailButton(
          icon: Icons.inbox_outlined,
          tooltip: 'All Notes',
          selected: view is AllNotesView,
          onTap: () {
            ref.read(noteViewProvider.notifier).state = const AllNotesView();
            ref.read(searchQueryProvider.notifier).state = '';
            onNavigate();
          },
        ),
        _RailButton(
          icon: Icons.push_pin_outlined,
          tooltip: 'Pinned',
          selected: view is PinnedView,
          onTap: () {
            ref.read(noteViewProvider.notifier).state = const PinnedView();
            ref.read(searchQueryProvider.notifier).state = '';
            onNavigate();
          },
        ),
        _RailButton(
          icon: Icons.delete_outline,
          tooltip: 'Trash',
          selected: view is TrashView,
          onTap: () {
            ref.read(noteViewProvider.notifier).state = const TrashView();
            ref.read(searchQueryProvider.notifier).state = '';
            onNavigate();
          },
        ),
        const SizedBox(height: 8),
        for (final folder in folders.take(8))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: _RailDot(
              folder: folder,
              selected: view is FolderView && view.folderId == folder.id,
              onTap: () {
                ref.read(noteViewProvider.notifier).state = FolderView(
                  folderId: folder.id,
                  folderName: folder.name,
                );
                ref.read(searchQueryProvider.notifier).state = '';
                onNavigate();
              },
            ),
          ),
        if (uid != null)
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'New folder',
            onPressed: () => _createFolder(context, ref, uid),
          ),
        const Spacer(),
        const Divider(),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: 'Settings',
          onPressed: () {
            onNavigate();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
          },
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Future<void> _createFolder(
    BuildContext context,
    WidgetRef ref,
    String uid,
  ) async {
    final result = await showDialog<_FolderResult>(
      context: context,
      builder: (context) =>
          const _FolderDialog(title: 'New folder', submitLabel: 'Create'),
    );
    if (result == null) return;
    await ref
        .read(syncServiceProvider)
        .createFolder(
          FolderModel.createNew(uid, name: result.name, color: result.color),
        );
  }
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _RailButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Material(
        color: selected
            ? colors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(
              icon,
              size: 20,
              color: selected ? colors.accent : colors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _RailDot extends StatelessWidget {
  final FolderModel folder;
  final bool selected;
  final VoidCallback onTap;

  const _RailDot({
    required this.folder,
    required this.selected,
    required this.onTap,
  });

  Color _color() {
    try {
      return Color(int.parse(folder.color.replaceFirst('#', '0xFF')));
    } catch (_) {
      return const Color(0xFF4F8A82);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color();
    return Tooltip(
      message: folder.name,
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: selected ? Border.all(color: Colors.white, width: 2) : null,
          ),
        ),
      ),
    );
  }
}

enum _FolderAction { rename, delete }

class _FolderResult {
  final String name;
  final String color;
  const _FolderResult(this.name, this.color);
}

class _FolderDialog extends StatefulWidget {
  final String title;
  final String submitLabel;
  final String initialName;
  final String initialColor;

  const _FolderDialog({
    required this.title,
    required this.submitLabel,
    this.initialName = '',
    this.initialColor = '',
  });

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  late final TextEditingController _controller;
  late String _color;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _color = widget.initialColor.isNotEmpty
        ? widget.initialColor
        : FieldnotesColors.folderPalette.first.toHex();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final color in FieldnotesColors.folderPalette)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _color = color.toHex()),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == color.toHex()
                              ? Theme.of(context).colorScheme.primary
                              : Colors.transparent,
                          width: 3,
                        ),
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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _FolderResult(_controller.text.trim(), _color),
          ),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

extension _ColorHex on Color {
  String toHex() {
    final value =
        (a.toInt() << 24) | (r.toInt() << 16) | (g.toInt() << 8) | b.toInt();
    return '#${value.toRadixString(16).padLeft(8, '0').substring(2)}';
  }
}

class SearchField extends ConsumerWidget {
  const SearchField({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(searchQueryProvider);
    final colors = FieldnotesColors.of(context);
    return TextField(
      onChanged: (value) =>
          ref.read(searchQueryProvider.notifier).state = value,
      decoration: InputDecoration(
        hintText: 'Search notes…',
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () =>
                    ref.read(searchQueryProvider.notifier).state = '',
              ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
      ),
      style: TextStyle(color: colors.text),
    );
  }
}

class _SmartViewTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SmartViewTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: selected
            ? colors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: selected ? colors.accent : colors.muted,
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? colors.text : colors.muted,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Literal folder tab — tinted tab shape, the app's signature element.
class FolderTab extends StatelessWidget {
  final FolderModel folder;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const FolderTab({
    super.key,
    required this.folder,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  Color _color() {
    try {
      return Color(int.parse(folder.color.replaceFirst('#', '0xFF')));
    } catch (_) {
      return const Color(0xFF4F8A82);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    final color = _color();
    final fill = selected ? color : color.withValues(alpha: 0.12);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(10),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(6),
              ),
              border: Border(
                left: BorderSide(
                  color: color.withValues(alpha: selected ? 1 : 0.6),
                  width: 3,
                ),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            child: Row(
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 17,
                  color: selected ? Colors.white : color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    folder.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : colors.text,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 15,
                  color: selected ? Colors.white70 : colors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
