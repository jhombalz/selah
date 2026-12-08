import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:selah/main.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/features/web/web_app_controller.dart';

class BrowserFake extends WebAppController {
  bool active = false;
  @override
  bool get fullscreen => active;
  @override
  Future<void> toggleFullscreen() async {
    active = !active;
    notifyListeners();
  }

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
    final browser = BrowserFake();
    await tester.pumpWidget(SelahApp(
        initialBible: bible,
        database: db,
        initialData: const UserData(),
        webController: browser));
    await tester.tap(find.text('Bible'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fullscreen reading'), findsOneWidget);
    expect(find.text('Get the app'), findsOneWidget);
    expect(find.byTooltip('Reading layout'), findsNothing);
    expect(find.byTooltip('Text and reading preferences'), findsOneWidget);
    final dock =
        tester.getRect(find.byKey(const ValueKey('web-reading-controls')));
    expect(dock.width, lessThan(260));
    expect(tester.getCenter(find.byTooltip('Previous chapter')).dx,
        greaterThan(dock.left));
    expect(tester.getCenter(find.byTooltip('Next chapter')).dx,
        lessThan(dock.right));
    await tester.tap(find.byTooltip('Fullscreen reading'));
    await tester.pumpAndSettle();
    expect(browser.fullscreen, true);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    await tester.tap(find.byTooltip('Exit fullscreen reading'));
    await tester.pumpAndSettle();
    expect(browser.fullscreen, false);
    expect(find.byType(AppBar), findsOneWidget);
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
    tester.view.physicalSize = const Size(320, 740);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fullscreen reading'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
