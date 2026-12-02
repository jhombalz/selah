import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/features/reader/verse_actions_panel.dart';

void main() {
  for (final size in [const Size(320, 640), const Size(1920, 900)]) {
    testWidgets(
        'Verse actions fit $size with readable text and accessible highlights',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Color? selected;
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(size.width < 600 ? 1.5 : 1)),
              child: child!),
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      child: const Text('Open actions'),
                      onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          showDragHandle: true,
                          isScrollControlled: true,
                          useSafeArea: true,
                          constraints: BoxConstraints(
                              maxWidth: 640, maxHeight: size.height * .9),
                          builder: (_) => VerseActionsPanel(
                                  reference: '1 Corinthians 13:3',
                                  translation: 'NLT',
                                  preview:
                                      'But love will last forever. Read slowly and return to the passage.',
                                  highlight: Colors.amber,
                                  onHighlight: (color) async {
                                    selected = color;
                                  },
                                  actions: [
                                    for (final name in [
                                      'Bookmark verse',
                                      'Memorize passage',
                                      'Share passage',
                                      'Study notes',
                                      'Write a reflection'
                                    ])
                                      ListTile(
                                          leading:
                                              const Icon(Icons.book_outlined),
                                          title: Text(name),
                                          onTap: () {})
                                  ])))))));
      await tester.tap(find.text('Open actions'));
      await tester.pumpAndSettle();
      final rect =
          tester.getRect(find.byKey(const ValueKey('verse-actions-panel')));
      expect(rect.width, lessThanOrEqualTo(640));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(size.width));
      expect(find.text('Bookmark verse').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Gold highlight'));
      expect(selected, Colors.amber);
      expect(tester.getRect(find.byTooltip('Remove highlight')).bottom,
          lessThanOrEqualTo(size.height));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close passage actions'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('verse-actions-panel')), findsNothing);
    });
  }
}
