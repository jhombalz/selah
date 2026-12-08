import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/bible.dart';

class ReaderNotesPanel extends StatefulWidget {
  final Bible bible;
  final Map<String, String> notes, noteTranslations;
  final String currentChapter;
  final String? initialReference;
  final Future<bool> Function(String, String, String) onSave;
  final VoidCallback onClose;
  const ReaderNotesPanel(
      {super.key,
      required this.bible,
      required this.notes,
      required this.noteTranslations,
      required this.currentChapter,
      required this.initialReference,
      required this.onSave,
      required this.onClose});
  @override
  State<ReaderNotesPanel> createState() => ReaderNotesPanelState();
}

class ReaderNotesPanelState extends State<ReaderNotesPanel> {
  final editor = TextEditingController();
  String? reference;
  String translation = '', saved = '', query = '', status = '';
  bool chapterOnly = false, leaving = false;
  Timer? debounce;
  Future<bool> pending = Future.value(true);
  int selection = 0;
  @override
  void initState() {
    super.initState();
    load(widget.initialReference);
  }

  void load(String? ref) {
    reference = ref;
    translation =
        ref == null ? '' : widget.noteTranslations[ref] ?? widget.bible.id;
    saved = widget.notes[ref] ?? '';
    editor.text = saved;
    status = '';
  }

  @override
  void didUpdateWidget(covariant ReaderNotesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialReference != widget.initialReference) {
      unawaited(select(widget.initialReference));
    }
  }

  Future<void> select(String? ref) async {
    final generation = ++selection;
    setState(() => leaving = true);
    final ok = await flush();
    if (!mounted || generation != selection) return;
    setState(() {
      leaving = false;
      if (ok) load(ref);
    });
  }

  Future<bool> flush() {
    debounce?.cancel();
    final ref = reference, text = editor.text, source = translation;
    if (ref == null) return pending;
    pending = pending.then((_) async {
      if (text == saved) return true;
      if (mounted) setState(() => status = 'Saving…');
      bool ok = false;
      try {
        ok = await widget.onSave(ref, text, source);
      } catch (_) {
        ok = false;
      }
      if (mounted && reference == ref) {
        setState(() {
          if (ok) saved = text;
          status = ok
              ? 'Saved on this device'
              : 'Could not save. Your draft is still here. Try again.';
        });
      }
      return ok;
    });
    return pending;
  }

  @override
  void dispose() {
    debounce?.cancel();
    editor.dispose();
    super.dispose();
  }

  String label(String ref) {
    try {
      return widget.bible.reference(ref);
    } catch (_) {
      return ref;
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.notes.entries
        .where((e) =>
            (!chapterOnly || e.key.startsWith('${widget.currentChapter}.')) &&
            (query.isEmpty ||
                '${label(e.key)} ${e.value}'
                    .toLowerCase()
                    .contains(query.toLowerCase())))
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return SafeArea(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(children: [
            const Icon(Icons.note_alt_outlined),
            const SizedBox(width: 10),
            const Expanded(
                child: Text('Note',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
            IconButton(
                tooltip: 'Close notes',
                onPressed: leaving
                    ? null
                    : () async {
                        setState(() => leaving = true);
                        if (await flush()) {
                          if (mounted) widget.onClose();
                        } else if (mounted) {
                          setState(() => leaving = false);
                        }
                      },
                icon: const Icon(Icons.close))
          ])),
      const Divider(height: 1),
      Expanded(
          child: reference == null
              ? Column(children: [
                  Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                          decoration: const InputDecoration(
                              hintText: 'Search all my notes',
                              prefixIcon: Icon(Icons.search),
                              border: OutlineInputBorder()),
                          onChanged: (value) => setState(() => query = value))),
                  Wrap(spacing: 8, children: [
                    ChoiceChip(
                        label: Text('All notes (${widget.notes.length})'),
                        selected: !chapterOnly,
                        onSelected: (_) => setState(() => chapterOnly = false)),
                    ChoiceChip(
                        label: const Text('This chapter'),
                        selected: chapterOnly,
                        onSelected: (_) => setState(() => chapterOnly = true))
                  ]),
                  Expanded(
                      child: entries.isEmpty
                          ? const Center(
                              child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                      'No notes here yet. Tap a verse and choose Note to write your thoughts.')))
                          : ListView.builder(
                              itemCount: entries.length,
                              itemBuilder: (context, index) {
                                final e = entries[index];
                                return ListTile(
                                    leading: const Icon(
                                        Icons.sticky_note_2_outlined),
                                    title: Text(label(e.key)),
                                    subtitle: Text(e.value,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis),
                                    onTap: () => select(e.key));
                              })),
                ])
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                                onPressed: leaving ? null : () => select(null),
                                icon: const Icon(Icons.arrow_back),
                                label: const Text('All notes'))),
                        Text(label(reference!),
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 12),
                        Text(widget.bible.verse(reference!).text,
                            style: const TextStyle(
                                fontFamily: 'SourceSerif4', fontSize: 18)),
                        const SizedBox(height: 20),
                        TextField(
                            controller: editor,
                            readOnly: leaving,
                            minLines: 8,
                            maxLines: null,
                            decoration: const InputDecoration(
                                labelText: 'Your personal note',
                                hintText:
                                    'What stands out to you in this passage?',
                                alignLabelWithHint: true,
                                border: OutlineInputBorder()),
                            onChanged: (_) {
                              setState(() => status = 'Unsaved changes');
                              debounce?.cancel();
                              debounce = Timer(
                                  const Duration(milliseconds: 600), flush);
                            }),
                        const SizedBox(height: 8),
                        Text(status.isEmpty
                            ? 'Notes are saved on this device.'
                            : status),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                            onPressed: leaving ? null : flush,
                            icon: const Icon(Icons.check),
                            label: const Text('Save note')),
                      ]))),
    ]));
  }
}
