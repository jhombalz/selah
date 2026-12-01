import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/memory_progress.dart';
import 'package:selah/data/user_backup.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/features/memory/memory_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bible bible;
  setUpAll(() async => bible = await Bible.load());

  test(
      'Progressive hiding preserves punctuation, spacing, and the original text',
      () {
    const text = 'Ang Dios,  mao ang gugma!';
    expect(memoryPracticeText(text, 0), text);
    final some = memoryPracticeText(text, 1),
        more = memoryPracticeText(text, 2);
    final recall = memoryPracticeText(text, 3);
    expect(some, isNot(text));
    expect(some.contains('Dios,'), isTrue);
    expect(more.contains('Dios'), isFalse);
    expect(recall, '••• ••••,  ••• ••• •••••!');
    expect(memoryPracticeText(text, 0), text);
  });

  test('Review schedule uses local calendar days and counts only once a day',
      () {
    final now = DateTime(2026, 12, 1, 18);
    var progress = MemoryProgress('cebocb', 'JHN.3.16', 0, now.toUtc());
    progress = progress.review(now, remembered: true);
    expect(progress.reviews, 1);
    expect(progress.due.toLocal(), DateTime(2026, 12, 2));
    expect(progress.review(DateTime(2026, 12, 1, 23), remembered: true),
        same(progress));
    progress = progress.review(DateTime(2026, 12, 2, 9), remembered: true);
    expect(progress.due.toLocal(), DateTime(2026, 12, 5));
    progress = progress.review(DateTime(2026, 12, 5), remembered: false);
    expect(progress.reviews, 0);
    expect(progress.due.toLocal(), DateTime(2026, 12, 6));
  });

  test('Practice progress round trips through backups and preserves bookmarks',
      () async {
    final db = UserDatabase(NativeDatabase.memory());
    try {
      final progress =
          MemoryProgress('cebocb', 'JHN.3.16', 0, DateTime.now().toUtc())
              .review(DateTime.now(), remembered: true);
      await db.setBookmark('JHN.3.16', true);
      await db.setPreferences({progress.key: progress.encode()});
      final backup = UserBackup.decode(
          UserBackup.create(await db.load(), bible).encode(), bible);
      final restored = MemoryProgress.decode(
          progress.key, backup.data.preferences[progress.key]!);
      expect(restored.reviews, 1);
      expect(restored.due, progress.due);
      await db.removePreference(progress.key);
      expect((await db.load()).bookmarks, contains('JHN.3.16'));
      await BackupService(db, bible).restore(backup, RestoreMode.replace);
      expect((await db.load()).preferences[progress.key], progress.encode());
      expect(
          () => UserBackup.create(
              UserData(
                  preferences: {'memory:cebocb:GEN.99.1': progress.encode()}),
              bible),
          throwsFormatException);
      expect(() => MemoryProgress.decode(progress.key, '{"count":-1,"due":0}'),
          throwsFormatException);
    } finally {
      await db.close();
    }
  });

  testWidgets(
      'Practice hides and reveals words and saves a review without resetting it',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    await tester.pumpWidget(MaterialApp(
        home: MemoryPage(
            database: db, bible: bible, initialReference: 'GEN.1.1')));
    await tester.runAsync(() async {
      await db.load();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    final text = find.byKey(const ValueKey('memory-practice-text'));
    expect(tester.widget<Text>(text).data, bible.verse('GEN.1.1').text);
    await tester.ensureVisible(find.text('Hide more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide more'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(text).data, contains('•'));
    await tester.ensureVisible(find.text('Reveal passage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reveal passage'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(text).data, bible.verse('GEN.1.1').text);
    await tester.ensureVisible(find.text('I remembered it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I remembered it'));
    await tester.runAsync(() async {
      await db.load();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    final data = (await tester.runAsync(db.load))!;
    final key = 'memory:${bible.id}:GEN.1.1';
    expect(MemoryProgress.decode(key, data.preferences[key]!).reviews, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
        home: MemoryPage(
            database: db, bible: bible, initialReference: 'GEN.1.1')));
    await tester.runAsync(() async {
      await db.load();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(
        MemoryProgress.decode(
                key, (await tester.runAsync(db.load))!.preferences[key]!)
            .reviews,
        1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
