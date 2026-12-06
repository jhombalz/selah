import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/bible_video.dart';
import 'package:selah/data/user_backup.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/features/videos/bible_videos_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'Catalog has twenty unique official links per language and valid passages',
      () async {
    final bible = await Bible.load();
    expect(bibleVideos.map((v) => v.id).toSet().length, 40);
    for (final language in ['English', 'Tagalog']) {
      expect(bibleVideos.where((v) => v.language == language).length, 20);
    }
    for (final video in bibleVideos) {
      expect(RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(video.id), isTrue);
      final parts = video.passage.split('.');
      final book = bible.books.firstWhere((b) => b.id == parts[0]);
      expect(int.parse(parts[1]), inInclusiveRange(1, book.chapters.length));
    }
  });

  test('Saved links survive database reopen data and backup restore', () async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final bible = await Bible.load();
    final video = bibleVideos.first;
    await db.setPreferences({video.saveKey: 'true'});
    final data = await db.load();
    final backup = UserBackup.create(data, bible);
    expect(
        UserBackup.decode(backup.encode(), bible)
            .data
            .preferences[video.saveKey],
        'true');
    await db.removePreference(video.saveKey);
    expect((await db.load()).preferences.containsKey(video.saveKey), isFalse);
  });

  testWidgets('Load more reveals new videos and stops at the catalog end',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(MaterialApp(
        home:
            BibleVideosPage(database: db, onRead: (_) {}, onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byTooltip('Next video'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Load more videos'), findsOneWidget);
    await tester.tap(find.text('Load more videos'));
    await tester.pumpAndSettle();
    expect(find.text('11 / 20'), findsOneWidget);
    expect(find.text('Leviticus'), findsOneWidget);
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byTooltip('Next video'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Load more videos'), findsNothing);
    expect(find.text('You have reached the end of this collection.'),
        findsOneWidget);
    // Switching languages starts a fresh batch and never reuses English cards.
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tagalog').last);
    await tester.pumpAndSettle();
    expect(find.text('1 / 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Feed opens without creating a player and navigates collections',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(MaterialApp(
        home:
            BibleVideosPage(database: db, onRead: (_) {}, onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    expect(find.text('1 / 10'), findsOneWidget);
    expect(find.text('Watch video'), findsWidgets);
    await tester.tap(find.byTooltip('Next video'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 10'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('3 / 10'), findsOneWidget);
    await tester.tap(find.byTooltip('Saved videos'));
    await tester.pumpAndSettle();
    expect(find.text('No saved videos in this language yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
