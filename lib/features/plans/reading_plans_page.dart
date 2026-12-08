import 'package:flutter/material.dart';
import '../../data/bible.dart';
import '../../data/user_database.dart';
import 'reading_plan.dart';
import 'plan_progress.dart';

class ReadingPlansPage extends StatefulWidget {
  final UserDatabase database;
  final Bible bible;
  final ValueChanged<String> onRead;
  const ReadingPlansPage(
      {super.key,
      required this.database,
      required this.bible,
      required this.onRead});
  @override
  State<ReadingPlansPage> createState() => _ReadingPlansPageState();
}

class _ReadingPlansPageState extends State<ReadingPlansPage> {
  final progress = <String, PlanProgress>{};
  String query = '', topic = 'All';
  bool mine = false, loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.database.load();
      for (final p in readingPlans) {
        final value = data.preferences['plan:${p.id}'];
        if (value != null) {
          progress[p.id] = PlanProgress.decode('plan:${p.id}', value);
        }
      }
      if (mounted) {
        setState(() {
          loading = false;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Plans could not be loaded. Please retry.';
        });
      }
    }
  }

  Future<void> open(ReadingPlan plan) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ReadingPlanPage(
            plan: plan,
            bible: widget.bible,
            database: widget.database,
            initial: progress[plan.id],
            onRead: widget.onRead)));
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = readingPlans
        .where((p) =>
            (!mine || progress.containsKey(p.id)) &&
            (topic == 'All' || p.topic == topic) &&
            '${p.title} ${p.description}'
                .toLowerCase()
                .contains(query.toLowerCase()))
        .toList();
    return Scaffold(
        appBar: AppBar(title: const Text('Reading plans')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
                ? Center(
                    child: TextButton(onPressed: load, child: Text(error!)))
                : Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: CustomScrollView(slivers: [
                          SliverPadding(
                              padding: const EdgeInsets.all(20),
                              sliver: SliverList.list(children: [
                                Text('A little time. A deeper walk.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium),
                                const SizedBox(height: 8),
                                const Text(
                                    'Choose a plan. Read the passage, reflect, pray, and take one small step. Your pace matters more than a streak.'),
                                const SizedBox(height: 20),
                                TextField(
                                    decoration: const InputDecoration(
                                        prefixIcon: Icon(Icons.search),
                                        hintText: 'Find a reading plan',
                                        border: OutlineInputBorder()),
                                    onChanged: (v) =>
                                        setState(() => query = v)),
                                const SizedBox(height: 12),
                                Wrap(spacing: 8, runSpacing: 6, children: [
                                  ChoiceChip(
                                      label: const Text('Browse all'),
                                      selected: !mine,
                                      onSelected: (_) =>
                                          setState(() => mine = false)),
                                  ChoiceChip(
                                      label:
                                          Text('My plans (${progress.length})'),
                                      selected: mine,
                                      onSelected: (_) =>
                                          setState(() => mine = true))
                                ]),
                                const SizedBox(height: 12),
                                SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(children: [
                                      for (final t in [
                                        'All',
                                        ...readingPlans
                                            .map((p) => p.topic)
                                            .toSet()
                                      ])
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(right: 8),
                                            child: FilterChip(
                                                label: Text(t),
                                                selected: topic == t,
                                                onSelected: (_) =>
                                                    setState(() => topic = t)))
                                    ])),
                                if (filtered.isEmpty)
                                  const Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Text(
                                          'No plans here yet. Browse all plans to find your next reading.')),
                              ])),
                          SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                              sliver: SliverLayoutBuilder(
                                  builder: (context, constraints) => SliverGrid(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: constraints
                                                          .crossAxisExtent >
                                                      850
                                                  ? 3
                                                  : constraints
                                                              .crossAxisExtent >
                                                          550
                                                      ? 2
                                                      : 1,
                                              mainAxisExtent: 310,
                                              crossAxisSpacing: 16,
                                              mainAxisSpacing: 16),
                                      delegate: SliverChildBuilderDelegate(
                                          (context, index) {
                                        final p = filtered[index],
                                            state = progress[p.id];
                                        return Card(
                                            clipBehavior: Clip.antiAlias,
                                            child: InkWell(
                                                onTap: () => open(p),
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .stretch,
                                                    children: [
                                                      PlanCover(
                                                          plan: p,
                                                          compact: true),
                                                      Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(16),
                                                          child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                    '${p.days.length} days · ${p.topic}',
                                                                    style: Theme.of(
                                                                            context)
                                                                        .textTheme
                                                                        .labelLarge),
                                                                const SizedBox(
                                                                    height: 8),
                                                                Text(p.description,
                                                                    maxLines: 2,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis),
                                                                const SizedBox(
                                                                    height: 12),
                                                                if (state !=
                                                                    null) ...[
                                                                  LinearProgressIndicator(
                                                                      value: state
                                                                              .count /
                                                                          p.days
                                                                              .length),
                                                                  const SizedBox(
                                                                      height:
                                                                          8),
                                                                  Text(state.count ==
                                                                          p.days
                                                                              .length
                                                                      ? 'Completed · revisit plan'
                                                                      : 'Continue · ${state.count} of ${p.days.length} days complete')
                                                                ] else
                                                                  const Text(
                                                                      'Preview plan →')
                                                              ]))
                                                    ])));
                                      }, childCount: filtered.length))))
                        ]))));
  }
}

