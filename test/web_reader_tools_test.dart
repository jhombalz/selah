import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:selah/main.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/features/web/web_app_controller.dart';

class BrowserFake extends WebAppController {
  @override
  bool get isWeb => true;
  @override
  bool get supportsFullscreen => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bible bible;
  setUpAll(() async {
    bible = await Bible.load();
  });
  testWidgets('Website reader offers notes and responsive tools',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = UserDatabase(NativeDatabase.memory());
    await tester.pumpWidget(SelahApp(
        initialBible: bible,
        database: db,
        initialData: const UserData(),
        webController: BrowserFake()));
    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fullscreen'), findsOneWidget);
    expect(find.text('Get the app'), findsOneWidget);
    await tester.tap(find.byTooltip('Note · all my notes'));
    await tester.pumpAndSettle();
    expect(find.text('All notes (0)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Close notes'));
    await tester.pumpAndSettle();
    expect(find.text('All notes (0)'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
