import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/models/folder.dart';
import '../../data/models/note.dart';
import '../../data/providers.dart';
import '../../data/sync_service.dart';
import '../editor_page.dart';

class NoteTile extends ConsumerWidget {
  final NoteModel note;
  final List<FolderModel> folders;

  const NoteTile({super.key, required this.note, required this.folders});

  bool get _trashed => note.deletedAt != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FieldnotesColors.of(context);
    final title = note.title.isEmpty ? 'Untitled' : note.title;
    final subtitle = note.preview.isEmpty ? 'No text' : note.preview;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => EditorPage(note: note))),
        onLongPress: () => _showActions(context, ref),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 16,
                        fontWeight: note.title.isEmpty
                            ? FontWeight.w400
                            : FontWeight.w600,
                        fontStyle: note.title.isEmpty
                            ? FontStyle.italic
                            : FontStyle.normal,
                        color: note.title.isEmpty ? colors.muted : colors.text,
                      ),
                    ),
                  ),
                  if (note.pinned && !_trashed)
                    Icon(Icons.push_pin, size: 15, color: colors.accent),
                  if (_trashed)
                    Icon(Icons.delete_outline, size: 15, color: colors.muted),
                  const SizedBox(width: 2),
                  IconButton(
                    icon: Icon(Icons.more_horiz, size: 18, color: colors.muted),
                    tooltip: 'More',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () => _showActions(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.muted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    DateFormat('MMM d').format(note.updatedAt),
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: colors.muted),
                  ),
                  if (note.tags.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final tag in note.tags.take(3))
                            _TagChip(tag: tag),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    final uid = ref.read(authServiceProvider).currentUser?.id;
    if (uid == null) return;

    if (_trashed) {
      await showModalBottomSheet<void>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Restore'),
                onTap: () {
                  Navigator.pop(context);
                  ref.read(syncServiceProvider).restoreNote(note.id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined),
                title: const Text('Delete forever'),
                onTap: () {
                  Navigator.pop(context);
                  ref.read(syncServiceProvider).deleteForever(note.id);
                },
              ),
            ],
          ),
        ),
      );
      return;
    }

    final action = await showModalBottomSheet<_NoteAction>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                note.pinned ? Icons.push_pin_outlined : Icons.push_pin,
              ),
              title: Text(note.pinned ? 'Unpin' : 'Pin note'),
              onTap: () => Navigator.pop(context, _NoteAction.togglePin),
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_outlined),
              title: const Text('Move to folder'),
              onTap: () => Navigator.pop(context, _NoteAction.move),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete'),
              onTap: () => Navigator.pop(context, _NoteAction.delete),
            ),
          ],
        ),
      ),
    );

    final sync = ref.read(syncServiceProvider);
    if (!context.mounted) return;
    switch (action) {
      case _NoteAction.togglePin:
        await sync.saveNote(note.copyWith(pinned: !note.pinned));
      case _NoteAction.move:
        await _moveToFolder(context, ref, sync);
      case _NoteAction.delete:
        await sync.softDelete(note.id);
      case null:
        break;
    }
  }

  Future<void> _moveToFolder(
    BuildContext context,
    WidgetRef ref,
    SyncService sync,
  ) async {
    final id = await showModalBottomSheet<Object?>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_off_outlined),
              title: const Text('No folder'),
              selected: note.folderId == null,
              onTap: () => Navigator.pop(context, _noFolder),
            ),
            for (final folder in folders)
              ListTile(
                leading: Icon(
                  Icons.folder_outlined,
                  color: _parseColor(folder.color),
                ),
                title: Text(folder.name),
                selected: note.folderId == folder.id,
                onTap: () => Navigator.pop(context, folder.id),
              ),
          ],
        ),
      ),
    );
    if (id == null) return; // dismissed
    await sync.saveNote(
      note.copyWith(
        folderId: id == _noFolder ? null : id as String,
        clearFolderId: id == _noFolder,
      ),
    );
  }

  static const _noFolder = _NoFolder();
  static Color _parseColor(String hex) {
    try {
      return Color(int.parse(hex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return const Color(0xFF4F8A82);
    }
  }
}

enum _NoteAction { togglePin, move, delete }

class _NoFolder {
  const _NoFolder();
}

class _TagChip extends ConsumerWidget {
  final String tag;
  const _TagChip({required this.tag});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FieldnotesColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        ref.read(searchQueryProvider.notifier).state = tag;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: colors.accentSecondary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '#$tag',
          style: TextStyle(
            color: colors.accentSecondary,
            fontFamily: AppFonts.mono,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
