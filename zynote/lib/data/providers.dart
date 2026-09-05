import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_service.dart';
import 'local/app_database.dart';
import 'models/folder.dart';
import 'models/note.dart';
import 'sync_service.dart';
import 'view_state.dart';

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

final noteViewProvider = StateProvider<NoteView>((ref) => const AllNotesView());

final searchQueryProvider = StateProvider<String>((ref) => '');

/// Whether the desktop sidebar is collapsed to an icon rail. Local only.
final sidebarCollapsedProvider = StateProvider<bool>((ref) => false);

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('AppDatabase must be provided at root.'),
);

final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(ref.watch(supabaseClientProvider)),
);

/// Non-disposable: the sync service must stay alive for the whole session so
/// realtime subscriptions and the periodic pending-sync retry keep running
/// (an autoDispose version gets dropped once nothing watches it on desktop).
final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    ref.watch(appDatabaseProvider),
    ref.watch(supabaseClientProvider),
  ),
);

final onlineStatusProvider = StreamProvider.autoDispose<bool>(
  (ref) => ref.watch(syncServiceProvider).online,
);

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(authServiceProvider).authStateChanges,
);

final foldersStreamProvider = StreamProvider<List<FolderModel>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchFolders().map(
    (rows) => rows.map(FolderModel.fromRow).toList(),
  );
});

/// Notes for the currently selected view, filtered by search query.
final visibleNotesProvider = StreamProvider<List<NoteModel>>((ref) {
  final view = ref.watch(noteViewProvider);
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final db = ref.watch(appDatabaseProvider);

  final Stream<List<Note>> source;
  if (view is TrashView) {
    source = db.watchTrash();
  } else if (view is FolderView) {
    source = db.watchNotesInFolder(view.folderId);
  } else {
    source = db.watchNotes();
  }

  return source.map((rows) {
    final notes = rows.map(NoteModel.fromRow).where((note) {
      if (view is PinnedView && !note.pinned) return false;
      return true;
    });
    if (query.isEmpty) return notes.toList();
    return notes
        .where(
          (n) =>
              n.title.toLowerCase().contains(query) ||
              n.body.toLowerCase().contains(query) ||
              n.tags.any((t) => t.toLowerCase().contains(query)),
        )
        .toList();
  });
});
