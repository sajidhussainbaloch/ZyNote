# ZyNote Redesign — Implementation Prompt

Paste this whole document to your AI coding assistant working on the ZyNote
Flutter app. It covers: what's wrong today, a real visual identity, an
editor rebuild, new features, and the Supabase schema changes needed to
support them.

---

## 1. Current state (for context)

ZyNote is a Flutter notes app (Windows + Android) that authenticates and
syncs through Supabase. Right now:

- Visual design is the default Flutter/Material starter look: pale lavender
  background, default system font, no accent color, no distinct identity.
- The editor toolbar shows ~24 icons at once (undo/redo, font, font size,
  bold, italic, underline, strikethrough, code, subscript, superscript,
  text color, highlight, clear formatting, heading style, numbered list,
  bullet list, checklist, code block, quote, indent, outdent, link, search)
  with no grouping or hierarchy.
- On mobile this toolbar wraps to 2–3 rows and eats a large chunk of the
  screen before any text is even typed.
- The Windows build is the same narrow single-column layout as mobile,
  just stretched — it doesn't use the extra width for anything.
- The notes list is flat: no folders, no pinning, no tags, no way to
  distinguish notes beyond title + one-line preview + date.
- There's no profile/settings screen.

## 2. Goals

1. Give the app a real, specific visual identity — not another generic
   Material default.
2. Rebuild the editor toolbar around progressive disclosure: show a small
   set of common tools always, hide the rest behind a clear "more" affordance.
3. Make the Windows/desktop layout use its width: a persistent folder
   sidebar instead of a stretched phone screen.
4. Add folders, pinning, tags, search, trash, and a settings/profile screen.
5. Keep everything syncing through Supabase exactly as it does now — these
   are additive schema changes, not a rebuild of the sync layer.

---

## 3. Visual identity — "Fieldnotes" direction

Move off the default Material palette entirely. Direction: a well-used
field notebook — something with warmth and a bit of grit, not a corporate
productivity tool.

**Color tokens** (support both a light and dark variant, same accent):

| Token | Light mode | Dark mode |
|---|---|---|
| `background` | `#F4F5F1` (cool paper, faint green-grey — not stark white) | `#1B2430` (deep navy-charcoal) |
| `surface` (cards, sidebar) | `#FFFFFF` | `#232E3D` |
| `border` | `#DDE0D8` | `#324156` |
| `text-primary` | `#232B33` | `#EDEAE3` |
| `text-muted` | `#6B7280` | `#8D97A6` |
| `accent` (primary — pins, active states, CTAs) | `#E8734A` (warm coral-ember) | `#F08760` |
| `accent-secondary` (folders, tags) | `#4F8A82` (dusty teal) | `#63A69C` |
| `danger` | `#C7503B` | `#E37260` |

**Typography:**
- Display / titles / note headings: **Space Grotesk** (geometric, a bit
  unusual, gives the app a distinct voice) — medium weight, used sparingly.
- Body / editor text: **Inter** or **IBM Plex Sans** — this is what people
  read and write in all day, keep it clean and highly legible.
- Metadata / timestamps / sync status / labels: **JetBrains Mono** — small,
  quiet, gives structural info its own visual register.

**Signature element:** folders render as literal overlapping tab shapes in
the sidebar (like a physical folder tab), each tinted with its own color
from a small curated palette. This is the one place to spend visual
"boldness" — keep everything else disciplined and quiet around it.

**General rules:**
- One accent color used deliberately (pin indicator, active folder, primary
  buttons, focus states) — not scattered everywhere.
- Generous whitespace over dense grouping; the current UI's problem isn't
  too little content, it's too little breathing room.
- Empty states get real design attention (see §6) — don't leave them as a
  blank white rectangle.
- Respect system light/dark preference by default; let the user override
  it in Settings (§6).

---

## 4. Editor redesign

### 4.1 Persistent toolbar (always visible) — mobile and desktop

Keep only the tools used constantly:

`Bold · Italic · Underline · Bullet list · Numbered list · Checklist · Link`

Single row, generous touch targets (min 40×40 on mobile), never wraps.

### 4.2 "More formatting" overflow

Everything else — strikethrough, code, code block, subscript, superscript,
text color, highlight, clear formatting, quote — lives behind a single
`⋯ More` button that opens a compact sheet (bottom sheet on mobile, popover
on desktop). This is the progressive-disclosure fix: rare tools stop
costing permanent screen space.

### 4.3 Selection-based formatting (recommended upgrade)

Rather than a toolbar that's always fighting for space above the keyboard,
adopt the Notion/Bear pattern: formatting options for **selected text**
appear in a small floating toolbar right above the selection. The
persistent bottom/top toolbar becomes mostly about **inserting** things
(lists, checklists, images, dividers) via a `+` control, while formatting
existing text happens contextually. This alone fixes most of the mobile
cramped-toolbar complaint.

