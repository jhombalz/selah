import 'reading_plan.dart';

class PlanProgress {
  final String id;
  final int completed;
  final DateTime started;
  const PlanProgress(this.id, this.completed, this.started);
  String get key => 'plan:$id';
  String encode() => '$completed,${started.toUtc().toIso8601String()}';
  bool done(int day) => (completed & (1 << day)) != 0;
  int get count =>
      completed.toRadixString(2).split('').where((c) => c == '1').length;
  int next(int length) {
    for (var i = 0; i < length; i++) {
      if (!done(i)) return i;
    }
    return length - 1;
  }

  PlanProgress toggle(int day) =>
      PlanProgress(id, completed ^ (1 << day), started);
  static PlanProgress decode(String key, String value) {
    final matches = readingPlans.where((p) => key == 'plan:${p.id}');
    final parts = value.split(',');
    final mask = parts.isEmpty ? null : int.tryParse(parts[0]);
    final date = parts.length == 2 ? DateTime.tryParse(parts[1]) : null;
    if (matches.isEmpty ||
        mask == null ||
        mask < 0 ||
        mask >= (1 << matches.first.days.length) ||
        date == null) {
      throw const FormatException('Invalid reading plan progress.');
    }
    return PlanProgress(matches.first.id, mask, date);
  }
}
