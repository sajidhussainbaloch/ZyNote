import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../data/models/note.dart';
import '../data/providers.dart';
import '../data/sync_service.dart';
import 'widgets/editor_context_menu.dart';

class EditorPage extends ConsumerStatefulWidget {
  final NoteModel? note;
  final String? initialFolderId;

  const EditorPage({super.key, this.note, this.initialFolderId});

  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage> {
  late final TextEditingController _titleController;
  late final QuillController _quillController;
  late final SyncService _sync;
  late final String? _uid;

  NoteModel? _note;
  Timer? _debounce;
  bool _saving = false;
  bool _saveQueued = false;

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    _note = note;
    _sync = ref.read(syncServiceProvider);
    _uid = ref.read(authServiceProvider).currentUser?.id;

    _titleController = TextEditingController(text: note?.title ?? '');
    _quillController = (note != null && note.body.isNotEmpty)
        ? QuillController(
            document: Document.fromJson(jsonDecode(note.body)),
            selection: const TextSelection.collapsed(offset: 0),
          )
        : QuillController.basic();

    _titleController.addListener(_scheduleSave);
    _quillController.addListener(_scheduleSave);
  }

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _save);
  }

  Future<void> _save() async {
    if (_saving) {
      _saveQueued = true;
      return;
    }
    _saving = true;
    try {
      final body = jsonEncode(_quillController.document.toDelta().toJson());
      final preview = _quillController.document.toPlainText().trim();
      final title = _titleController.text.trim();
      final now = DateTime.now();

      if (_note == null) {
        final uid = _uid;
        if (uid == null || (title.isEmpty && preview.isEmpty)) return;
        final note = NoteModel.createNew(
          uid,
          title: title,
          body: body,
          preview: preview,
          folderId: widget.initialFolderId,
        );
        _note = note;
        await _sync.createNote(note);
      } else {
        final note = _note!.copyWith(
          title: title,
          body: body,
          preview: preview,
          updatedAt: now,
        );
        _note = note;
        await _sync.saveNote(note);
      }
    } finally {
      _saving = false;
      if (_saveQueued) {
        _saveQueued = false;
        _scheduleSave();
      }
    }
  }

  Future<void> _ensureSaved() async {
    if (_note == null) await _save();
  }

  Future<void> _togglePin() async {
    await _ensureSaved();
    final note = _note;
    if (note == null) return;
    final updated = note.copyWith(pinned: !note.pinned);
    setState(() => _note = updated);
    await _sync.saveNote(updated);
  }

  Future<void> _moveToFolder() async {
    await _ensureSaved();
    final note = _note;
    if (note == null) return;
    final folders = ref.read(foldersStreamProvider).value ?? const [];
    if (!mounted) return;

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
    if (id == null || !mounted) return;
    final updated = note.copyWith(
      folderId: id == _noFolder ? null : id as String,
      clearFolderId: id == _noFolder,
    );
    setState(() => _note = updated);
    await _sync.saveNote(updated);
  }

  static const _noFolder = _NoFolder();
  static Color _parseColor(String hex) {
    try {
      return Color(int.parse(hex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return const Color(0xFF4F8A82);
    }
  }

  Future<void> _delete() async {
    final id = _note?.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete note?'),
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
    if (confirmed == true) {
      await _sync.softDelete(id);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
      unawaited(_save());
    }
    _quillController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    final pinned = _note?.pinned ?? false;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        titleSpacing: 0,
        title: TextField(
          controller: _titleController,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: colors.text,
          ),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            hintText: 'Untitled',
            hintStyle: TextStyle(
              fontFamily: AppFonts.display,
              fontWeight: FontWeight.w500,
              color: colors.muted,
            ),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
          textInputAction: TextInputAction.next,
        ),
        actions: [
          PopupMenuButton<_EditorAction>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert),
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: colors.border),
            ),
            onSelected: (action) {
              switch (action) {
                case _EditorAction.togglePin:
                  _togglePin();
                case _EditorAction.move:
                  _moveToFolder();
                case _EditorAction.delete:
                  _delete();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _EditorAction.togglePin,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    pinned ? Icons.push_pin : Icons.push_pin_outlined,
                    color: pinned ? colors.accent : null,
                  ),
                  title: Text(pinned ? 'Unpin note' : 'Pin note'),
                ),
              ),
              const PopupMenuItem(
                value: _EditorAction.move,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.drive_file_move_outlined),
                  title: Text('Move to folder'),
                ),
              ),
              PopupMenuItem(
                value: _EditorAction.delete,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline, color: colors.danger),
                  title: Text('Delete', style: TextStyle(color: colors.danger)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RepaintBoundary(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: QuillEditor.basic(
                      controller: _quillController,
                      config: QuillEditorConfig(
                        placeholder: 'Start typing…',
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        expands: true,
                        scrollable: true,
                        contextMenuBuilder: buildEditorContextMenu,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _EditorAction { togglePin, move, delete }

class _NoFolder {
  const _NoFolder();
}
