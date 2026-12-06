import 'dart:async';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:selah/data/user_database.dart';
import 'package:selah/data/video_search.dart';
import 'package:selah/data/bible_video.dart';
import 'package:selah/features/videos/online_bible_videos_page.dart';
import 'package:selah/features/videos/bible_videos_page.dart';

Map<String, dynamic> result(String id, String title,
        {String language = 'English', String? reference = 'JHN.3.16'}) =>
    {
      'id': id,
      'title': title,
      'channelId': 'UCnrFlpro0xfYjz6s5Xa8WWw',
      'channelTitle': 'Desiring God',
      'language': language,
      'reference': reference,
      'matchType': 'verse',
    };
http.Response page(List<Map<String, dynamic>> items, {String? next}) =>
    http.Response(
        jsonEncode({
          'items': items,
          'nextCursor': next,
          'matchType': 'verse',
        }),
        200,
        headers: {'content-type': 'application/json'});

void main() {
  testWidgets(
      'Saved online links reopen without inventing a Scripture reference',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.setPreferences({'savedVideo:abcdefghijk': 'true'});
    await tester.pumpWidget(MaterialApp(
        home:
            BibleVideosPage(database: db, onRead: (_) {}, onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Saved videos'));
    await tester.pumpAndSettle();
    expect(find.text('Saved YouTube video'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Read passage'))
            .onPressed,
        isNull);
    expect(tester.takeException(), isNull);
  });
  test(
      'Search sends a canonical reference to our backend without a YouTube key',
      () async {
    final repository =
        VideoSearchRepository(client: MockClient((request) async {
      expect(request.url.host, 'api.iconcept-faas.lguapp.com');
      expect(request.url.scheme, 'https');
      expect(request.url.path, '/api/selah/videos');
      expect(request.url.queryParameters,
          {'reference': 'JHN.3.16', 'language': 'English'});
      expect(
          request.headers.keys
              .any((key) => key.toLowerCase().contains('api-key')),
          isFalse);
      return page([result('abcdefghijk', 'John 3:16 explained')]);
    }));
    final response =
        await repository.search(reference: 'JHN.3.16', language: 'English');
    expect(response.videos.single.sourceName, 'Desiring God');
    expect(response.videos.single.referenceFor('JHN.3.16'), 'JHN.3.16');
  });
  test('Rejects unsafe IDs, wrong search responses, and oversized pages',
      () async {
    expect(() => BibleVideo.fromSearchJson(result('javascript:', 'Bad')),
        throwsFormatException);
    for (final invalid in [
      page([result('abcdefghijk', 'Wrong', reference: 'MAT.1.1')]),
      page(List.generate(11, (i) => result('abcdefghijk', 'Too many')))
    ]) {
      final repository =
          VideoSearchRepository(client: MockClient((_) async => invalid));
      await expectLater(
          repository.search(reference: 'JHN.3.16', language: 'English'),
          throwsA(isA<VideoSearchException>()));
    }
  });
  testWidgets(
      'Online pagination deduplicates results and retains source credit',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = VideoSearchRepository(
        client: MockClient((request) async =>
            request.url.queryParameters.containsKey('cursor')
                ? page([
                    result('abcdefghijk', 'John 3:16 explained'),
                    result('lmnopqrstuv', 'Another John 3:16 study')
                  ])
                : page([result('abcdefghijk', 'John 3:16 explained')],
                    next: 'signed-page')));
    await tester.pumpWidget(MaterialApp(
        home: OnlineBibleVideosPage(
            database: db,
            repository: repository,
            reference: 'JHN.3.16',
            referenceLabel: 'John 3:16',
            onRead: (_) {},
            onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    expect(find.text('John 3:16 explained'), findsOneWidget);
    expect(find.textContaining('Source: Desiring God.'), findsOneWidget);
    expect(find.text('Covers your selected passage'), findsNothing);
    await tester.tap(find.byTooltip('Next video'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more videos'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Another John 3:16 study'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Late searches cannot replace the curated fallback',
      (tester) async {
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pending = Completer<http.Response>();
    final repository =
        VideoSearchRepository(client: MockClient((_) => pending.future));
    await tester.pumpWidget(MaterialApp(
        home: OnlineBibleVideosPage(
            database: db,
            repository: repository,
            onRead: (_) {},
            onReflect: (_) {})));
    await tester.pump();
    await tester.tap(find.text('BibleProject collection'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
    pending.complete(
        page([result('abcdefghijk', 'Late result', reference: null)]));
    await tester.pumpAndSettle();
    expect(find.text('Late result'), findsNothing);
    expect(find.text('Genesis 1–11'), findsWidgets);
    expect(find.text('1 / 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Provider errors offer a usable curated fallback on a small screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = UserDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = VideoSearchRepository(
        client: MockClient((_) async => http.Response('{}', 503)));
    await tester.pumpWidget(MaterialApp(
        home: OnlineBibleVideosPage(
            database: db,
            repository: repository,
            reference: 'JHN.3.16',
            referenceLabel: 'John 3:16',
            onRead: (_) {},
            onReflect: (_) {})));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('Online search is unavailable.'), findsOneWidget);
    await tester.tap(find.text('BibleProject collection'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('John 1–12'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