### 4.4 Mobile-specific fixes

- Toolbar docks directly above the keyboard, not at a fixed screen
  position — it should move with the keyboard, not get covered by it.
  On the mobile screenshot, this toolbar is the exact thing eating a third
  of the phone screen — cut it down using the collapse in §4.1–4.2 and this
  goes away.
- Title field and body field need clearer visual separation (the title
  currently doesn't feel distinct from the body — give it the display font
  from §3 and more weight).

### 4.5 Desktop-specific fixes

- Editor gets a comfortable max content width (~680–720px) centered in the
  available space, not full-bleed — long line lengths hurt readability.
- Toolbar can afford to show a couple more tools inline (desktop has more
  horizontal room) but keep the same "common vs. more" split — don't just
  dump all 24 icons back in because there's space.

---

## 5. New features

### 5.1 Folders
- Sidebar section listing folders (desktop: always visible; mobile: a
  drawer or top tab).
- "All Notes" and "Pinned" as built-in smart views above user folders.
- Each note belongs to exactly one folder (nullable — unfiled notes stay
  in "All Notes").
- Drag-and-drop (desktop) or long-press → "Move to folder" (mobile).

### 5.2 Pinning
- Pin icon on each note row and inside the editor toolbar's overflow menu.
- Pinned notes float to a "Pinned" section at the top of the current view,
  regardless of folder.

### 5.3 Tags
- Freeform tags per note (separate from folders — folders are one-per-note
  structure, tags are many-per-note cross-cutting labels).
- Tag chips shown on the note row; tappable to filter.

### 5.4 Search
- Promote search out of the editor toolbar into the main notes list (a
  persistent search field at the top of the sidebar/list), searching
  title + body + tags across all folders.

### 5.5 Trash
- Deleting a note soft-deletes it (moves to Trash, doesn't hard-delete).
- Trash view lists deleted notes with "Restore" and "Delete forever."
- Auto-purge trash after 30 days (can be a scheduled Supabase function
  later — not required for v1).

### 5.6 Settings / Profile screen
Reachable from the icon currently sitting alone in the top-right corner.
Include:
- Account: Google email, avatar, sign out.
- Appearance: Light / Dark / System theme toggle.
- Sync status: last synced time, manual "Sync now," a link explaining
  the offline/pause behavior if relevant.
- Data: export all notes (plain text/markdown), a note about the free-tier
  backup limitations if applicable.
- About: app version.

---

## 6. Empty states (part of visual identity, not an afterthought)

- **No notes in a folder:** short line in the muted/mono style + a single
  clear action ("New note in {folder name}"), not just blank space.
- **No search results:** state what was searched for and suggest checking
  Trash or another folder.
- **Empty trash:** reassuring, quiet — "Nothing here. Deleted notes will
  show up for 30 days."

---

## 7. Supabase schema changes

Additive migration — doesn't touch existing note sync behavior.

```sql
-- Folders
create table folders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users not null default auth.uid(),
  name text not null,
  color text not null default '#4F8A82',
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

alter table folders enable row level security;
create policy "Users manage their own folders"
  on folders for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

alter publication supabase_realtime add table folders;

-- Extend notes
alter table notes add column folder_id uuid references folders(id) on delete set null;
alter table notes add column pinned boolean not null default false;
alter table notes add column tags text[] not null default '{}';
alter table notes add column deleted_at timestamptz;

-- User settings (theme, etc. — syncs across devices)
create table user_settings (
  user_id uuid primary key references auth.users not null default auth.uid(),
  theme text not null default 'system', -- 'light' | 'dark' | 'system'
  updated_at timestamptz not null default now()
);

alter table user_settings enable row level security;
create policy "Users manage their own settings"
  on user_settings for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
```

Notes:
- "All Notes" view = `select * from notes where deleted_at is null`.
- Trash view = `select * from notes where deleted_at is not null`.
- Deleting = `update notes set deleted_at = now()`, not an actual `delete`.
- Restoring = `update notes set deleted_at = null`.

---

## 8. Suggested build order

1. Design tokens first (colors, fonts) applied globally — this alone will
   make the app feel dramatically less generic before touching any layout.
2. Desktop sidebar + folder list (highest-visibility fix for the "boring
   on Windows" complaint).
3. Editor toolbar collapse (§4.1–4.2) — biggest usability fix, especially
   on mobile.
4. Folders + pinning (schema + UI).
5. Tags + search promotion.
6. Trash.
7. Settings/profile screen.
8. Selection-based contextual formatting (§4.3) — bigger lift, do last.
