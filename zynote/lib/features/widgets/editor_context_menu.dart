import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../data/view_state.dart';

/// Obsidian-style context menu used as `QuillEditorConfig.contextMenuBuilder`.
///
/// Desktop: a nested [MenuAnchor] dropdown at the selection.
/// Mobile: a touch-friendly modal bottom sheet.
Widget buildEditorContextMenu(
  BuildContext context,
  quill.QuillRawEditorState state,
) {
  final actions = _MenuActions(state);
  final expanded = !state.controller.selection.isCollapsed;

  if (kIsWeb || !_isDesktop(defaultTargetPlatform)) {
    return _MobileContextMenu(actions: actions, expanded: expanded);
  }
  return _DesktopContextMenu(
    actions: actions,
    expanded: expanded,
    anchor: state.contextMenuAnchors.primaryAnchor,
  );
}

bool _isDesktop(TargetPlatform platform) =>
    platform == TargetPlatform.windows ||
    platform == TargetPlatform.linux ||
    platform == TargetPlatform.macOS;

class _Entry {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final List<_Entry>? children;

  const _Entry(this.label, this.icon, {this.onTap, this.children});

  bool get isSubmenu => children != null;
}

/// All actions + menu structure. Shared between desktop and mobile.
class _MenuActions {
  final quill.QuillRawEditorState state;
  late final quill.QuillController controller = state.controller;

  /// Set by the desktop menu so [dismiss] also tears down its own overlay.
  void Function()? onDismissMenu;

  _MenuActions(this.state);

  bool get expanded => !controller.selection.isCollapsed;

  void dismiss() {
    onDismissMenu?.call();
    final toolbar = state.selectionOverlay?.toolbar;
    if (toolbar != null && toolbar.mounted) toolbar.remove();
  }

  // ---- Formatting ----

  void toggleSimple(quill.Attribute attr) {
    final has = controller.getSelectionStyle().attributes.containsKey(attr.key);
    controller.formatSelection(
      has
          ? quill.Attribute.clone(attr, null)
          : quill.Attribute.clone(attr, true),
    );
    dismiss();
  }

  void toggleHighlight({required bool comment}) {
    final has = controller.getSelectionStyle().attributes.containsKey(
      quill.Attribute.background.key,
    );
    final hex = comment ? '#C9B8FF' : '#FFE08A';
    controller.formatSelection(
      has
          ? quill.Attribute.clone(quill.Attribute.background, null)
          : quill.Attribute.clone(quill.Attribute.background, hex),
    );
    dismiss();
  }

