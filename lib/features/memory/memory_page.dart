import 'package:flutter/material.dart';
import '../../data/bible.dart';
import '../../data/memory_progress.dart';
import '../../data/user_database.dart';
import '../common/selah_dialog.dart';

class MemoryPage extends StatefulWidget {
  final UserDatabase database;
  final Bible bible;
  final String? initialReference;
  const MemoryPage(
      {super.key,
      required this.database,
      required this.bible,
      this.initialReference});
  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  List<MemoryProgress> entries = [];
  MemoryProgress? current;
  bool loading = true, busy = false;
  String? error;
  int stage = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.database.load();
      final records = [
        for (final item in data.preferences.entries)
          if (item.key.startsWith('memory:${widget.bible.id}:'))
            MemoryProgress.decode(item.key, item.value)
      ];
      final reference = widget.initialReference;
      if (reference != null &&
          !records.any((entry) => entry.reference == reference)) {
        final entry = MemoryProgress(
            widget.bible.id, reference, 0, DateTime.now().toUtc());
        await widget.database.setPreferences({entry.key: entry.encode()});
        records.add(entry);
      }
      records.sort((a, b) => a.due.compareTo(b.due));
      if (!mounted) return;
      setState(() {
        entries = records;
        current = reference == null
            ? null
            : records.firstWhere((entry) => entry.reference == reference);
        loading = false;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Your memory verses could not be loaded. Please retry.';
        });
      }
    }
  }

  Future<void> review(bool remembered) async {
    if (busy || current == null) return;
    final updated = current!.review(DateTime.now(), remembered: remembered);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.database.setPreferences({updated.key: updated.encode()});
      if (!mounted) return;
      setState(() {
        entries = [
          for (final entry in entries)
            entry.key == updated.key ? updated : entry
        ]..sort((a, b) => a.due.compareTo(b.due));
        current = updated;
        stage = 0;
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Your review could not be saved. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove(MemoryProgress entry) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => SelahDialog(
                title: const Text('Remove from practice?'),
                content: const Text(
                    'Your bookmarks, notes, and highlights will be kept.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Remove'))
                ]));
    if (confirmed != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.database.removePreference(entry.key);
      if (mounted) {
        setState(() {
          entries.removeWhere((item) => item.key == entry.key);
          if (current?.key == entry.key) current = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => error = 'This verse could not be removed. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = current;
    return Scaffold(
        appBar: AppBar(title: const Text('Keep the Word close')),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(padding: const EdgeInsets.all(24), children: [
                  Text('Read. Remember. Return.',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontFamily: 'SourceSerif4')),
                  const SizedBox(height: 12),
                  Text(
                      'Practice in ${widget.bible.abbreviation}. Read slowly, hide some words, then try recalling the passage. Your self-check is private; there is no grade.'),
                  if (loading) const LinearProgressIndicator(),
                  if (error != null) ...[
                    Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                    if (entries.isEmpty)
                      TextButton(onPressed: load, child: const Text('Retry'))
                  ],
                  if (entry != null) ...[
                    const SizedBox(height: 24),
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      '${widget.bible.reference(entry.reference)} · ${widget.bible.abbreviation}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  const SizedBox(height: 20),
                                  Text(
                                      memoryPracticeText(
                                          widget.bible
                                              .verse(entry.reference)
                                              .text,
                                          stage),
                                      key: const ValueKey(
                                          'memory-practice-text'),
                                      style: const TextStyle(
                                          fontFamily: 'SourceSerif4',
                                          fontSize: 24,
                                          height: 1.7)),
                                  const SizedBox(height: 20),
                                  Wrap(spacing: 8, runSpacing: 8, children: [
                                    for (var i = 0; i < 4; i++)
                                      ChoiceChip(
                                          label: Text([
                                            'Read',
                                            'Hide some',
                                            'Hide more',
                                            'Recall'
                                          ][i]),
                                          selected: stage == i,
                                          onSelected: (_) =>
                                              setState(() => stage = i))
                                  ]),
                                  const SizedBox(height: 16),
                                  TextButton.icon(
                                      onPressed: () =>
                                          setState(() => stage = 0),
                                      icon:
                                          const Icon(Icons.visibility_outlined),
                                      label: const Text('Reveal passage')),
                                  const Divider(height: 32),
                                  if (entry.reviewedToday(DateTime.now()))
                                    Text(
                                        'Reviewed today. Return ${MaterialLocalizations.of(context).formatMediumDate(entry.due.toLocal())}, or keep practicing anytime.')
                                  else ...[
                                    const Text(
                                        'After checking the passage, how did it go?'),
                                    const SizedBox(height: 12),
                                    Wrap(spacing: 12, runSpacing: 8, children: [
                                      OutlinedButton(
                                          onPressed:
                                              busy ? null : () => review(false),
                                          child:
                                              const Text('Practice tomorrow')),
                                      FilledButton(
                                          onPressed:
                                              busy ? null : () => review(true),
                                          child: const Text('I remembered it'))
                                    ])
                                  ],
                                ]))),
                  ],
                  const SizedBox(height: 24),
                  Text('My practice verses',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  if (!loading && entries.isEmpty)
                    const Text(
                        'Tap a verse in the Bible and choose “Memorize passage” to add it here. Your practice list stays separate for each translation.'),
                  for (final item in entries)
                    Card(
                        child: ListTile(
                            selected: item.key == current?.key,
                            leading: const Icon(Icons.psychology_outlined),
                            title: Text(widget.bible.reference(item.reference)),
                            subtitle: Text(!item.due.isAfter(DateTime.now())
                                ? 'Ready to review'
                                : 'Review ${MaterialLocalizations.of(context).formatMediumDate(item.due.toLocal())}'),
                            onTap: busy
                                ? null
                                : () => setState(() {
                                      current = item;
                                      stage = 0;
                                    }),
                            trailing: IconButton(
                                tooltip: 'Remove from practice',
                                onPressed: busy ? null : () => remove(item),
                                icon: const Icon(Icons.close)))),
                  const SizedBox(height: 16),
                  const Text(
                      'Progress is saved on this device and included in backups. Reviews gradually return after 1, 3, 7, 14, then 30 days. You can practice whenever you like.'),
                ]))));
  }
}
