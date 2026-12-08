import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/data/user_backup.dart';
import 'package:selah/features/plans/reading_plan.dart';
import 'package:selah/features/plans/plan_progress.dart';
import 'package:selah/features/plans/reading_plans_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bible bible;
  setUpAll(() async => bible = await Bible.load());
  test('15 plans have valid unique references and the promised durations', () {
    expect(readingPlans.length, 15);
    expect(readingPlans.map((p) => p.id).toSet().length, 15);
    expect(readingPlans.map((p) => p.days.length).toList(),
        [7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 14, 14, 16, 30]);
    for (final p in readingPlans) {
      expect(p.days.map((d) => d.reference).toSet().length, p.days.length);
      for (final d in p.days) {
        final parts = d.reference.split('.');
        final book = bible.books.firstWhere((b) => b.id == parts[0]);
        final verses = book.chapters[int.parse(parts[1]) - 1];
        final end = int.parse(parts[2].split('-').last);
        expect(end,
            lessThanOrEqualTo(int.parse(verses.last.number.split('-').last)),
            reason: d.reference);
        expect(bible.verse(d.reference).text, isNotEmpty);
      }
    }
  });
  test('Progress survives database and backup roundtrip, rejects invalid masks',
      () async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final progress = PlanProgress('follow-jesus', 0, DateTime.utc(2026, 12, 8))
        .toggle(0)
        .toggle(29);
    await db.setPreferences({progress.key: progress.encode()});
    final data = await db.load();
    final backup =
        UserBackup.decode(UserBackup.create(data, bible).encode(), bible);
    final restored = PlanProgress.decode(
        progress.key, backup.data.preferences[progress.key]!);
    expect(restored.count, 2);
    expect(restored.next(30), 1);
    expect(restored.done(29), true);
    expect(restored.toggle(29).done(29), false);
    expect(() => PlanProgress.decode('plan:unknown', '0,2026-12-08'),
        throwsFormatException);
    expect(() => PlanProgress.decode('plan:know-jesus', '128,2026-12-08'),
        throwsFormatException);
  });
  testWidgets('Preview, start, complete and resume a plan offline',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    String? read;
    Future<void> mount(PlanProgress? initial) async {
      await tester.pumpWidget(MaterialApp(
          home: ReadingPlanPage(
              key: UniqueKey(),
              plan: readingPlans.first,
              bible: bible,
              database: db,
              initial: initial,
              onRead: (ref) => read = ref)));
      await tester.pumpAndSettle();
    }

    Future<void> press(String text) async {
      final button = find.text(text);
      await tester.scrollUntilVisible(button, 400,
          scrollable: find.byType(Scrollable).first);
      await tester.runAsync(() async {
        await tester.tap(button);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
    }

    await mount(null);
    await press('Start this plan');
    await press('Mark day complete');
    late UserData data;
    await tester.runAsync(() async {
      data = await db.load();
    });
    final progress = PlanProgress.decode(
        'plan:know-jesus', data.preferences['plan:know-jesus']!);
    expect(progress.done(0), true);
    await mount(progress);
    expect(find.text('DAY 2 OF 7'), findsOneWidget);
    final passage =
        find.text(bible.reference(readingPlans.first.days[1].reference));
    await tester.scrollUntilVisible(passage, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(passage);
    expect(read, readingPlans.first.days[1].reference);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