  void toggleHeader(int level) {
    final current = controller
        .getSelectionStyle()
        .attributes[quill.Attribute.header.key];
    if (current?.value == level) {
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.h1, null),
      );
    } else {
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.h1, level),
      );
    }
    dismiss();
  }

  void setBody() {
    controller.formatSelection(quill.Attribute.clone(quill.Attribute.h1, null));
    dismiss();
  }

  void toggleList(String type) {
    final current = controller
        .getSelectionStyle()
        .attributes[quill.Attribute.list.key];
    if (current?.value == type) {
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.ul, null),
      );
    } else {
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.ul, type),
      );
    }
    dismiss();
  }

  void toggleQuote() {
    final has = controller.getSelectionStyle().attributes.containsKey(
      quill.Attribute.blockQuote.key,
    );
    controller.formatSelection(
      has
          ? quill.Attribute.clone(quill.Attribute.blockQuote, null)
          : quill.Attribute.clone(quill.Attribute.blockQuote, true),
    );
    dismiss();
  }

  void toggleCodeBlock() {
    final has = controller.getSelectionStyle().attributes.containsKey(
      quill.Attribute.codeBlock.key,
    );
    controller.formatSelection(
      has
          ? quill.Attribute.clone(quill.Attribute.codeBlock, null)
          : quill.Attribute.clone(quill.Attribute.codeBlock, true),
    );
    dismiss();
  }

  void clearFormatting() {
    final attributes = <quill.Attribute>{};
    for (final style in controller.getAllSelectionStyles()) {
      for (final attr in style.attributes.values) {
        attributes.add(attr);
      }
    }
    for (final attribute in attributes) {
      controller.formatSelection(quill.Attribute.clone(attribute, null));
    }
    dismiss();
  }

  // ---- Link + search ----

  Future<void> addLink(BuildContext context) async {
    final urlController = TextEditingController(text: 'https://');
    final textController = TextEditingController(
      text: expanded ? controller.getPlainText().trim() : '',
    );
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add link'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: urlController,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'URL'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textController,
              decoration: const InputDecoration(labelText: 'Text (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, urlController.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    urlController.dispose();
    textController.dispose();
    if (url == null || url.isEmpty) {
      dismiss();
      return;
    }
    final sel = controller.selection;
    final text = textController.text.trim();
    if (expanded && text.isEmpty) {
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.link, url),
      );
    } else {
      final insert = text.isEmpty ? url : text;
      controller.replaceText(
        sel.start,
        sel.end - sel.start,
        insert,
        TextSelection.collapsed(offset: sel.start + insert.length),
      );
      controller.updateSelection(
        TextSelection(
          baseOffset: sel.start,
          extentOffset: sel.start + insert.length,
        ),
        quill.ChangeSource.local,
      );
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.link, url),
      );
    }
    dismiss();
  }

  void searchInApp(BuildContext context) {
    final query = expanded ? controller.getPlainText().trim() : '';
    dismiss();
    if (query.isEmpty) return;
    final ref = ProviderScope.containerOf(context, listen: false);
    ref.read(searchQueryProvider.notifier).state = query;
    ref.read(noteViewProvider.notifier).state = const AllNotesView();
    Navigator.of(context).pop();
  }

  // ---- Clipboard ----

  void cut() {
    controller.clipboardSelection(false);
    dismiss();
  }

  void copy() {
    controller.clipboardSelection(true);
    dismiss();
  }

  Future<void> paste() async {
    dismiss();
    await controller.clipboardPaste();
  }

  Future<void> pastePlain() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    dismiss();
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    final sel = controller.selection;
    controller.replaceText(
      sel.start,
      sel.end - sel.start,
      text,
      TextSelection.collapsed(offset: sel.start + text.length),
    );
  }

  void selectAll() {
    controller.updateSelection(
      TextSelection(baseOffset: 0, extentOffset: controller.document.length),
      quill.ChangeSource.local,
    );
    dismiss();
  }

  // ---- Inserts (native + approximations) ----

  void insertFootnote(BuildContext context) {
    final count = RegExp(
      r'\[\^\d+\]',
    ).allMatches(controller.document.toPlainText()).length;
    final num = count + 1;
    final marker = '[^$num]';
    final sel = controller.selection;
    controller.replaceText(
      sel.start,
      sel.end - sel.start,
      marker,
      TextSelection.collapsed(offset: sel.start + marker.length),
    );
    controller.updateSelection(
      TextSelection(
        baseOffset: sel.start,
        extentOffset: sel.start + marker.length,
      ),
      quill.ChangeSource.local,
    );
    controller.formatSelection(
      quill.Attribute.clone(quill.Attribute.superscript, true),
    );
    final end = controller.document.length;
    final fn = '\n[^$num]: ';
    controller.replaceText(
      end,
      0,
      fn,
      TextSelection.collapsed(offset: end + fn.length),
    );
    controller.updateSelection(
      TextSelection.collapsed(offset: end + fn.length),
      quill.ChangeSource.local,
    );
    dismiss();
  }

  void insertTable() {
    _insertStyledBlock(
      '| Column 1 | Column 2 |\n| --- | --- |\n|  |  |',
      quill.Attribute.codeBlock,
    );
  }

  void insertCallout() {
    final text = expanded ? controller.getPlainText().trim() : '';
    _insertStyledBlock(
      '💡 ${text.isEmpty ? 'Callout' : text}',
      quill.Attribute.blockQuote,
    );
  }

  void insertMathBlock() {
    _insertStyledBlock('\$\$\n\$\$', quill.Attribute.codeBlock);
  }

  void insertInlineMath() {
    final sel = controller.selection;
    final text = expanded ? controller.getPlainText().trim() : '';
    final wrapped = '\$${text.isEmpty ? 'x' : text}\$';
    controller.replaceText(
      sel.start,
      sel.end - sel.start,
      wrapped,
      TextSelection.collapsed(offset: sel.start + wrapped.length),
    );
    if (text.isNotEmpty) {
      controller.updateSelection(
        TextSelection(
          baseOffset: sel.start,
          extentOffset: sel.start + wrapped.length,
        ),
        quill.ChangeSource.local,
      );
      controller.formatSelection(
        quill.Attribute.clone(quill.Attribute.inlineCode, true),
      );
    }
    dismiss();
  }

  void insertHorizontalRule() {
    final sel = controller.selection;
    final needsNl =
        sel.start == 0 ||
        controller.document.getPlainText(sel.start - 1, 1) == '\n';
    final prefix = needsNl ? '' : '\n';
    const line = '— — —';
    final insert = '$prefix$line\n';
    controller.replaceText(
      sel.start,
      sel.end - sel.start,
      insert,
      TextSelection.collapsed(offset: sel.start + insert.length),
    );
    dismiss();
  }

  void _insertStyledBlock(String blockText, quill.Attribute attr) {
    final sel = controller.selection;
    final needsNl =
        sel.start == 0 ||
        controller.document.getPlainText(sel.start - 1, 1) == '\n';
    final prefix = needsNl ? '' : '\n';
    final insert = '$prefix$blockText\n';
    controller.replaceText(
      sel.start,
      sel.end - sel.start,
      insert,
      TextSelection.collapsed(offset: sel.start + insert.length),
    );
    final start = sel.start + prefix.length;
    controller.updateSelection(
      TextSelection(baseOffset: start, extentOffset: start + blockText.length),
      quill.ChangeSource.local,
    );
    controller.formatSelection(quill.Attribute.clone(attr, true));
    dismiss();
  }

  // ---- Menu structure ----

  List<_Entry> entries(BuildContext context) {
    final result = <_Entry>[];
    if (expanded) {
      result.addAll([
        _Entry('Add link', Icons.link, onTap: () => addLink(context)),
        _Entry(
          'Search in ZyNote',
          Icons.search,
          onTap: () => searchInApp(context),
        ),
        _Entry(
          'Format',
          Icons.format_paint,
          children: [
            _Entry(
              'Bold',
              Icons.format_bold,
              onTap: () => toggleSimple(quill.Attribute.bold),
            ),
            _Entry(
              'Italic',
              Icons.format_italic,
              onTap: () => toggleSimple(quill.Attribute.italic),
            ),
            _Entry(
              'Strikethrough',
              Icons.strikethrough_s,
              onTap: () => toggleSimple(quill.Attribute.strikeThrough),
            ),
            _Entry(
              'Inline code',
              Icons.code,
              onTap: () => toggleSimple(quill.Attribute.inlineCode),
            ),
            _Entry(
              'Highlight',
              Icons.border_color,
              onTap: () => toggleHighlight(comment: false),
            ),
            _Entry(
              'Comment',
              Icons.mode_comment_outlined,
              onTap: () => toggleHighlight(comment: true),
            ),
            _Entry(
              'Clear formatting',
              Icons.format_clear,
              onTap: clearFormatting,
            ),
          ],
        ),
        _Entry(
          'Paragraph',
          Icons.subject,
          children: [
            _Entry(
              'Bullet list',
              Icons.format_list_bulleted,
              onTap: () => toggleList('bullet'),
            ),
            _Entry(
              'Numbered list',
              Icons.format_list_numbered,
              onTap: () => toggleList('ordered'),
            ),
            _Entry(
              'Task list',
              Icons.checklist,
              onTap: () => toggleList('checked'),
            ),
            _Entry('Heading 1', Icons.looks_one, onTap: () => toggleHeader(1)),
            _Entry('Heading 2', Icons.looks_two, onTap: () => toggleHeader(2)),
            _Entry('Heading 3', Icons.looks_3, onTap: () => toggleHeader(3)),
            _Entry('Heading 4', Icons.looks_4, onTap: () => toggleHeader(4)),
            _Entry('Heading 5', Icons.looks_5, onTap: () => toggleHeader(5)),
            _Entry('Heading 6', Icons.looks_6, onTap: () => toggleHeader(6)),
            _Entry('Body', Icons.subject, onTap: setBody),
            _Entry('Quote', Icons.format_quote, onTap: toggleQuote),
          ],
        ),
      ]);
    }
    result.addAll([
      _Entry(
        'Insert',
        Icons.add_box_outlined,
        children: [
          _Entry('Footnote', Icons.notes, onTap: () => insertFootnote(context)),
          _Entry('Table', Icons.table_chart_outlined, onTap: insertTable),
          _Entry('Callout', Icons.speaker_notes_outlined, onTap: insertCallout),
          _Entry(
            'Horizontal rule',
            Icons.horizontal_rule,
            onTap: insertHorizontalRule,
          ),
          _Entry('Code block', Icons.data_object, onTap: toggleCodeBlock),
          _Entry('Math block', Icons.functions, onTap: insertMathBlock),
          _Entry(
            'Inline math',
            Icons.calculate_outlined,
            onTap: insertInlineMath,
          ),
        ],
      ),
      _Entry(
        'Edit',
        Icons.edit_outlined,
        children: [
          _Entry('Cut', Icons.content_cut, onTap: cut),
          _Entry('Copy', Icons.copy_outlined, onTap: copy),
          _Entry('Paste', Icons.content_paste_outlined, onTap: () => paste()),
          _Entry(
            'Paste as plain text',
            Icons.content_paste_go_outlined,
            onTap: () => pastePlain(),
          ),
          _Entry('Select all', Icons.select_all, onTap: selectAll),
        ],
      ),
    ]);
    return result;
  }
}

