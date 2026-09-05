import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zynote/core/theme.dart';
import 'package:zynote/data/models/note.dart';

void main() {
  test('NoteModel toSupabase round-trips through fromSupabase', () {
    final note = NoteModel.createNew(
      'user-123',
      title: 'Hello',
      body: '[{"insert":"World\\n"}]',
      preview: 'World',
      folderId: 'folder-1',
      pinned: true,
      tags: ['work', 'ideas'],
    );
    final map = note.toSupabase();
    final parsed = NoteModel.fromSupabase(map);
    expect(parsed.id, note.id);
    expect(parsed.userId, note.userId);
    expect(parsed.title, 'Hello');
    expect(parsed.body, note.body);
    expect(parsed.preview, 'World');
    expect(parsed.folderId, 'folder-1');
    expect(parsed.pinned, isTrue);
    expect(parsed.tags, ['work', 'ideas']);
  });

  test('AppTheme light theme builds', () {
    expect(AppTheme.light, isNotNull);
  });

  test('AppTheme dark theme builds with distinct tokens', () {
    final dark = AppTheme.dark;
    expect(dark, isNotNull);
    expect(dark.brightness, Brightness.dark);
    final lightC = FieldnotesColors.light;
    final darkC = FieldnotesColors.dark;
    expect(lightC.background, isNot(darkC.background));
    expect(lightC.accent, const Color(0xFFE8734A));
    expect(darkC.accent, const Color(0xFFFF8A5C));
  });

  test('FieldnotesColors.lerp is identity at t=0', () {
    final c = FieldnotesColors.light.lerp(FieldnotesColors.dark, 0);
    expect(c.accent, const Color(0xFFE8734A));
  });
}
