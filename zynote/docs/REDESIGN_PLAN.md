# ZyNote Redesign — Implementation Plan

Status: approved (2026-08-06) · Execution: phased with checkpoint · Source prompt: `../zynote-redesign-prompt.md`

## Decisions
- Execution: phased with a review checkpoint after the visual/UI overhaul (Phase 4).
- Fonts: bundle TTF assets (Space Grotesk, Inter, JetBrains Mono) — offline-safe, ~1-2MB.
- Selection-based contextual formatting (§4.3): included this pass.
- Move-to-folder: menu only (long-press / overflow) — no drag-and-drop.
- Theme override in Settings syncs via `user_settings` table.

## Phases
1. **Phase 0** — Design tokens + bundled fonts + light/dark/system theming (`core/theme.dart`, `app.dart`, pubspec assets).
2. **Phase 1** — Drift schema v1→v2: `notes.folder_id/pinned/tags(text JSON)`; new `folders` + `user_settings` tables; NoteModel fields + FolderModel + UserSettingsModel; build_runner regen.
3. **Phase 2** — Idempotent `database_migration.sql` (skips existing `deleted_at`); sync layer: folder/settings push+pull+realtime, new note fields, hard-delete-remote for "Delete forever".
4. **Phase 3** — Responsive shell: desktop sidebar (search, All/Pinned/Trash, tinted folder tabs, new folder), mobile drawer; notes list with pinned section, tag chips, folder filter, empty states.
5. **Phase 4** — Editor rebuild: Space Grotesk title, centered ~700px body, slim 7-tool persistent toolbar + `⋯ More` sheet, selection-based floating contextual toolbar, pin/move-to-folder in overflow.
   → **CHECKPOINT — user review**
6. **Phase 5** — Settings/profile screen (account, appearance, sync, export .md, about).

## Design tokens (Fieldnotes)
| Token | Light | Dark |
|---|---|---|
| background | `#F4F5F1` | `#1B2430` |
| surface | `#FFFFFF` | `#232E3D` |
| border | `#DDE0D8` | `#324156` |
| text-primary | `#232B33` | `#EDEAE3` |
| text-muted | `#6B7280` | `#8D97A6` |
| accent | `#E8734A` | `#F08760` |
| accent-secondary | `#4F8A82` | `#63A69C` |
| danger | `#C7503B` | `#E37260` |

Typography: Space Grotesk (display/titles), Inter (body/editor), JetBrains Mono (metadata/sync/labels).

## Key technical notes
- `flutter_quill` 11.5.0 public API only: `QuillSimpleToolbar` + `QuillSimpleToolbarConfig.show*` flags for the persistent row; second toolbar in the "More" sheet. Individual buttons are NOT exported publicly.
- Drift has no array type → tags stored as JSON text locally, `text[]` in Supabase.
- Supabase migration must be idempotent; `deleted_at` already exists in `notes`.

## Verification
`flutter analyze` · `flutter test` · `flutter build apk --debug` + `flutter build windows --debug` (with real `--dart-define` SUPABASE_URL/ANON_KEY) · install on phone (serial FI5SHMON6LSOAE75) · Windows exe smoke test · sync sanity check.