class PlanCover extends StatelessWidget {
  final ReadingPlan plan;
  final bool compact;
  const PlanCover({super.key, required this.plan, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
        height: compact ? 130 : 230,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
          colors.primary,
          Color.lerp(colors.primary, colors.tertiary, .65)!
        ], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('SELAH · ${plan.topic.toUpperCase()}',
                  style: TextStyle(
                      color: colors.onPrimary, fontSize: 11, letterSpacing: 2)),
              const SizedBox(height: 12),
              Text(plan.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: colors.onPrimary,
                      fontFamily: 'SourceSerif4',
                      fontSize: compact ? 22 : 32,
                      height: 1.15))
            ]));
  }
}

class ReadingPlanPage extends StatefulWidget {
  final ReadingPlan plan;
  final Bible bible;
  final UserDatabase database;
  final PlanProgress? initial;
  final ValueChanged<String> onRead;
  const ReadingPlanPage(
      {super.key,
      required this.plan,
      required this.bible,
      required this.database,
      this.initial,
      required this.onRead});
  @override
  State<ReadingPlanPage> createState() => _ReadingPlanPageState();
}

class _ReadingPlanPageState extends State<ReadingPlanPage> {
  PlanProgress? progress;
  int day = 0;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    progress = widget.initial;
    day = progress?.next(widget.plan.days.length) ?? 0;
  }

  Future<void> persist(PlanProgress value) async {
    setState(() => busy = true);
    try {
      await widget.database.setPreferences({value.key: value.encode()});
      if (mounted) {
        setState(() {
          progress = value;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            error = 'Your progress could not be saved. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan, d = p.days[day], state = progress;
    return Scaffold(
        appBar: AppBar(title: Text(p.title)),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: PlanCover(plan: p)),
                  const SizedBox(height: 20),
                  Text(p.description),
                  const SizedBox(height: 8),
                  Text(
                      '${p.days.length} days · ${p.id == 'mark' ? '10–15' : '5–10'} minutes a day · SELAH original reading guide'),
                  const SizedBox(height: 16),
                  if (state != null) ...[
                    LinearProgressIndicator(value: state.count / p.days.length),
                    const SizedBox(height: 8),
                    Text(
                        '${state.count} of ${p.days.length} days complete. Resume anytime; missed days stay available.')
                  ] else
                    const Text(
                        'Preview any day below. Start the plan when you are ready. Scripture opens in your selected Bible translation.'),
                  const SizedBox(height: 20),
                  Text('DAY ${day + 1} OF ${p.days.length}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (var i = 0; i < p.days.length; i++)
                          Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                  label: Text(
                                      '${i + 1}${state?.done(i) == true ? ' ✓' : ''}'),
                                  selected: i == day,
                                  onSelected: busy
                                      ? null
                                      : (_) => setState(() => day = i)))
                      ])),
                  const SizedBox(height: 24),
                  Text(d.title,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  Card(
                      child: ListTile(
                          leading: const Icon(Icons.auto_stories_outlined),
                          title: Text(widget.bible.reference(d.reference)),
                          subtitle:
                              Text('Read in ${widget.bible.abbreviation}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap:
                              busy ? null : () => widget.onRead(d.reference))),
                  const SizedBox(height: 20),
                  section('Read in context', d.context),
                  section('A moment to reflect', p.reflection),
                  section('Reflect', d.question),
                  section('Pray', d.prayer),
                  section('Put it into practice', d.action),
                  const Text(
                      'This guide is a reflection aid, not Scripture. Read the passage in context. You can keep your personal response in Devotion or add a Note to a verse.'),
                  const SizedBox(height: 20),
                  if (error != null)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  if (busy) const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.end,
                    children: [
                      if (day > 0)
                        TextButton(
                            onPressed:
                                busy ? null : () => setState(() => day--),
                            child: const Text('Previous day')),
                      if (state == null)
                        FilledButton(
                            onPressed: busy
                                ? null
                                : () => persist(PlanProgress(
                                    p.id, 0, DateTime.now().toUtc())),
                            child: const Text('Start this plan'))
                      else
                        OutlinedButton.icon(
                            onPressed:
                                busy ? null : () => persist(state.toggle(day)),
                            icon: Icon(state.done(day)
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked),
                            label: Text(state.done(day)
                                ? 'Completed · undo'
                                : 'Mark day complete')),
                      if (day < p.days.length - 1)
                        FilledButton(
                            onPressed:
                                busy ? null : () => setState(() => day++),
                            child: const Text('Next day'))
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (state?.count == p.days.length)
                    const Card(
                        child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                                'Plan complete. Take a moment to thank God and consider what you want to carry into everyday life. You can revisit every day.'))),
                ]))));
  }

  Widget section(String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(body, style: const TextStyle(height: 1.65))
      ]));
}
