import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../data/bible.dart';

class VerseMediaContent {
  final String text, reference, translation, credit, details, language;
  const VerseMediaContent(
      {required this.text,
      required this.reference,
      required this.translation,
      required this.credit,
      required this.details,
      required this.language});
  factory VerseMediaContent.fromBible(Bible bible, String reference) =>
      VerseMediaContent(
          text: bible.verse(reference).text,
          reference: bible.reference(reference),
          translation: bible.abbreviation,
          language: bible.language,
          credit: bible.licenseText.trim().isNotEmpty
              ? bible.licenseText.trim().split('\n').first
              : bible.id == 'cebocb'
                  ? 'Biblica® Open Ang Pulong sa Dios™ · © 2009, 2010, 2014, 2024 Biblica, Inc. · CC BY-SA 4.0'
                  : '${bible.title} · ${bible.abbreviation}',
          details: bible.licenseText);
  String get filename =>
      'selah-${reference.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').toLowerCase()}-${translation.toLowerCase()}';
  String get attribution =>
      '$reference · $translation\n$credit\nGenerated narration · SELAH · Pause. Reflect. Grow.';
  String get speechLanguage =>
      language.toLowerCase().contains('english') ? 'en-US' : 'fil-PH';
  bool get usesFilipinoForCebuano => language.toLowerCase().contains('cebuano');
}

Future<void>? _verseFonts;
Future<void> _loadVerseFonts() =>
    _verseFonts ??= (FontLoader('SelahVerseExport')
          ..addFont(rootBundle
              .load('assets/fonts/source-serif-4/SourceSerif4-Regular.ttf'))
          ..addFont(rootBundle
              .load('assets/fonts/source-serif-4/SourceSerif4-Bold.ttf')))
        .load();

/// A code-rendered verse card with no journal text or technical source notes.
Future<Uint8List> renderVerseImage(VerseMediaContent content,
    {String? dateLabel}) async {
  await _loadVerseFonts();
  const width = 1080.0, margin = 92.0, usable = width - margin * 2;
  TextPainter painter(String text, double size, Color color,
          {FontWeight? weight, double height = 1.45}) =>
      TextPainter(
          text: TextSpan(
              text: text,
              style: TextStyle(
                  fontSize: size,
                  color: color,
                  fontFamily: 'SelahVerseExport',
                  fontWeight: weight,
                  height: height)),
          textDirection: TextDirection.ltr)
        ..layout(maxWidth: usable);
  final quote = painter(content.text, content.text.length > 700 ? 40 : 52,
      const Color(0xff263d34));
  final reference = painter('${content.reference} · ${content.translation}', 28,
      const Color(0xff176c56),
      weight: FontWeight.w600);
  final credit = painter(content.credit, 21, const Color(0xff53685e));
  final height = (540 + quote.height + reference.height + credit.height)
      .clamp(1080.0, 16000.0)
      .ceil();
  if (content.text.length > 16000 || quote.height + credit.height > 15000) {
    throw const FormatException('This passage is too long for a verse image.');
  }
  final recorder = ui.PictureRecorder();
  // Use one recording canvas for the full exported image.
  final drawing = Canvas(recorder);
  drawing.drawRect(Rect.fromLTWH(0, 0, width, height.toDouble()),
      Paint()..color = const Color(0xfff6f3e9));
  drawing.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(40, 40, 1000, height - 80.0),
          const Radius.circular(36)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xffcad6c9));
  drawing.drawLine(
      const Offset(margin, 155),
      const Offset(margin + 80, 155),
      Paint()
        ..strokeWidth = 5
        ..color = const Color(0xffb89b55));
  painter('VERSE OF THE DAY', 24, const Color(0xff176c56),
          weight: FontWeight.w600)
      .paint(drawing, const Offset(margin, 86));
  if (dateLabel != null) {
    painter(dateLabel, 22, const Color(0xff53685e))
        .paint(drawing, const Offset(margin, 177));
  }
  final contentHeight = quote.height + reference.height + credit.height;
  var y = 250.0 + ((height - 540 - contentHeight) / 2).clamp(0.0, 10000.0);
  quote.paint(drawing, Offset(margin, y));
  y += quote.height + 34;
  reference.paint(drawing, Offset(margin, y));
  y += reference.height + 36;
  credit.paint(drawing, Offset(margin, y));
  painter('SELAH  ·  Pause. Reflect. Grow.', 23, const Color(0xff176c56))
      .paint(drawing, Offset(margin, height - 116.0));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) throw StateError('Could not create verse image.');
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
    quote.dispose();
    reference.dispose();
    credit.dispose();
  }
}

class VerseAudio {
  static const channel = MethodChannel('selah/verse_audio');
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<Uint8List> create(VerseMediaContent content) async {
    if (!supported) {
      throw const FormatException(
          'Verse audio downloads are available on Android.');
    }
    final bytes = await channel.invokeMethod<Uint8List>('synthesize',
        {'text': content.text, 'language': content.speechLanguage});
    if (bytes == null) throw const FormatException('No audio was generated.');
    return addWavAttribution(bytes, content.attribution);
  }

  Future<void> cancel() async {
    if (supported) await channel.invokeMethod<void>('cancel');
  }
}

/// Add source credit to the WAV's standard LIST/INFO metadata, retaining PCM.
Uint8List addWavAttribution(Uint8List audio, String credit) {
  if (audio.length < 44 ||
      ascii.decode(audio.sublist(0, 4), allowInvalid: true) != 'RIFF' ||
      ascii.decode(audio.sublist(8, 12), allowInvalid: true) != 'WAVE') {
    throw const FormatException(
        'This voice did not create a supported WAV file.');
  }
  var offset = 12;
  var hasAudio = false;
  final original = ByteData.sublistView(audio);
  while (offset + 8 <= audio.length) {
    final length = original.getUint32(offset + 4, Endian.little);
    if (offset + 8 + length > audio.length) {
      throw const FormatException('Incomplete verse audio file.');
    }
    if (ascii.decode(audio.sublist(offset, offset + 4), allowInvalid: true) ==
            'data' &&
        length > 0) {
      hasAudio = true;
    }
    offset += 8 + length + (length.isOdd ? 1 : 0);
  }
  if (!hasAudio) {
    throw const FormatException('The installed voice returned empty audio.');
  }
  final text = Uint8List.fromList([...utf8.encode(credit), 0]);
  final padding = text.length.isOdd ? 1 : 0;
  final info = ByteData(20 + text.length + padding);
  final out = info.buffer.asUint8List();
  out.setRange(0, 4, ascii.encode('LIST'));
  info.setUint32(4, 12 + text.length + padding, Endian.little);
  out.setRange(8, 12, ascii.encode('INFO'));
  out.setRange(12, 16, ascii.encode('ICMT'));
  info.setUint32(16, text.length, Endian.little);
  out.setRange(20, 20 + text.length, text);
  final result = Uint8List.fromList([...audio, ...out]);
  ByteData.sublistView(result).setUint32(4, result.length - 8, Endian.little);
  return result;
}
