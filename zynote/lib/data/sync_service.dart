import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'local/app_database.dart';
import 'models/folder.dart';
import 'models/note.dart';
import 'models/user_settings.dart';

class SyncService {
  final AppDatabase _db;
  final SupabaseClient _client;

  RealtimeChannel? _notesChannel;
  RealtimeChannel? _foldersChannel;
  String? _uid;
  Timer? _syncTimer;

  final StreamController<bool> _online = StreamController<bool>.broadcast();
  Stream<bool> get online => _online.stream;

  SyncService(this._db, this._client);

  Future<void> start(String uid) async {
    if (_uid == uid && _notesChannel != null) return;
    _uid = uid;
    _notesChannel?.unsubscribe();
    _foldersChannel?.unsubscribe();

    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => pushAllPending(),
    );

    await pullAll();
    await pushAllPending();
    _subscribeNotesRealtime(uid);
    _subscribeFoldersRealtime(uid);
  }

  void dispose() {
    _syncTimer?.cancel();
    _notesChannel?.unsubscribe();
    _foldersChannel?.unsubscribe();
    _online.close();
  }

  /// Manual "reload / sync now": pulls remote changes and pushes anything
  /// that is still pending locally.
  Future<void> reload() => pullAll();

  // ---- Realtime ----

  void _subscribeNotesRealtime(String uid) {
    _notesChannel = _client
        .channel('notes-sync-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notes',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (payload) {
            if (payload.eventType == PostgresChangeEvent.delete) {
              final oldId =
                  (payload.oldRecord['id'] ?? payload.newRecord['id'])
                      as String?;
              if (oldId != null) _db.deleteRow(oldId);
              return;
            }
            final record = payload.newRecord;
            if (record.isEmpty) return;
            _applyRemote(NoteModel.fromSupabase(record));
          },
        )
        .subscribe((status, [error]) {
          _online.add(status == RealtimeSubscribeStatus.subscribed);
        });
  }

  void _subscribeFoldersRealtime(String uid) {
    _foldersChannel = _client
        .channel('folders-sync-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'folders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (payload) {
            if (payload.eventType == PostgresChangeEvent.delete) {
              final oldId =
                  (payload.oldRecord['id'] ?? payload.newRecord['id'])
                      as String?;
              if (oldId != null) _db.deleteFolder(oldId);
              return;
            }
            final record = payload.newRecord;
            if (record.isEmpty) return;
            _applyRemoteFolder(FolderModel.fromSupabase(record));
          },
        )
        .subscribe((status, [error]) {});
  }

  // ---- Notes ----

  Future<void> saveNote(NoteModel note) async {
    await _db.upsertNote(
      note.toCompanion().copyWith(
        needsSync: const Value(true),
        updatedAt: Value(note.updatedAt),
      ),
    );
    await pushNote(note);
  }

  Future<void> createNote(NoteModel note) async {
    await _db.upsertNote(note.toCompanion());
    await pushNote(note);
  }

  Future<void> softDelete(String id) async {
    final row = await _db.getNoteById(id);
    if (row == null) return;
    final note = NoteModel.fromRow(row).asDeleted();
    await _db.upsertNote(
      note.toCompanion().copyWith(needsSync: const Value(true)),
    );
    await pushNote(note);
  }

  Future<void> restoreNote(String id) async {
    final row = await _db.getNoteById(id);
    if (row == null) return;
    final note = NoteModel.fromRow(
      row,
    ).copyWith(clearDeletedAt: true, pendingDelete: false);
    await saveNote(note);
  }

  Future<void> deleteForever(String id) async {
    // Mark the row for deletion so it can never silently reappear on the
    // next pull. If we are online the row is removed immediately.
    await _db.markPendingDelete(id);
    try {
      await _client.from('notes').delete().eq('id', id);
      await _db.deleteRow(id);
    } catch (e) {
      // Offline — row stays flagged as pendingDelete and is retried by the
      // periodic sync / reload.
      debugPrint('Sync: deleteForever offline, retrying later: $e');
    }
  }

  Future<void> hardDeleteLocally(String id) => _db.deleteRow(id);

  /// Retries a permanent delete for a local row that is flagged [pendingDelete].
  Future<void> _flushPendingNoteDelete(String id) async {
    try {
      await _client.from('notes').delete().eq('id', id);
      await _db.deleteRow(id);
    } catch (e) {
      debugPrint('Sync: pending note delete retry failed: $e');
    }
  }

  Future<void> pushNote(NoteModel note) async {
    try {
      await _client.from('notes').upsert(note.toSupabase(), onConflict: 'id');
      await _db.clearNeedsSync(note.id);
    } catch (e) {
      // Offline — entry keeps needsSync flag and is retried on next sync.
      debugPrint('Sync: pushNote failed for ${note.id}: $e');
    }
  }

  // ---- Folders ----

  Future<void> createFolder(FolderModel folder) async {
    await _db.upsertFolder(folder.toCompanion());
    await pushFolder(folder);
  }

  Future<void> saveFolder(FolderModel folder) async {
    await _db.upsertFolder(
      folder.toCompanion().copyWith(needsSync: const Value(true)),
    );
    await pushFolder(folder);
  }

  Future<void> deleteFolder(String id) async {
    await _db.markFolderPendingDelete(id);
    try {
      await _client.from('folders').delete().eq('id', id);
      await _db.deleteFolder(id);
    } catch (e) {
      // Offline — folder stays flagged and is retried by periodic sync.
      debugPrint('Sync: deleteFolder offline, retrying later: $e');
    }
  }

  Future<void> _flushPendingFolderDelete(String id) async {
    try {
      await _client.from('folders').delete().eq('id', id);
      await _db.deleteFolder(id);
    } catch (e) {
      debugPrint('Sync: pending folder delete retry failed: $e');
    }
  }

  Future<void> pushFolder(FolderModel folder) async {
    try {
      await _client
          .from('folders')
          .upsert(folder.toSupabase(), onConflict: 'id');
      await _db.clearFolderNeedsSync(folder.id);
    } catch (e) {
      // Offline — retried on next sync.
      debugPrint('Sync: pushFolder failed for ${folder.id}: $e');
    }
  }

  // ---- Settings ----

  Future<void> saveSettings(UserSettingsModel settings) async {
    await _db.upsertSettings(
      settings.toCompanion().copyWith(needsSync: const Value(true)),
    );
    await pushSettings(settings);
  }

  Future<void> pushSettings(UserSettingsModel settings) async {
    try {
      await _client
          .from('user_settings')
          .upsert(settings.toSupabase(), onConflict: 'user_id');
      await _db.clearSettingsNeedsSync(settings.userId);
    } catch (e) {
      // Offline — retried on next sync.
      debugPrint('Sync: pushSettings failed for ${settings.userId}: $e');
    }
  }

  // ---- Sync orchestration ----

  Future<void> pushAllPending() async {
    for (final row in await _db.getNotesNeedingSync()) {
      final note = NoteModel.fromRow(row);
      if (note.pendingDelete) {
        await _flushPendingNoteDelete(note.id);
      } else {
        await pushNote(note);
      }
    }
    for (final row in await _db.getFoldersNeedingSync()) {
      final folder = FolderModel.fromRow(row);
      if (folder.pendingDelete) {
        await _flushPendingFolderDelete(folder.id);
      } else {
        await pushFolder(folder);
      }
    }
    for (final row in await _db.getSettingsNeedingSync()) {
      await pushSettings(UserSettingsModel.fromRow(row));
    }
  }

  Future<void> pullAll() async {
    await _pullNotes();
    await _pullFolders();
    await _pullSettings();
    await pushAllPending();
  }

  Future<void> _pullNotes() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final rows = await _client.from('notes').select().eq('user_id', uid);
      final notes = (rows as List)
          .map((e) => NoteModel.fromSupabase(e as Map<String, dynamic>))
          .toList();
      for (final remote in notes) {
        await _applyRemote(remote);
      }
    } catch (e) {
      // Offline — rely on cached local data.
      debugPrint('Sync: pull notes failed: $e');
    }
  }

  Future<void> _pullFolders() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final rows = await _client.from('folders').select().eq('user_id', uid);
      final folders = (rows as List)
          .map((e) => FolderModel.fromSupabase(e as Map<String, dynamic>))
          .toList();
      for (final remote in folders) {
        await _applyRemoteFolder(remote);
      }
    } catch (e) {
      // Offline — rely on cached local data.
      debugPrint('Sync: pull folders failed: $e');
    }
  }

  Future<void> _pullSettings() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final rows = await _client
          .from('user_settings')
          .select()
          .eq('user_id', uid);
      if (rows.isNotEmpty) {
        final settings = UserSettingsModel.fromSupabase(rows.first);
        final local = await _db.getSettings(uid);
        if (local == null || settings.updatedAt.isAfter(local.updatedAt)) {
          await _db.upsertSettings(settings.toCompanion());
        }
      }
    } catch (e) {
      // Offline.
      debugPrint('Sync: pull settings failed: $e');
    }
  }

  Future<void> _applyRemote(NoteModel remote) async {
    final local = await _db.getNoteById(remote.id);
    if (local != null && local.pendingDelete) {
      // This row is flagged for permanent deletion locally; do not resurrect
      // it from a stale remote copy.
      return;
    }
    if (local == null || remote.updatedAt.isAfter(local.updatedAt)) {
      await _db.upsertNote(remote.toCompanion());
    }
  }

  Future<void> _applyRemoteFolder(FolderModel remote) async {
    final local = await _db.getFolderById(remote.id);
    if (local != null && local.pendingDelete) return;
    if (local == null || remote.updatedAt.isAfter(local.updatedAt)) {
      await _db.upsertFolder(remote.toCompanion());
    }
  }
}
