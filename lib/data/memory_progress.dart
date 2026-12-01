import 'dart:convert';
import 'scripture_range.dart';

class MemoryProgress {
  final String translation, reference;
  final int reviews;
  final DateTime due;
  final DateTime? lastReview;
  const MemoryProgress(this.translation, this.reference, this.reviews, this.due,
      [this.lastReview]);
  String get key => 'memory:$translation:$reference';
  String encode() => jsonEncode({
        'count': reviews,
        'due': due.toUtc().millisecondsSinceEpoch,
        'last': lastReview?.toUtc().millisecondsSinceEpoch
      });

  factory MemoryProgress.decode(String key, String value) {
    final match =
        RegExp(r'^memory:([a-z0-9_-]{1,64}):(\w+\.\d+\.\d+(?:-\d+)?)$')
            .firstMatch(key);
    if (match == null || value.length > 128) {
      throw const FormatException('Invalid memory verse.');
    }
    final row = jsonDecode(value);
    const maxDate = 253402300799999;
    if (row is! Map<String, dynamic> ||
        row['count'] is! int ||
        row['count'] < 0 ||
        row['count'] > 1000 ||
        row['due'] is! int ||
        row['due'] < 0 ||
        row['due'] > maxDate ||
        (row['last'] != null &&
            (row['last'] is! int ||
                row['last'] < 0 ||
                row['last'] > maxDate))) {
      throw const FormatException('Invalid memory review progress.');
    }
    final reference = ScriptureRange.parse(match[2]!).reference;
    return MemoryProgress(
        match[1]!,
        reference,
        row['count'],
        DateTime.fromMillisecondsSinceEpoch(row['due'], isUtc: true),
        row['last'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['last'], isUtc: true));
  }

  bool reviewedToday(DateTime now) {
    final last = lastReview?.toLocal(), today = now.toLocal();
    return last != null &&
        last.year == today.year &&
        last.month == today.month &&
        last.day == today.day;
  }

  MemoryProgress review(DateTime now, {required bool remembered}) {
    if (reviewedToday(now)) return this;
    const intervals = [1, 3, 7, 14, 30];
    final days =
        remembered ? intervals[reviews.clamp(0, intervals.length - 1)] : 1;
    final today = now.toLocal();
    final next = DateTime(today.year, today.month, today.day + days);
    return MemoryProgress(
        translation,
        reference,
        remembered ? (reviews + 1).clamp(0, 1000) : 0,
        next.toUtc(),
        now.toUtc());
  }
}

String memoryPracticeText(String text, int stage) {
  var index = 0;
  return text.replaceAllMapped(RegExp(r'\S+'), (match) {
    final word = match[0]!;
    final hidden = stage >= 3 ||
        (stage == 2 && index % 3 < 2) ||
        (stage == 1 && index % 3 == 0);
    index++;
    return hidden
        ? word.replaceAll(RegExp(r'[\p{L}\p{N}]', unicode: true), '•')
        : word;
  });
}
