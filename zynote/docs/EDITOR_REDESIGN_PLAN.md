# ZyNote — Editor Redesign + Bug Fix Plan

Status: approved (2026-08-06) · Supabase project: "Project35" (management API via PAT)

## Root causes (verified)
1. **Sync broken** — Supabase migration never applied: `notes.folder_id` missing (HTTP 400),
   `folders` + `user_settings` tables missing (HTTP 404). Every push is silently swallowed
   by `catch (_)` in `sync_service.dart`.
2. **Notes created inside a folder don't stay there** — `home_page._openEditor` pushes
   `EditorPage()` without a folder; `_save` calls `NoteModel.createNew` without `folderId`.
3. **`debugNeedsLayout` assertion** (rendering/object.dart:4179) — fires from
   `RenderObject.scheduleLayoutCallback` (only caller: `LayoutBuilder`) when a `LayoutBuilder`
   inside a skipped/obstructed OverlayEntry is re-scheduled. Manual `OverlayEntry` +
   `CompositedTransformFollower` More-popover is the prime suspect.
4. No existing sidebar-collapse control; user email footer text sits at the bottom of the
   sidebar (sidebar.dart:132-140) — remove/hide it.
5. Trash is a standalone top-right IconButton in the editor; no three-dot per note row.

## Steps
1. **Sync fix** — apply `database_migration.sql` via Supabase management API; surface push
   errors with `debugPrint` instead of silent catch; optional sync-failed toast.
2. **Folder-save fix** — `EditorPage.initialFolderId`; home FAB passes current `FolderView`
   folderId; `_save` passes it to `NoteModel.createNew`.
3. **Obsidian-like editor**
   - AppBar: centered editable title (hint "Untitled"), no bottom border/elevation; three-dot
     menu top-right = Pin/Unpin · Move to folder · Delete. Standalone delete button removed.
   - Body: centered 720px `QuillEditor.basic`, `expands: true`, wrapped in `RepaintBoundary`.
     No persistent toolbar.
   - Context menu (`contextMenuBuilder`):
     - Desktop: nested `MenuAnchor` at `state.contextMenuAnchors`.
     - Mobile: touch-friendly `showModalBottomSheet`.
     - Selected text: **Add link** (URL dialog) · **Search in ZyNote** (set searchQuery +
       navigate back to list).
     - Format ▸ B / I / S / Inline code / Highlight / Comment (marker) / Clear formatting.
     - Paragraph ▸ Bullet / Numbered / Task list / H1–H6 / = Body / > Quote.
     - Insert ▸ Footnote / Table / Callout / — Horizontal rule / Code block / Σ Math block.
     - Edit ▸ Cut / Copy / Paste / Paste as plain text / Select all.
     - No selection: Edit + Insert only.
   - Approximations (render + persist + sync as Delta): Footnote = superscript `[n]` +
     appended footnote text; Table = markdown table in code block; Callout = quote with
     emoji prefix; Math = `$…$` in `Attribute.code`; Comment = yellow marker; HR = divider
     block or `---`.
4. **Sidebar & list** — collapse toggle (`sidebarCollapsedProvider`, local); ~64px icon rail
   on desktop; remove email footer; trailing three-dot on each NoteTile (Pin/Move/Delete),
   keep long-press.
5. **Windows smoothness** — remove manual overlay popover (fixes assert); guard `_save`
   against overlapping runs; `RepaintBoundary` around editor; verify release exe.
6. **Logos** — `flutter_launcher_icons` from `logo 1@3x.png` (Android mipmaps + Windows
   `app_icon.ico`); `android:label` -> "ZyNote"; Windows window title -> "ZyNote"; in-app
   logo in sidebar header, mobile AppBar, splash/login.

## Verification
`flutter analyze` · `flutter test` · `flutter build apk --debug` · `flutter build windows
--debug`/`--release` (with `--dart-define` SUPABASE_URL/ANON_KEY) · install on phone
(OPPO FI5SHMON6LSOAE75) · Windows exe smoke test · post-migration sync sanity check.
