import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/growth_entry.dart';
import 'package:selah/data/memory_progress.dart';
import 'package:selah/data/user_backup.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/data/weekly_review.dart';
import 'package:selah/features/growth/weekly_review_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bible bible;
  setUpAll(() async => bible = await Bible.load());

  GrowthEntry weekly(ReviewWeek week) => GrowthEntry(
      id: week.entryId,
      kind: 'weekly',
      title: 'Walk with God',
      translation: 'cebocb',
      cardId: week.cardId,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc());

  test('Weeks run Monday through Sunday using local calendar boundaries', () {
    final week = ReviewWeek(DateTime(2026, 12, 2, 12));
    expect(week.start, DateTime(2026, 11, 30));
    expect(week.contains(DateTime(2026, 11, 29, 23, 59).toUtc()), isFalse);
    expect(week.contains(DateTime(2026, 12, 6, 23, 59).toUtc()), isTrue);
    expect(week.contains(DateTime(2026, 12, 7).toUtc()), isFalse);
    expect(ReviewWeek(DateTime(2027, 1, 1)).dateKey, '2026-12-28');
    expect(week.shift(-1).dateKey, '2026-11-23');
  });

  test(
      'Weekly snapshots include activity and carry-over without future entries',
      () {
    final week = ReviewWeek(DateTime(2026, 12, 2));
    final old = DateTime(2026, 11, 20).toUtc(),
        inside = DateTime(2026, 12, 1).toUtc();
    GrowthEntry entry(
            String id, String kind, DateTime created, DateTime updated) =>
        GrowthEntry(
            id: id,
            kind: kind,
            title: id,
            translation: 'cebocb',
            reference: kind == 'session' ? 'GEN.1.1' : null,
            createdAt: created,
            updatedAt: updated);
    final reflection = entry('reflection', 'session', old, inside)
      ..reflection = 'Learning to listen';
    final action = entry('action', 'session', old, old)
      ..action = 'Encourage my brother';
    final future =
        entry('future', 'session', week.end.toUtc(), week.end.toUtc())
          ..action = 'Future action';
    final prayer = entry('prayer', 'prayer', old, old)
      ..prayer = 'For my family';
    final futurePrayer =
        entry('futurePrayer', 'prayer', week.end.toUtc(), week.end.toUtc());
    final memory =
        MemoryProgress('cebocb', 'JHN.3.16', 1, week.end.toUtc(), inside);
    final previous = weekly(week.shift(-1))..action = 'Listen patiently';
    final snapshot = WeeklySnapshot(
        UserData(growth: [
          reflection,
          action,
          future,
          prayer,
          futurePrayer,
          previous
        ], history: [
          ReadingEntry('GEN.1', inside, false),
          ReadingEntry('GEN.2', week.end.toUtc(), true)
        ], preferences: {
          memory.key: memory.encode()
        }),
        week);
    expect(snapshot.passages.single.reference, 'GEN.1');
    expect(snapshot.practiced.single.translation, 'cebocb');
    expect(snapshot.reflections.single.id, 'reflection');
    expect(snapshot.actions.single.id, 'action');
    expect(snapshot.prayers.single.id, 'prayer');
    expect(snapshot.previous!.action, 'Listen patiently');
  });

  test(
      'Weekly reflections persist through backup and reject malformed week identifiers',
      () async {
    final db = UserDatabase(NativeDatabase.memory());
    try {
      final entry = weekly(ReviewWeek(DateTime(2026, 12, 2)))
        ..reflection = 'God helped me notice my neighbour.'
        ..prayer = 'Help me listen.'
        ..action = 'Encourage my brother'
        ..completed = true;
      await db.saveGrowth(entry);
      await db.setNote('GEN.1.1', 'Keep this note');
      final backup = UserBackup.decode(
          UserBackup.create(await db.load(), bible).encode(), bible);
      await db.deleteGrowth(entry.id);
      await BackupService(db, bible).restore(backup, RestoreMode.replace);
      final restored = (await db.growthEntries()).single;
      expect(restored.kind, 'weekly');
      expect(ReviewWeek.fromEntry(restored).dateKey, '2026-11-30');
      expect(restored.action, 'Encourage my brother');
      expect((await db.load()).notes['GEN.1.1'], 'Keep this note');
      final invalid = entry.toJson()..['cardId'] = 'weekly:2026-12-01';
      expect(() => GrowthEntry.fromJson(invalid), throwsFormatException);
    } finally {
      await db.close();
    }
  });

  testWidgets(
      'Weekly passage navigation saves the review without creating a guided-session draft',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    await db.visit('GEN.1');
    GrowthEntry? opened;
    await tester.pumpWidget(MaterialApp(
        home: WeeklyReviewPage(
            database: db, bible: bible, onRead: (entry) => opened = entry)));
    await tester.runAsync(() async {
      await db.load();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Open in OCCB'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open in OCCB'));
    await tester.runAsync(() async {
      await db.load();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(opened!.kind, 'weekly');
    expect(opened!.reference, 'GEN.1.1');
    expect((await tester.runAsync(db.growthEntries))!.single.kind, 'weekly');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('Weekly drafts autosave, reopen and keep separate weeks',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    final week = ReviewWeek(DateTime.now());
    Future<void> settleWrites() async {
      await tester.runAsync(() async {
        await db.load();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    Future<void> show() async {
      await tester.pumpWidget(MaterialApp(
          home: WeeklyReviewPage(database: db, bible: bible, onRead: (_) {})));
      await settleWrites();
    }

    await show();
    expect(
        tester
            .widget<IconButton>(find.byWidgetPredicate((widget) =>
                widget is IconButton && widget.tooltip == 'Next week'))
            .onPressed,
        isNull);
    final field = find.widgetWithText(TextField, 'My weekly reflection');
    await tester.scrollUntilVisible(field, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'I want to listen before responding.');
    await settleWrites();
    expect((await tester.runAsync(db.growthEntries))!.single.reflection,
        'I want to listen before responding.');
    await tester.scrollUntilVisible(find.byTooltip('Previous week'), -300,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous week'));
    await settleWrites();
    await tester.scrollUntilVisible(field, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    await tester.enterText(field, 'A separate reflection from last week.');
    await settleWrites();
    expect((await tester.runAsync(db.growthEntries))!.length, 2);
    await tester.pumpWidget(const SizedBox());
    await show();
    await tester.scrollUntilVisible(field, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text,
        'I want to listen before responding.');
    expect(
        (await tester.runAsync(db.growthEntries))!
            .any((entry) => entry.id == week.entryId),
        isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
