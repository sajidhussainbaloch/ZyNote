import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../data/models/folder.dart';
import '../data/models/note.dart';
import '../data/providers.dart';
import '../data/view_state.dart';
import 'widgets/note_tile.dart';

class NotesListPage extends ConsumerWidget {
  const NotesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(noteViewProvider);
    final notesAsync = ref.watch(visibleNotesProvider);
    final folders = ref.watch(foldersStreamProvider).value ?? const [];
    final query = ref.watch(searchQueryProvider).trim();

    return notesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('Error: $error')),
      data: (notes) {
        final searching = query.isNotEmpty;
        if (notes.isEmpty) {
          return _EmptyState(view: view, searching: searching, query: query);
        }

        final pinned = notes.where((n) => n.pinned).toList();
        final rest = notes.where((n) => !n.pinned).toList();
        final trash = view is TrashView;

        final items = _buildItems(
          context,
          view,
          searching,
          query,
          notes.length,
          pinned,
          rest,
          trash,
          folders,
          onReload: () => ref.read(syncServiceProvider).reload(),
        );

        return RefreshIndicator(
          onRefresh: () => ref.read(syncServiceProvider).reload(),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: items.length,
            itemBuilder: (context, index) => items[index],
          ),
        );
      },
    );
  }

  /// Flattens the list into lazily-built entries (label / tile).
  List<Widget> _buildItems(
    BuildContext context,
    NoteView view,
    bool searching,
    String query,
    int count,
    List<NoteModel> pinned,
    List<NoteModel> rest,
    bool trash,
    List<FolderModel> folders, {
    required VoidCallback onReload,
  }) {
    final colors = FieldnotesColors.of(context);
    final items = <Widget>[];

    items.add(
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                searching
                    ? 'Searching for "$query" — $count result${count == 1 ? '' : 's'}'
                    : _headerFor(view),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: searching
                    ? Theme.of(context).textTheme.bodySmall
                    : Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontFamily: AppFonts.display,
                        fontWeight: FontWeight.w600,
                      ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Reload / sync now',
              onPressed: onReload,
              color: colors.muted,
            ),
          ],
        ),
      ),
    );

    if (pinned.isNotEmpty && !trash) {
      items.add(_SectionLabel(text: 'PINNED', count: pinned.length));
      for (final note in pinned) {
        items.add(_Tile(note: note, folders: folders));
      }
      if (rest.isNotEmpty) {
        items.add(_SectionLabel(text: 'NOTES', count: rest.length));
      }
    }
    final shown = pinned.isNotEmpty && !trash ? rest : [...pinned, ...rest];
    for (final note in shown) {
      items.add(_Tile(note: note, folders: folders));
    }
    return items;
  }

  String _headerFor(NoteView view) {
    if (view is TrashView) return 'Trash';
    if (view is PinnedView) return 'Pinned';
    if (view is FolderView) return view.folderName;
    return 'All Notes';
  }
}

class _Tile extends StatelessWidget {
  final NoteModel note;
  final List<FolderModel> folders;

  const _Tile({required this.note, required this.folders});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        NoteTile(note: note, folders: folders),
        const Divider(),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final int count;

  const _SectionLabel({required this.text, required this.count});

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Text(
        '$text · $count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colors.muted,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _EmptyState extends ConsumerWidget {
  final NoteView view;
  final bool searching;
  final String query;

  const _EmptyState({
    required this.view,
    required this.searching,
    required this.query,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FieldnotesColors.of(context);
    final (icon, title, subtitle) = switch (view) {
      TrashView() => (
        Icons.delete_outline,
        'Trash is empty',
        'Nothing here. Deleted notes will show up for 30 days.',
      ),
      PinnedView() => (
        Icons.push_pin_outlined,
        'No pinned notes',
        'Pin a note and it will stay on top here.',
      ),
      _ when searching => (
        Icons.search_off,
        'No results for "$query"',
        'Check the spelling, or look in another folder or Trash.',
      ),
      FolderView(:final folderName) => (
        Icons.folder_outlined,
        'No notes in $folderName',
        'Tap + to create your first note here.',
      ),
      _ => (Icons.notes, 'No notes yet', 'Tap + to create your first note.'),
    };

    return Stack(
      fit: StackFit.expand,
      children: [
        RefreshIndicator(
          onRefresh: () => ref.read(syncServiceProvider).reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [SizedBox(height: 240)],
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: colors.muted),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: colors.muted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
