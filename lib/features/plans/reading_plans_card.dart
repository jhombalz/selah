import 'package:flutter/material.dart';
import '../../data/bible.dart';
import '../../data/user_database.dart';
import 'reading_plan.dart';
import 'plan_progress.dart';
import 'reading_plans_page.dart';

class ReadingPlansCard extends StatefulWidget {
  final UserDatabase database;
  final Bible bible;
  final ValueChanged<String> onRead;
  const ReadingPlansCard(
      {super.key,
      required this.database,
      required this.bible,
      required this.onRead});
  @override
  State<ReadingPlansCard> createState() => _ReadingPlansCardState();
}

class _ReadingPlansCardState extends State<ReadingPlansCard> {
  String? subtitle;
  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    try {
      final data = await widget.database.load();
      String? active;
      for (final p in readingPlans) {
        final value = data.preferences['plan:${p.id}'];
        if (value != null) {
          final progress = PlanProgress.decode('plan:${p.id}', value);
          if (progress.count < p.days.length) {
            active =
                '${p.title} · ${progress.count}/${p.days.length} days complete';
            break;
          }
        }
      }
      if (mounted) setState(() => subtitle = active);
    } catch (_) {
      /* The library offers retry if local storage is unavailable. */
    }
  }

  @override
  Widget build(BuildContext context) => Card(
      child: ListTile(
          contentPadding: const EdgeInsets.all(20),
          leading: const Icon(Icons.route_outlined),
          title: Text(subtitle == null
              ? 'Bible reading plans'
              : 'Continue your reading plan'),
          subtitle: Text(subtitle ??
              '15 guided plans · Read, reflect, pray, and grow at your pace.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ReadingPlansPage(
                    database: widget.database,
                    bible: widget.bible,
                    onRead: widget.onRead)));
            if (mounted) await reload();
          }));
}
