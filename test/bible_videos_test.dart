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
      expect(video.coverage, isNotEmpty);
      for (final range in video.coverage) {
        final coveredBook =
            bible.books.firstWhere((book) => book.id == range.book);
        expect(range.firstChapter,
            inInclusiveRange(1, coveredBook.chapters.length));
        expect(range.lastChapter,
            inInclusiveRange(range.firstChapter, coveredBook.chapters.length));
      }
    }
  });

  test(
      'Chapter boundaries prioritize the right overview without exact-verse claims',
      () {
    final english = bibleVideos.where((video) => video.language == 'English');
    expect(rankBibleVideos(english, 'GEN.11.1').first.id, 'GQI72THyO5I');
    expect(rankBibleVideos(english, 'GEN.12.1-3').first.id, 'F4isSyennFo');
    expect(rankBibleVideos(english, 'GEN.12').first.id, 'F4isSyennFo');
    expect(rankBibleVideos(english, 'GEN.12.1').first.match('GEN.12.1'),
        VideoMatch.chapter);
    expect(rankBibleVideos(english, 'ACT.13.1').first.id, 'Z-17KxpjL0Q');
    final tagalog = bibleVideos.where((video) => video.language == 'Tagalog');
    expect(rankBibleVideos(tagalog, 'LUK.2.11').first.id, 'YU5vPxcWhhw');
    expect(rankBibleVideos(tagalog, 'LUK.24.1-3').first.id, 'uWIb6-_mec0');
    expect(rankBibleVideos(tagalog, 'NEH.3').first.id, 'M8nLHKhl0h0');
    expect(rankBibleVideos(tagalog, '2KI.5').first.id, '7RNlfaRVrbI');
    expect(rankBibleVideos(english, 'GEN').first.match('GEN'), VideoMatch.book);
    expect(rankBibleVideos(english, 'ZEC.1.1'), orderedEquals(english));
    expect(rankBibleVideos(english, 'GEN.0.1'), orderedEquals(english));
  });

  test(
      'Explicit passage metadata ranks ahead of chapter coverage and requires containment',
      () {
    const passage = BibleVideo('testpassage', 'A passage', 'English', 'LUK.2',
        coverageRanges: [
          VideoCoverage('LUK', 2, 2, firstVerse: 8, lastVerse: 20)
        ]);
    final chapter =
        bibleVideos.firstWhere((video) => video.id == 'YU5vPxcWhhw');
    expect(rankBibleVideos([chapter, passage], 'LUK.2.11-14').first, passage);
    expect(passage.match('LUK.2.7-14'), VideoMatch.book);
    expect(passage.match('LUK.2.21'), VideoMatch.book);
    expect(passage.match('LUK.2.14-11'), VideoMatch.general);
    expect(chapter.referenceFor('LUK.2.11'), 'LUK.2.11');
    expect(chapter.referenceFor('LUK.2'), 'LUK.2');
    expect(chapter.referenceFor('JHN.1.1'), 'LUK.1');
  });

  testWidgets(
      'Selected verse opens related chapter coverage with a full-collection option',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(MaterialApp(
        home: BibleVideosPage(
            database: db,
            reference: 'LUK.2.11',
            referenceLabel: 'Luke 2:11',
            initialLanguage: 'Tagalog',
            onRead: (_) {},
            onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    expect(find.text('For Luke 2:11'), findsOneWidget);
    expect(find.text('1 / 5'), findsOneWidget);
    expect(find.text('Covers your selected chapter'), findsWidgets);
    expect(find.text('Covers your selected passage'), findsNothing);
    expect(
        find.text(
            bibleVideos.firstWhere((video) => video.id == 'YU5vPxcWhhw').title),
        findsOneWidget);
    await tester.tap(find.text('Browse all videos'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 10'), findsOneWidget);
    await tester.tap(find.text('Show related videos'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Missing passage coverage clearly identifies the general collection',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(MaterialApp(
        home: BibleVideosPage(
            database: db,
            reference: 'ZEC.1.1',
            referenceLabel: 'Zechariah 1:1',
            onRead: (_) {},
            onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    expect(find.textContaining('No matching video in this language yet.'),
        findsOneWidget);
    expect(find.text('General collection · not matched to this selection'),
        findsWidgets);
    expect(find.text('Browse all videos'), findsNothing);
    expect(tester.takeException(), isNull);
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
