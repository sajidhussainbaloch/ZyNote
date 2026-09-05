import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:zynote/auth/auth_service.dart';
import 'package:zynote/core/theme.dart';
import 'package:zynote/data/local/app_database.dart';
import 'package:zynote/data/providers.dart';
import 'package:zynote/data/sync_service.dart';
import 'package:zynote/features/editor_page.dart';

SupabaseClient _client() => SupabaseClient(
  'https://mehmmdombvkzaqnjbryr.supabase.co',
  'test-anon-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(_client());

  @override
  User? get currentUser => null;
}

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      authServiceProvider.overrideWithValue(_FakeAuthService()),
      syncServiceProvider.overrideWithValue(SyncService(db, _client())),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: FlutterQuillLocalizations.localizationsDelegates,
      supportedLocales: FlutterQuillLocalizations.supportedLocales,
      home: const EditorPage(),
    ),
  );
}

void main() {
  testWidgets('EditorPage renders toolbar, title and editor', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Untitled'), findsOneWidget);
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.byTooltip('More'), findsOneWidget);
  });

  testWidgets('EditorPage "More" popover exposes pin and move-to-folder', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pump();

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();

    expect(find.text('Pin note'), findsOneWidget);
    expect(find.text('Move to folder'), findsOneWidget);
  });
}
