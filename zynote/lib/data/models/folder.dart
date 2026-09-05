import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../local/app_database.dart';

const _uuid = Uuid();

class FolderModel {
  final String id;
  final String userId;
  final String name;
  final String color;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool pendingDelete;

  const FolderModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.color,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.pendingDelete = false,
  });

  factory FolderModel.createNew(
    String userId, {
    required String name,
    String color = '#4F8A82',
    int sortOrder = 0,
  }) {
    final now = DateTime.now();
    return FolderModel(
      id: _uuid.v4(),
      userId: userId,
      name: name,
      color: color,
      sortOrder: sortOrder,
      createdAt: now,
      updatedAt: now,
    );
  }

  FolderModel copyWith({
    String? name,
    String? color,
    int? sortOrder,
    DateTime? updatedAt,
    bool? pendingDelete,
  }) {
    return FolderModel(
      id: id,
      userId: userId,
      name: name ?? this.name,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      pendingDelete: pendingDelete ?? this.pendingDelete,
    );
  }

  FoldersCompanion toCompanion() => FoldersCompanion(
    id: Value(id),
    userId: Value(userId),
    name: Value(name),
    color: Value(color),
    sortOrder: Value(sortOrder),
    createdAt: Value(createdAt),
    updatedAt: Value(updatedAt),
    needsSync: const Value(false),
    pendingDelete: Value(pendingDelete),
  );

  factory FolderModel.fromRow(Folder row) => FolderModel(
    id: row.id,
    userId: row.userId,
    name: row.name,
    color: row.color,
    sortOrder: row.sortOrder,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    pendingDelete: row.pendingDelete,
  );

  Map<String, dynamic> toSupabase() => {
    'id': id,
    'user_id': userId,
    'name': name,
    'color': color,
    'sort_order': sortOrder,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  factory FolderModel.fromSupabase(Map<String, dynamic> map) => FolderModel(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    name: map['name'] as String? ?? 'Untitled',
    color: map['color'] as String? ?? '#4F8A82',
    sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    createdAt: DateTime.parse(map['created_at'] as String),
    updatedAt: DateTime.parse(map['updated_at'] as String),
  );
}
