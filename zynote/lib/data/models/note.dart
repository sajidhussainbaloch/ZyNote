import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../local/app_database.dart';

const _uuid = Uuid();

class NoteModel {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String preview;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? folderId;
  final bool pinned;
  final List<String> tags;
  final bool pendingDelete;

  const NoteModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.preview,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.folderId,
    this.pinned = false,
    this.tags = const [],
    this.pendingDelete = false,
  });

  factory NoteModel.createNew(
    String userId, {
    String title = '',
    String body = '',
    String preview = '',
    String? folderId,
    bool pinned = false,
    List<String> tags = const [],
  }) {
    final now = DateTime.now();
    return NoteModel(
      id: _uuid.v4(),
      userId: userId,
      title: title,
      body: body,
      preview: preview,
      createdAt: now,
      updatedAt: now,
      folderId: folderId,
      pinned: pinned,
      tags: tags,
    );
  }

  NoteModel copyWith({
    String? title,
    String? body,
    String? preview,
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? folderId,
    bool? pinned,
    List<String>? tags,
    bool? pendingDelete,
    bool clearDeletedAt = false,
    bool clearFolderId = false,
  }) {
    return NoteModel(
      id: id,
      userId: userId,
      title: title ?? this.title,
      body: body ?? this.body,
      preview: preview ?? this.preview,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      folderId: clearFolderId ? null : (folderId ?? this.folderId),
      pinned: pinned ?? this.pinned,
      tags: tags ?? this.tags,
      pendingDelete: pendingDelete ?? this.pendingDelete,
    );
  }

  NoteModel asDeleted() => copyWith(deletedAt: DateTime.now());

  NotesCompanion toCompanion() => NotesCompanion(
    id: Value(id),
    userId: Value(userId),
    title: Value(title),
    body: Value(body),
    preview: Value(preview),
    createdAt: Value(createdAt),
    updatedAt: Value(updatedAt),
    deletedAt: Value(deletedAt),
    folderId: Value(folderId),
    pinned: Value(pinned),
    tags: Value(jsonEncode(tags)),
    needsSync: const Value(false),
    pendingDelete: Value(pendingDelete),
  );

  factory NoteModel.fromRow(Note row) => NoteModel(
    id: row.id,
    userId: row.userId,
    title: row.title,
    body: row.body,
    preview: row.preview,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
    folderId: row.folderId,
    pinned: row.pinned,
    tags: _decodeTags(row.tags),
    pendingDelete: row.pendingDelete,
  );

  Map<String, dynamic> toSupabase() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'body': body,
    'preview': preview,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'folder_id': folderId,
    'pinned': pinned,
    'tags': tags,
  };

  factory NoteModel.fromSupabase(Map<String, dynamic> map) => NoteModel(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    title: map['title'] as String? ?? '',
    body: map['body'] as String? ?? '',
    preview: map['preview'] as String? ?? '',
    createdAt: DateTime.parse(map['created_at'] as String),
    updatedAt: DateTime.parse(map['updated_at'] as String),
    deletedAt: map['deleted_at'] == null
        ? null
        : DateTime.parse(map['deleted_at'] as String),
    folderId: map['folder_id'] as String?,
    pinned: map['pinned'] as bool? ?? false,
    tags: (map['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
  );

  static List<String> _decodeTags(String raw) {
    try {
      return (jsonDecode(raw) as List).map((e) => e.toString()).toList();
    } catch (_) {
      return const [];
    }
  }
}
