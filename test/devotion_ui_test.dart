import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/growth_entry.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/features/growth/growth_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bible bible;
  setUpAll(() async => bible = await Bible.load());

  testWidgets('Devotion guidance fits a small phone with larger text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!),
        home: GrowthPage(
            database: db,
            bible: bible,
            currentReference: 'GEN.1.1-5',
            onRead: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('How to use'), 150);
    await tester.pumpAndSettle();
    await tester.tap(find.text('How to use'));
    await tester.pumpAndSettle();
    expect(find.text('How to use Devotion'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Act'), findsOneWidget);
    expect(find.textContaining('Continue reflection'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('How to use Devotion'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Journal filters separate devotions from prayers without deleting entries',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.saveGrowth(GrowthEntry.create(
        kind: 'session', title: 'My saved devotion', reference: 'GEN.1.1')
      ..completed = true);
    await db.saveGrowth(
        GrowthEntry.create(kind: 'prayer', title: 'My saved prayer'));
    await tester.pumpWidget(MaterialApp(
        home: GrowthPage(
            database: db,
            bible: bible,
            currentReference: 'GEN.1.1',
            onRead: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Prayers'), 250);
    await tester.tap(find.text('Prayers'));
    await tester.pumpAndSettle();
    expect(find.text('My saved devotion'), findsNothing);
    await tester.scrollUntilVisible(find.text('My saved prayer'), 120);
    expect(find.text('My saved prayer'), findsOneWidget);
    expect((await tester.runAsync(db.growthEntries))!.length, 2);
    expect(tester.takeException(), isNull);
  });
}
