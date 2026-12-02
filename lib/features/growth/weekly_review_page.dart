import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/bible.dart';
import '../../data/growth_entry.dart';
import '../../data/user_database.dart';
import '../../data/weekly_review.dart';
import '../../data/translations.dart';
import 'growth_page.dart';
import 'reflection_voice_button.dart';

class WeeklyReviewPage extends StatefulWidget {
  final UserDatabase database;
  final Bible bible;
  final void Function(GrowthEntry) onRead;
  final DateTime? initialWeek;
  const WeeklyReviewPage(
      {super.key,
      required this.database,
      required this.bible,
      required this.onRead,
      this.initialWeek});
  @override
  State<WeeklyReviewPage> createState() => _WeeklyReviewPageState();
}

class _WeeklyReviewPageState extends State<WeeklyReviewPage>
    with WidgetsBindingObserver {
  late ReviewWeek week = ReviewWeek(widget.initialWeek ?? DateTime.now());
  WeeklySnapshot? snapshot;
  GrowthEntry? entry;
  final reflection = TextEditingController(),
      prayer = TextEditingController(),
      action = TextEditingController();
  Future<void> writes = Future.value();
  bool loading = true, saving = false, closing = false, allowPop = false;
  String? error;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  Future<void> load() async {
    final token = ++generation;
    setState(() {
      loading = true;
      error = null;
      entry = null;
      snapshot = null;
    });
    try {
      final data = await widget.database.load();
      if (!mounted || token != generation) return;
      final result = WeeklySnapshot(data, week);
      final now = DateTime.now().toUtc();
      final saved = result.saved ??
          GrowthEntry(
              id: week.entryId,
              kind: 'weekly',
              title: 'Walk with God · ${week.dateKey}',
              translation: widget.bible.id,
              cardId: week.cardId,
              createdAt: now,
              updatedAt: now);
      setState(() {
        snapshot = result;
        entry = saved;
        reflection.text = saved.reflection;
        prayer.text = saved.prayer;
        action.text = saved.action;
        loading = false;
      });
    } catch (_) {
      if (mounted && token == generation) {
        setState(() {
          loading = false;
          error = 'Your weekly reflection could not be loaded. Please retry.';
        });
      }
    }
  }

  Future<bool> save({bool finish = false}) async {
    final value = entry;
    if (value == null || loading) return false;
    value.reflection = reflection.text;
    value.prayer = prayer.text;
    value.action = action.text;
    value.updatedAt = DateTime.now().toUtc();
    if (finish) value.completed = true;
    final copy = GrowthEntry.fromJson(value.toJson());
    final pending = writes.then((_) => widget.database.saveGrowth(copy));
    writes = pending.catchError((Object _) {});
    if (mounted) setState(() => saving = true);
    try {
      await pending;
      if (mounted) {
        setState(() {
          saving = false;
          error = null;
        });
      }
      return true;
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error =
              'Your changes could not be saved. Please retry before leaving.';
        });
      }
      return false;
    }
  }

  Future<void> close() async {
    if (closing) return;
    closing = true;
    if (entry != null && !loading && !await save()) {
      closing = false;
      return;
    }
    if (!mounted) return;
    setState(() => allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> changeWeek(int direction) async {
    if (loading || saving || (entry != null && !await save())) return;
    if (!mounted) return;
    week = week.shift(direction);
    await load();
  }

  Future<void> revisit(GrowthEntry item) async {
    if (!await save() || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => GrowthEditor(
            database: widget.database,
            bible: widget.bible,
            entry: GrowthEntry.fromJson(item.toJson()),
            onRead: widget.onRead)));
    if (mounted) await load();
  }

  Future<void> markAction(GrowthEntry item, bool done) async {
    final copy = GrowthEntry.fromJson(item.toJson())
      ..actionDone = done
      ..updatedAt = DateTime.now().toUtc();
    setState(() => saving = true);
    try {
      await widget.database.saveGrowth(copy);
      if (await save() && mounted) await load();
    } catch (_) {
      if (mounted) {
        setState(
            () => error = 'This action could not be updated. Please retry.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> readChapter(String reference) async {
    if (!await save() || !mounted) return;
    final now = DateTime.now().toUtc();
    widget.onRead(GrowthEntry(
        id: week.entryId,
        kind: 'weekly',
        title: 'Weekly reading',
        translation: widget.bible.id,
        cardId: week.cardId,
        reference: '$reference.1',
        createdAt: now,
        updatedAt: now));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && entry != null && !loading) {
      unawaited(save());
    }
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    reflection.dispose();
    prayer.dispose();
    action.dispose();
    super.dispose();
  }

  Widget section(String title, String prompt, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Card(
          elevation: 0,
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(prompt),
                    const SizedBox(height: 12),
                    ...children
                  ]))));

  Widget field(String label, TextEditingController controller, String hint) =>
      TextField(
          controller: controller,
          minLines: 3,
          maxLines: 8,
          maxLength: 100000,
          decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
              counterText: ''),
          onChanged: (_) => unawaited(save()));

  @override
  Widget build(BuildContext context) {
    final data = snapshot;
    final local = MaterialLocalizations.of(context);
    final currentWeek = ReviewWeek(DateTime.now());
    return PopScope(
        canPop: allowPop,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(close());
        },
        child: Scaffold(
            appBar: AppBar(title: const Text('Walk with God')),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child:
                        ListView(padding: const EdgeInsets.all(24), children: [
                      Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              borderRadius: BorderRadius.circular(24)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.spa_outlined, size: 32),
                                const SizedBox(height: 12),
                                Text('Look back with grace.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(fontFamily: 'SourceSerif4')),
                                const SizedBox(height: 8),
                                const Text(
                                    'Notice what stayed with you, bring it into prayer, and choose one faithful next step. No score. No streak to protect.')
                              ])),
                      const SizedBox(height: 16),
                      Row(children: [
                        IconButton(
                            tooltip: 'Previous week',
                            onPressed:
                                loading || saving ? null : () => changeWeek(-1),
                            icon: const Icon(Icons.chevron_left)),
                        Expanded(
                            child: Column(children: [
                          Text(
                              '${local.formatShortDate(week.start)} – ${local.formatShortDate(week.lastDay)}',
                              textAlign: TextAlign.center),
                          Text(
                              week.dateKey == currentWeek.dateKey
                                  ? 'This week · so far'
                                  : 'Weekly reflection',
                              style: Theme.of(context).textTheme.bodySmall)
                        ])),
                        IconButton(
                            tooltip: 'Next week',
                            onPressed: loading ||
                                    saving ||
                                    !week.start.isBefore(currentWeek.start)
                                ? null
                                : () => changeWeek(1),
                            icon: const Icon(Icons.chevron_right))
                      ]),
                      if (loading) const LinearProgressIndicator(),
                      if (error != null) ...[
                        Text(error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                        TextButton(
                            onPressed: loading
                                ? null
                                : entry == null
                                    ? load
                                    : () => save(),
                            child: const Text('Retry'))
                      ],
                      if (!loading && data != null) ...[
                        if (data.previous?.action.trim().isNotEmpty == true)
                          section(
                              'Last week’s next step',
                              'How did this go? You can carry it forward without marking it done.',
                              [
                                CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(data.previous!.action),
                                    value: data.previous!.actionDone,
                                    onChanged: saving
                                        ? null
                                        : (value) => markAction(
                                            data.previous!, value == true))
                              ]),
                        section('Scripture revisited',
                            'What did these passages help you notice?', [
                          if (data.passages.isEmpty)
                            const Text(
                                'No chapter openings recorded for this week. You can still reflect on Scripture you read elsewhere.'),
                          for (final item in data.passages.take(6))
                            ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.menu_book_outlined),
                                title: Text(_chapterLabel(item.reference)),
                                subtitle: Text(
                                    'Open in ${widget.bible.abbreviation}'),
                                onTap: () => readChapter(item.reference)),
                          if (data.practiced.isNotEmpty) ...[
                            const Divider(),
                            const Text('Verses practiced'),
                            for (final item in data.practiced.take(4))
                              ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading:
                                      const Icon(Icons.psychology_outlined),
                                  title: Text(
                                      widget.bible.reference(item.reference)),
                                  subtitle: Text(
                                      'Practiced in ${editionLabel(item.translation)}'))
                          ],
                        ]),
                        section(
                            'What stayed with you?',
                            'Revisit a reflection you choose. What are you learning about God, yourself, or loving others?',
                            [
                              for (final item in data.reflections.take(4))
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(item.title),
                                    subtitle: Text(
                                        'Revisit reflection · ${editionLabel(item.translation)}'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => revisit(item)),
                              ReflectionVoiceButton(
                                  controller: reflection,
                                  onChanged: () => unawaited(save())),
                              field('My weekly reflection', reflection,
                                  'An observation, question, or moment of gratitude…')
                            ]),
                        section(
                            'Faith in action',
                            'What happened when you tried a practical response? What would you like to try again?',
                            [
                              if (data.actions.isEmpty)
                                const Text(
                                    'Your saved actions from My time with God will appear here.'),
                              for (final item in data.actions.take(6))
                                Column(children: [
                                  CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(item.action),
                                      value: item.actionDone,
                                      onChanged: saving
                                          ? null
                                          : (value) =>
                                              markAction(item, value == true)),
                                  TextButton(
                                      onPressed: () => revisit(item),
                                      child:
                                          const Text('Revisit this response'))
                                ])
                            ]),
                        section(
                            'Bring it into prayer',
                            'Who or what would you like to bring before God? Revisit an ongoing prayer or add an update.',
                            [
                              for (final item in data.prayers.take(5))
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.favorite_outline),
                                    title: Text(item.title),
                                    subtitle: Text(item.status),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => revisit(item)),
                              field('My weekly prayer', prayer,
                                  'God, here is what I want to bring to You…')
                            ]),
                        section(
                            'One next step',
                            'Who could you encourage, forgive, listen to, or care for in the coming week?',
                            [
                              field('My next step', action,
                                  'This coming week, I will…')
                            ]),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                            onPressed: saving
                                ? null
                                : () async {
                                    if (await save(finish: true) &&
                                        context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  'Weekly reflection saved on this device.')));
                                    }
                                  },
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('Save weekly reflection')),
                        const SizedBox(height: 12),
                        Text(
                            saving
                                ? 'Saving…'
                                : entry?.completed == true
                                    ? 'Weekly reflection saved · you can keep editing'
                                    : 'Drafts save as you write',
                            textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        const Text(
                            'Private and offline · included in your backups. Activity reflects the latest saved dates for each chapter and practice verse, so this is a reflection aid rather than a complete activity log. Ongoing prayers and unfinished actions can carry over from earlier weeks.',
                            style: TextStyle(fontSize: 12)),
                      ],
                    ])))));
  }

  String _chapterLabel(String reference) {
    final parts = reference.split('.');
    return '${widget.bible.books.firstWhere((book) => book.id == parts.first).name} ${parts[1]}';
  }

  String editionLabel(String id) =>
      translationCatalog
          .where((item) => item.id == id)
          .firstOrNull
          ?.abbreviation ??
      id.toUpperCase();
}