// ---- Desktop (own overlay, decoupled from quill's toolbar) ----

/// Only one desktop context menu may be open at a time.
OverlayEntry? _activeMenuEntry;

class _DesktopContextMenu extends StatefulWidget {
  final _MenuActions actions;
  final bool expanded;
  final Offset anchor;

  const _DesktopContextMenu({
    required this.actions,
    required this.expanded,
    required this.anchor,
  });

  @override
  State<_DesktopContextMenu> createState() => _DesktopContextMenuState();
}

/// Renders nothing itself; it hosts the real menu in a dedicated [OverlayEntry]
/// so quill rebuilding or disposing its toolbar overlay (which happens whenever
/// the editor loses focus, e.g. a SubmenuButton requesting focus on hover)
/// cannot tear the menu down while the user is moving the cursor across it.
class _DesktopContextMenuState extends State<_DesktopContextMenu> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openMenu();
    });
  }

  void _openMenu() {
    _activeMenuEntry?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      opaque: false,
      builder: (context) => _DesktopMenuOverlay(
        actions: widget.actions,
        anchor: widget.anchor,
        onClosed: _removeEntry,
      ),
    );
    _activeMenuEntry = entry;
    widget.actions.onDismissMenu = _removeEntry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _removeEntry() {
    final entry = _activeMenuEntry;
    _activeMenuEntry = null;
    if (entry != null && entry.mounted) entry.remove();
  }

  @override
  void dispose() {
    // Deliberately leave the menu open: quill disposes this widget whenever its
    // selection overlay is rebuilt/removed (for example when the editor loses
    // focus because a submenu button requested it on hover). The menu overlay
    // closes itself when an action runs, the selection collapses, or the editor
    // page is torn down.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _DesktopMenuOverlay extends StatefulWidget {
  final _MenuActions actions;
  final Offset anchor;
  final VoidCallback onClosed;

  const _DesktopMenuOverlay({
    required this.actions,
    required this.anchor,
    required this.onClosed,
  });

  @override
  State<_DesktopMenuOverlay> createState() => _DesktopMenuOverlayState();
}

