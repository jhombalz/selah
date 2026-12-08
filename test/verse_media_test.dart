import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selah/data/bible.dart';
import 'package:selah/features/share/verse_media.dart';
import 'package:selah/features/share/daily_verse_share.dart';

Uint8List waveFixture() {
  final data = ByteData(48), bytes = data.buffer.asUint8List();
  bytes.setRange(0, 4, ascii.encode('RIFF'));
  data.setUint32(4, 40, Endian.little);
  bytes.setRange(8, 12, ascii.encode('WAVE'));
  bytes.setRange(12, 16, ascii.encode('fmt '));
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 16000, Endian.little);
  data.setUint32(28, 32000, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  bytes.setRange(36, 40, ascii.encode('data'));
  data.setUint32(40, 4, Endian.little);
  bytes.setRange(44, 48, [1, 2, 3, 4]);
  return bytes;
}

class TestVerseAudio extends VerseAudio {
  VerseMediaContent? spoken;
  @override
  bool get supported => true;
  @override
  Future<Uint8List> create(VerseMediaContent content) async {
    spoken = content;
    return waveFixture();
  }

  @override
  Future<void> cancel() async {}
}

class UnavailableVerseAudio extends VerseAudio {
  @override
  bool get supported => false;
}

const content = VerseMediaContent(
    text: 'Peace I leave with you; my peace I give you.',
    reference: 'John 14:27',
    translation: 'TEST',
    credit: 'Selected edition copyright.',
    details:
        'Selected edition copyright.\nTechnical source notes not for the verse image.',
    language: 'English');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Register the export font outside a widget test's fake clock so its cached
  // future cannot outlive the clock that created it.
  setUpAll(() async {
    await renderVerseImage(content);
  });
  testWidgets('Browser audio limitation stays readable on a small screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DailyVerseShareSheet(
                content: content,
                dateLabel: 'Tue, Dec 8',
                audio: UnavailableVerseAudio()))));
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('This browser cannot export device speech'),
        findsOneWidget);
    expect(find.text('Create verse audio'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test(
      'Only the selected passage is exported with concise credit and full details retained',
      () async {
    final canon = await Bible.load();
    final bible = Bible(canon.books, 'Selected edition',
        id: 'test',
        abbreviation: 'TEST',
        language: 'English',
        licenseText:
            'Copyright notice\nTechnical source and missing-entry notes');
    final verse = VerseMediaContent.fromBible(bible, 'JHN.14.27');
    expect(verse.text, bible.verse('JHN.14.27').text);
    expect(verse.credit, 'Copyright notice');
    expect(verse.credit, isNot(contains('Technical')));
    expect(verse.details, contains('Technical'));
    expect(verse.filename, 'selah-juan-14-27-test');
  });
  test('WAV credit preserves the original audio and fixes chunk lengths', () {
    final original = waveFixture();
    final result = addWavAttribution(original, content.attribution);
    expect(result.sublist(8, original.length), original.sublist(8));
    expect(ByteData.sublistView(result).getUint32(4, Endian.little),
        result.length - 8);
    expect(
        utf8.decode(result.sublist(original.length + 20), allowMalformed: true),
        contains(content.credit));
    expect(() => addWavAttribution(Uint8List(44), 'credit'),
        throwsFormatException);
    final empty = waveFixture()..[40] = 0;
    expect(() => addWavAttribution(empty, 'credit'), throwsFormatException);
  });
  testWidgets('PNG export creates a real high-resolution verse card',
      (tester) async {
    final png = (await tester
        .runAsync(() => renderVerseImage(content, dateLabel: 'Tue, Dec 8')))!;
    expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final codec = (await tester.runAsync(() => ui.instantiateImageCodec(png)))!;
    final frame = (await tester.runAsync(codec.getNextFrame))!;
    expect(frame.image.width, 1080);
    expect(frame.image.height, greaterThanOrEqualTo(1080));
    frame.image.dispose();
    codec.dispose();
  });
  testWidgets(
      'Audio generation receives verse words only and exposes download actions',
      (tester) async {
    final audio = TestVerseAudio();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DailyVerseShareSheet(
                content: content, dateLabel: 'Tue, Dec 8', audio: audio))));
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    final generate = find.text('Create verse audio');
    await tester.ensureVisible(generate);
    await tester.pumpAndSettle();
    await tester.tap(generate);
    await tester.pumpAndSettle();
    expect(audio.spoken!.text, content.text);
    expect(audio.spoken!.text, isNot(contains('Technical')));
    expect(find.text('Download audio'), findsOneWidget);
    expect(find.text('Share audio'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
