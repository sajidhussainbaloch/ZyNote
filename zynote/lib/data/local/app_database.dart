import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get preview => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get folderId => text().nullable()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  BoolColumn get needsSync => boolean().withDefault(const Constant(false))();
  BoolColumn get pendingDelete =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Folders extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();
  TextColumn get color => text().withDefault(const Constant('#4F8A82'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get needsSync => boolean().withDefault(const Constant(false))();
  BoolColumn get pendingDelete =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class UserSettings extends Table {
  TextColumn get userId => text()();
  TextColumn get theme => text().withDefault(const Constant('system'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get needsSync => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {userId};
}

@DriftDatabase(tables: [Notes, Folders, UserSettings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(notes, notes.folderId);
        await m.addColumn(notes, notes.pinned);
        await m.addColumn(notes, notes.tags);
        await m.createTable(folders);
        await m.createTable(userSettings);
      }
      if (from < 3) {
        await m.addColumn(notes, notes.pendingDelete);
        await m.addColumn(folders, folders.pendingDelete);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static Future<AppDatabase> open() async {
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, 'zynote.sqlite'));
    return AppDatabase(NativeDatabase.createInBackground(file));
  }

  // ---- Notes ----

  Future<List<Note>> getAllNotes() =>
      (select(notes)..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();

  Stream<List<Note>> watchNotes() {
    final query = select(notes)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.pinned),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);
    return query.watch();
  }

  Stream<List<Note>> watchNotesInFolder(String folderId) {
    final query = select(notes)
      ..where((t) => t.deletedAt.isNull() & t.folderId.equals(folderId))
      ..orderBy([
        (t) => OrderingTerm.desc(t.pinned),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);
    return query.watch();
  }

  Stream<List<Note>> watchUnfiledNotes() {
    final query = select(notes)
      ..where((t) => t.deletedAt.isNull() & t.folderId.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.pinned),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);
    return query.watch();
  }

  Stream<List<Note>> watchTrash() {
    final query = select(notes)
      ..where((t) => t.deletedAt.isNotNull())
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    return query.watch();
  }

  Future<List<Note>> searchNotes(String query) {
    final pattern = '%${query.toLowerCase()}%';
    final q = select(notes)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            (t.title.lower().like(pattern) |
                t.body.lower().like(pattern) |
                t.tags.lower().like(pattern)),
      )
      ..orderBy([
        (t) => OrderingTerm.desc(t.pinned),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);
    return q.get();
  }

  Future<List<Note>> getNotesNeedingSync() =>
      (select(notes)..where((t) => t.needsSync.equals(true))).get();

  Future<Note?> getNoteById(String id) =>
      (select(notes)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> upsertNote(NotesCompanion entry) =>
      into(notes).insertOnConflictUpdate(entry);

  Future<void> clearNeedsSync(String id) =>
      (update(notes)..where((t) => t.id.equals(id))).write(
        const NotesCompanion(needsSync: Value(false)),
      );

  Future<void> markPendingDelete(String id) =>
      (update(notes)..where((t) => t.id.equals(id))).write(
        NotesCompanion(
          pendingDelete: const Value(true),
          needsSync: const Value(true),
          deletedAt: Value(DateTime.now()),
        ),
      );

  Future<void> deleteRow(String id) =>
      (delete(notes)..where((t) => t.id.equals(id))).go();

  Future<void> clearAll() => delete(notes).go();

  // ---- Folders ----

  Stream<List<Folder>> watchFolders() {
    final query = select(folders)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    return query.watch();
  }

  Future<Folder?> getFolderById(String id) =>
      (select(folders)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<Folder>> getFoldersNeedingSync() =>
      (select(folders)..where((t) => t.needsSync.equals(true))).get();

  Future<void> upsertFolder(FoldersCompanion entry) =>
      into(folders).insertOnConflictUpdate(entry);

  Future<void> clearFolderNeedsSync(String id) =>
      (update(folders)..where((t) => t.id.equals(id))).write(
        const FoldersCompanion(needsSync: Value(false)),
      );

  Future<void> markFolderPendingDelete(String id) =>
      (update(folders)..where((t) => t.id.equals(id))).write(
        const FoldersCompanion(
          pendingDelete: Value(true),
          needsSync: Value(true),
        ),
      );

  Future<void> deleteFolder(String id) async {
    await (update(notes)..where((t) => t.folderId.equals(id))).write(
      const NotesCompanion(folderId: Value(null)),
    );
    await (delete(folders)..where((t) => t.id.equals(id))).go();
  }

  // ---- User settings ----

  Future<UserSetting?> getSettings(String userId) => (select(
    userSettings,
  )..where((t) => t.userId.equals(userId))).getSingleOrNull();

  Future<List<UserSetting>> getSettingsNeedingSync() =>
      (select(userSettings)..where((t) => t.needsSync.equals(true))).get();

  Future<void> upsertSettings(UserSettingsCompanion entry) =>
      into(userSettings).insertOnConflictUpdate(entry);

  Future<void> clearSettingsNeedsSync(String userId) =>
      (update(userSettings)..where((t) => t.userId.equals(userId))).write(
        const UserSettingsCompanion(needsSync: Value(false)),
      );
}
