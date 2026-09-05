import 'package:drift/drift.dart';

import '../local/app_database.dart';

class UserSettingsModel {
  final String userId;
  final String theme; // 'system' | 'light' | 'dark'
  final DateTime updatedAt;

  const UserSettingsModel({
    required this.userId,
    required this.theme,
    required this.updatedAt,
  });

  factory UserSettingsModel.createDefault(
    String userId, {
    String theme = 'system',
  }) {
    return UserSettingsModel(
      userId: userId,
      theme: theme,
      updatedAt: DateTime.now(),
    );
  }

  UserSettingsModel copyWith({String? theme, DateTime? updatedAt}) {
    return UserSettingsModel(
      userId: userId,
      theme: theme ?? this.theme,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  UserSettingsCompanion toCompanion() => UserSettingsCompanion(
    userId: Value(userId),
    theme: Value(theme),
    updatedAt: Value(updatedAt),
    needsSync: const Value(false),
  );

  factory UserSettingsModel.fromRow(UserSetting row) => UserSettingsModel(
    userId: row.userId,
    theme: row.theme,
    updatedAt: row.updatedAt,
  );

  Map<String, dynamic> toSupabase() => {
    'user_id': userId,
    'theme': theme,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  factory UserSettingsModel.fromSupabase(Map<String, dynamic> map) =>
      UserSettingsModel(
        userId: map['user_id'] as String,
        theme: map['theme'] as String? ?? 'system',
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
