import 'note_editor_widgets.dart';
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
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
        decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
                left: BorderSide(
                    color: colors.outlineVariant.withValues(alpha: .6)))),
        child: SafeArea(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
                  child: Row(children: [
                    Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(14)),
                        child: Icon(Icons.edit_note_rounded,
                            color: colors.onPrimaryContainer, size: 23)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Text('Note',
                              style: TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text('A little space to reflect',
                              style: TextStyle(
                                  fontSize: 11, color: colors.onSurfaceVariant))
                        ])),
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
                        icon: const Icon(Icons.close_rounded, size: 20)),
                  ])),
              Divider(
                  height: 1,
                  color: colors.outlineVariant.withValues(alpha: .6)),
              Expanded(
                  child: reference == null
                      ? Column(children: [
                          Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 20, 20, 12),
                              child: TextField(
                                  decoration: InputDecoration(
                                      hintText: 'Search all my notes',
                                      prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          size: 20),
                                      filled: true,
                                      fillColor: colors.surfaceContainerLow,
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide.none),
                                      enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide.none),
                                      focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                              color: colors.primary))),
                                  onChanged: (value) =>
                                      setState(() => query = value))),
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Wrap(spacing: 8, runSpacing: 8, children: [
                                ChoiceChip(
                                    label: Text(
                                        'All notes (${widget.notes.length})'),
                                    selected: !chapterOnly,
                                    onSelected: (_) =>
                                        setState(() => chapterOnly = false)),
                                ChoiceChip(
                                    label: const Text('This chapter'),
                                    selected: chapterOnly,
                                    onSelected: (_) =>
                                        setState(() => chapterOnly = true)),
                              ])),
                          const SizedBox(height: 12),
                          Expanded(
                              child: entries.isEmpty
                                  ? Center(
                                      child: Padding(
                                          padding: const EdgeInsets.all(28),
                                          child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.note_add_outlined,
                                                    size: 36,
                                                    color: colors.primary),
                                                const SizedBox(height: 14),
                                                const Text(
                                                    'Room for a new thought',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600)),
                                                const SizedBox(height: 8),
                                                Text(
                                                    'No notes here yet. Tap a verse and choose Note to write your thoughts.',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                        color: colors
                                                            .onSurfaceVariant,
                                                        height: 1.6))
                                              ])))
                                  : ListView.separated(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 20),
                                      itemCount: entries.length,
                                      separatorBuilder: (_, index) =>
                                          const SizedBox(height: 8),
                                      itemBuilder: (context, index) {
                                        final e = entries[index];
                                        return Material(
                                            color: colors.surfaceContainerLow,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            child: ListTile(
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            18)),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 8),
                                                title: Text(label(e.key),
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 14)),
                                                subtitle: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: 6),
                                                    child: Text(e.value,
                                                        maxLines: 3,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(height: 1.5, fontSize: 13, color: colors.onSurfaceVariant))),
                                                trailing: Icon(Icons.chevron_right_rounded, size: 18, color: colors.onSurfaceVariant),
                                                onTap: () => select(e.key)));
                                      })),
                        ])
                      : SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(20, 12, 20,
                              24 + MediaQuery.viewInsetsOf(context).bottom),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                        onPressed:
                                            leaving ? null : () => select(null),
                                        icon: const Icon(
                                            Icons.arrow_back_rounded,
                                            size: 17),
                                        label: const Text('All notes'),
                                        style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero))),
                                const SizedBox(height: 8),
                                NoteScripturePreview(
                                    reference: label(reference!),
                                    translation: widget.bible.abbreviation,
                                    text: widget.bible.verse(reference!).text),
                                const SizedBox(height: 24),
                                PersonalNoteInput(
                                    controller: editor,
                                    readOnly: leaving,
                                    onChanged: (_) {
                                      setState(
                                          () => status = 'Unsaved changes');
                                      debounce?.cancel();
                                      debounce = Timer(
                                          const Duration(milliseconds: 600),
                                          flush);
                                    }),
                                const SizedBox(height: 20),
                                NoteSaveStatus(status: status),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                        minimumSize: const Size.fromHeight(48),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16))),
                                    onPressed: leaving ? null : flush,
                                    icon: const Icon(Icons.check_rounded,
                                        size: 18),
                                    label: const Text('Save note')),
                              ]))),
            ])));
  }
}
