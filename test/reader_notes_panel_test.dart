import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/features/reader/reader_notes_panel.dart';

void main() {
  late Bible bible;
  setUpAll(() async => bible = await Bible.load());
  testWidgets('All notes, chapter filter and search include notes across books',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReaderNotesPanel(
                bible: bible,
                notes: const {
                  'GEN.1.1': 'Creation note',
                  'JHN.3.16': 'Love note'
                },
                noteTranslations: const {},
                currentChapter: 'GEN.1',
                initialReference: null,
                onSave: (ref, text, source) async => true,
                onClose: () {}))));
    expect(find.text('Creation note'), findsOneWidget);
    expect(find.text('Love note'), findsOneWidget);
    await tester.tap(find.text('This chapter'));
    await tester.pump();
    expect(find.text('Love note'), findsNothing);
    await tester.tap(find.text('All notes (2)'));
    await tester.enterText(find.byType(TextField), 'Love');
    await tester.pump();
    expect(find.text('Creation note'), findsNothing);
    expect(find.text('Love note'), findsOneWidget);
  });
  testWidgets(
      'Failed save keeps draft; successful retry preserves original translation',
      (tester) async {
    final key = GlobalKey<ReaderNotesPanelState>();
    bool allow = false;
    String? source, text;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReaderNotesPanel(
                key: key,
                bible: bible,
                notes: const {'GEN.1.1': 'Old'},
                noteTranslations: const {'GEN.1.1': 'original'},
                currentChapter: 'GEN.1',
                initialReference: 'GEN.1.1',
                onSave: (r, t, s) async {
                  text = t;
                  source = s;
                  return allow;
                },
                onClose: () {}))));
    await tester.enterText(find.byType(TextField), 'My new note');
    expect(await key.currentState!.flush(), false);
    await tester.pump();
    expect(find.text('My new note'), findsOneWidget);
    expect(find.textContaining('Could not save'), findsOneWidget);
    allow = true;
    expect(await key.currentState!.flush(), true);
    await tester.pump();
    expect(text, 'My new note');
    expect(source, 'original');
    await tester.tap(find.text('All notes'));
    await tester.pumpAndSettle();
    expect(find.text('All notes (1)'), findsOneWidget);
  });
}