class _DesktopMenuOverlayState extends State<_DesktopMenuOverlay> {
  final MenuController _menuController = MenuController();
  Timer? _watchdog;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.actions.controller.addListener(_onControllerChanged);
    _watchdog = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!widget.actions.state.mounted) _close();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _menuController.open();
    });
  }

  void _onControllerChanged() {
    if (widget.actions.controller.selection.isCollapsed) _close();
  }

  @override
  void dispose() {
    widget.actions.controller.removeListener(_onControllerChanged);
    _watchdog?.cancel();
    super.dispose();
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    widget.onClosed();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FieldnotesColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final x = widget.anchor.dx
        .clamp(8.0, math.max(8.0, size.width - 260))
        .toDouble();
    final y = widget.anchor.dy + 6;
    final entries = widget.actions.entries(context);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: x,
          top: y,
          child: MenuAnchor(
            controller: _menuController,
            onClose: _close,
            style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(colors.surface),
              elevation: const WidgetStatePropertyAll(6),
              side: WidgetStatePropertyAll(BorderSide(color: colors.border)),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(vertical: 4),
              ),
            ),
            menuChildren: [
              for (final entry in entries) _desktopEntry(context, entry),
            ],
            child: const SizedBox(width: 1, height: 1),
          ),
        ),
      ],
    );
  }

  Widget _desktopEntry(BuildContext context, _Entry entry) {
    if (entry.isSubmenu) {
      return SubmenuButton(
        leadingIcon: Icon(entry.icon, size: 18),
        menuChildren: [
          for (final child in entry.children!) _desktopEntry(context, child),
        ],
        child: Text(entry.label),
      );
    }
    return MenuItemButton(
      leadingIcon: Icon(entry.icon, size: 18),
      onPressed: entry.onTap,
      child: Text(entry.label),
    );
  }
}

