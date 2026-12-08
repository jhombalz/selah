import 'package:flutter/material.dart';

/// Shared note surfaces for the web sidebar and mobile editor.
class NoteScripturePreview extends StatefulWidget {
  final String reference, translation, text;
  const NoteScripturePreview(
      {super.key,
      required this.reference,
      required this.translation,
      required this.text});
  @override
  State<NoteScripturePreview> createState() => _NoteScripturePreviewState();
}

class _NoteScripturePreviewState extends State<NoteScripturePreview> {
  bool expanded = false;
  @override
  void didUpdateWidget(covariant NoteScripturePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference != widget.reference) expanded = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.outlineVariant.withValues(alpha: .5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.menu_book_rounded, size: 18, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
                child: Text(widget.reference,
                    style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15))),
            const SizedBox(width: 8),
            Text(widget.translation,
                style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600))
          ]),
          const SizedBox(height: 12),
          Text(widget.text,
              maxLines: expanded ? null : 4,
              overflow: expanded ? null : TextOverflow.ellipsis,
              style: TextStyle(
                  fontFamily: 'SourceSerif4',
                  fontSize: 17,
                  height: 1.65,
                  color: c.onSurface)),
          if (widget.text.length > 160)
            Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 40)),
                    onPressed: () => setState(() => expanded = !expanded),
                    icon: Icon(expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18),
                    label: Text(expanded ? 'Show less' : 'Read full passage',
                        style: const TextStyle(fontSize: 12)))),
        ]));
  }
}

class PersonalNoteInput extends StatelessWidget {
  final TextEditingController controller;
  final bool readOnly;
  final int minLines;
  final int? maxLines;
  final ValueChanged<String>? onChanged;
  const PersonalNoteInput(
      {super.key,
      required this.controller,
      this.readOnly = false,
      this.minLines = 6,
      this.maxLines,
      this.onChanged});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.edit_note_rounded, size: 20, color: c.primary),
        const SizedBox(width: 8),
        const Expanded(
            child: Text('Your personal note',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)))
      ]),
      const SizedBox(height: 10),
      TextField(
          controller: controller,
          readOnly: readOnly,
          minLines: minLines,
          maxLines: maxLines,
          onChanged: onChanged,
          textCapitalization: TextCapitalization.sentences,
          keyboardType: TextInputType.multiline,
          style: TextStyle(fontSize: 16, height: 1.7, color: c.onSurface),
          decoration: InputDecoration(
            hintText:
                'What stands out to you?\nWrite a thought, a prayer, or a small next step…',
            hintStyle: TextStyle(
                color: c.onSurfaceVariant.withValues(alpha: .75),
                fontSize: 15,
                height: 1.7),
            filled: true,
            fillColor: c.surfaceContainerLowest,
            contentPadding: const EdgeInsets.all(18),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: c.outlineVariant)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide:
                    BorderSide(color: c.outlineVariant.withValues(alpha: .7))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide(color: c.primary, width: 1.5)),
          )),
      const SizedBox(height: 10),
      ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final words = value.text.trim().isEmpty
                ? 0
                : value.text.trim().split(RegExp(r'\s+')).length;
            return Row(children: [
              Icon(Icons.lock_outline_rounded,
                  size: 13, color: c.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                  child: Text('Only on this device',
                      style:
                          TextStyle(fontSize: 11, color: c.onSurfaceVariant))),
              Text('$words ${words == 1 ? 'word' : 'words'}',
                  style: TextStyle(fontSize: 11, color: c.onSurfaceVariant))
            ]);
          }),
    ]);
  }
}

class NoteSaveStatus extends StatelessWidget {
  final String status;
  const NoteSaveStatus({super.key, required this.status});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final failed = status.startsWith('Could not');
    final saving = status.startsWith('Saving');
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(
          failed
              ? Icons.error_outline
              : saving
                  ? Icons.sync_rounded
                  : status.startsWith('Unsaved')
                      ? Icons.edit_outlined
                      : Icons.check_circle_outline_rounded,
          size: 16,
          color: failed ? c.error : c.primary),
      const SizedBox(width: 8),
      Expanded(
          child: Text(
              status.isEmpty
                  ? 'Ready when you are. Changes save automatically.'
                  : status,
              style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: failed ? c.error : c.onSurfaceVariant)))
    ]);
  }
}
