# ZyNote — Notes App Plan

Flutter (Windows + Android) + Supabase (Auth + Postgres + Realtime).

## Decisions (confirmed)
- State management: **Riverpod**
- Offline / local storage: **Drift (SQLite)** — source of truth for display, background sync with Supabase
- Editor: **Rich text** via `flutter_quill` (Delta JSON stored in `body`)

## Architecture

```
Flutter UI (riverpod)
      |
      |-- Local: Drift (SQLite)  -- source of truth for display/offline
      |-- Remote: Supabase       -- Postgres notes table + Auth + Realtime
      `-- SyncService: push local edits, pull + realtime remote edits
```

- Local-first: notes read/written to SQLite instantly (works offline). Each note has `updated_at`.
- Sync: on startup/login -> pull remote into local (upsert). On edit -> debounced upsert to Supabase. Realtime stream pushes other-device changes. Conflicts = last-write-wins on `updated_at`.
- Auth: native Google Sign-In via `google_sign_in` -> `supabase.auth.signInWithIdToken` (Android + Windows).

## Packages

`supabase_flutter`, `google_sign_in`, `flutter_riverpod`, `drift`,
`sqlite3_flutter_libs`, `sqflite_common_ffi` (Windows), `flutter_quill`, `uuid`, `intl`.

## Database schema

```sql
create table notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text default '',
  body text default '',        -- Flutter Quill Delta JSON
  preview text default '',      -- plain-text excerpt for list tiles
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  deleted_at timestamptz        -- soft delete so sync propagates it
);
alter table notes enable row level security;
-- policies: select/insert/update/delete with auth.uid() = user_id
-- trigger to bump updated_at on update
-- enable realtime on the table
```

- RLS + user_id = each user only sees their own notes.
- Free tier is ample for a notes-only app.
- Realtime concurrency cap (200) is irrelevant at this scale.

## Setup steps

1. `flutter create zynote --platforms=windows,android` + add deps
2. Supabase: new project -> Auth -> Google provider (Web client ID). Create `notes` table + RLS + realtime.
3. Google Cloud Console -> OAuth consent screen -> Web client ID (serverClientId) + Android client ID (app SHA-1). Authorized redirect: `https://<project>.supabase.co/auth/v1/callback`.
4. Android manifest: INTERNET, `launchMode="singleTop"`, deep-link intent filter for `com.googleusercontent.apps.<clientId>://`.
5. Supabase init with `--dart-define` SUPABASE_URL / SUPABASE_ANON_KEY + Web client ID.

## Code structure

```
lib/
  main.dart
  core/theme, widgets, constants
  auth/auth_service.dart, login_page.dart, splash.dart
  data/models/note.dart
  data/local/app_database.dart      # Drift tables
  data/notes_repository.dart         # local + remote + reconcile
  data/sync_service.dart             # push, pull, realtime listener
  data/supabase_client.dart
  features/notes_list_page.dart, editor_page.dart   # Quill + debounced autosave
  home_page.dart                     # auth-gated shell
```

## Build order

1. `flutter create` + deps
2. Supabase project + schema + RLS + realtime
3. Supabase/GCP auth wiring + Android manifest
4. Drift DB + auth service + login screen (test Android + Windows)
5. Notes repo + sync service (push/pull/realtime)
6. List UI + Quill editor with autosave + delete
7. Polish: sync status, offline banner, error handling