// ---- Mobile (bottom sheet) ----

class _MobileContextMenu extends StatefulWidget {
  final _MenuActions actions;
  final bool expanded;

  const _MobileContextMenu({required this.actions, required this.expanded});

  @override
  State<_MobileContextMenu> createState() => _MobileContextMenuState();
}

class _MobileContextMenuState extends State<_MobileContextMenu> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => _MobileSheet(actions: widget.actions),
      ).whenComplete(() {
        if (mounted) widget.actions.dismiss();
      });
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _MobileSheet extends StatelessWidget {
  final _MenuActions actions;

  const _MobileSheet({required this.actions});

  @override
  Widget build(BuildContext context) {
    final entries = actions.entries(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            children: [
              for (final entry in entries) _mobileEntry(context, entry),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mobileEntry(BuildContext context, _Entry entry) {
    final colors = FieldnotesColors.of(context);
    if (entry.isSubmenu) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: Text(
              entry.label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.accentSecondary,
                letterSpacing: 1.1,
              ),
            ),
          ),
          for (final child in entry.children!)
            ListTile(
              leading: Icon(child.icon, size: 20),
              title: Text(child.label),
              onTap: () {
                child.onTap?.call();
                Navigator.pop(context);
              },
            ),
        ],
      );
    }
    return ListTile(
      leading: Icon(entry.icon, size: 20),
      title: Text(entry.label),
      onTap: () {
        entry.onTap?.call();
        Navigator.pop(context);
      },
    );
  }
}
