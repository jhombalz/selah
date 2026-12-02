import 'growth_entry.dart';
import 'memory_progress.dart';
import 'user_database.dart';

class ReviewWeek {
  final DateTime start;
  ReviewWeek(DateTime date)
      : start = DateTime(date.toLocal().year, date.toLocal().month,
            date.toLocal().day - (date.toLocal().weekday - DateTime.monday));
  DateTime get end => DateTime(start.year, start.month, start.day + 7);
  DateTime get lastDay => DateTime(start.year, start.month, start.day + 6);
  ReviewWeek shift(int weeks) =>
      ReviewWeek(DateTime(start.year, start.month, start.day + weeks * 7));
  String get dateKey =>
      '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
  String get entryId => 'weekly-$dateKey';
  String get cardId => 'weekly:$dateKey';
  bool contains(DateTime date) =>
      !date.toLocal().isBefore(start) && date.toLocal().isBefore(end);
  factory ReviewWeek.fromEntry(GrowthEntry entry) {
    if (entry.kind != 'weekly' || entry.cardId == null) {
      throw const FormatException('Invalid weekly reflection.');
    }
    final date = DateTime.tryParse(entry.cardId!.replaceFirst('weekly:', ''));
    if (date == null) throw const FormatException('Invalid review week.');
    final week = ReviewWeek(date);
    if (week.cardId != entry.cardId || week.entryId != entry.id) {
      throw const FormatException('Invalid review week.');
    }
    return week;
  }
}

class WeeklySnapshot {
  final ReviewWeek week;
  final List<ReadingEntry> passages;
  final List<MemoryProgress> practiced;
  final List<GrowthEntry> reflections, actions, prayers;
  final GrowthEntry? saved, previous;
  WeeklySnapshot(UserData data, this.week)
      : passages = data.history
            .where((entry) => week.contains(entry.visitedAt))
            .toList()
          ..sort((a, b) => b.visitedAt.compareTo(a.visitedAt)),
        practiced = [
          for (final pref in data.preferences.entries)
            if (pref.key.startsWith('memory:'))
              MemoryProgress.decode(pref.key, pref.value)
        ]
            .where((entry) =>
                entry.lastReview != null && week.contains(entry.lastReview!))
            .toList(),
        reflections = data.growth
            .where((entry) =>
                entry.kind == 'session' &&
                entry.reflection.trim().isNotEmpty &&
                _touched(entry, week))
            .toList(),
        actions = data.growth
            .where((entry) =>
                entry.kind == 'session' &&
                entry.createdAt.toLocal().isBefore(week.end) &&
                entry.action.trim().isNotEmpty &&
                (!entry.actionDone || _touched(entry, week)))
            .toList(),
        prayers = data.growth
            .where((entry) =>
                entry.kind == 'prayer' &&
                entry.createdAt.toLocal().isBefore(week.end) &&
                (entry.status == 'Still praying' || _touched(entry, week)))
            .toList(),
        saved =
            data.growth.where((entry) => entry.id == week.entryId).firstOrNull,
        previous = data.growth
            .where((entry) => entry.id == week.shift(-1).entryId)
            .firstOrNull;

  static bool _touched(GrowthEntry entry, ReviewWeek week) =>
      week.contains(entry.createdAt) ||
      week.contains(entry.updatedAt) ||
      entry.updates.any((update) => week.contains(update.date));
}
