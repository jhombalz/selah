import 'package:flutter/material.dart';

class VerseActionsPanel extends StatelessWidget {
  final String reference, translation, preview;
  final List<Widget> actions;
  final Color? highlight;
  final Future<void> Function(Color?) onHighlight;
  const VerseActionsPanel(
      {super.key,
      required this.reference,
      required this.translation,
      required this.preview,
      required this.actions,
      required this.onHighlight,
      this.highlight});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
        top: false,
        child: Padding(
            key: const ValueKey('verse-actions-panel'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    if (MediaQuery.sizeOf(context).width >= 400) ...[
                      Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(14)),
                          child: Icon(Icons.menu_book_outlined,
                              color: colors.onPrimaryContainer, size: 22)),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('$reference · $translation',
                              style: Theme.of(context).textTheme.titleMedium),
                          Text('Passage actions',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant))
                        ])),
                    IconButton(
                        tooltip: 'Close passage actions',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded))
                  ]),
                  const SizedBox(height: 12),
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                          color: colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16)),
                      child: Text(preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontFamily: 'SourceSerif4',
                              fontSize: 18,
                              height: 1.5))),
                  const SizedBox(height: 8),
                  Flexible(
                      child: SingleChildScrollView(
                          child: ListTileTheme(
                              data: ListTileThemeData(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 2),
                                  minLeadingWidth: 24,
                                  iconColor: colors.primary,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14))),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: actions)))),
                  const Divider(height: 20),
                  Row(children: [
                    Icon(Icons.format_color_fill_outlined,
                        size: 18, color: colors.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Text('Highlight',
                        style: Theme.of(context).textTheme.labelLarge)
                  ]),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final option in [
                      (Colors.amber, 'Gold'),
                      (Colors.green, 'Green'),
                      (Colors.blue, 'Blue'),
                      (Colors.pink, 'Pink')
                    ])
                      IconButton(
                          tooltip: '${option.$2} highlight',
                          style: IconButton.styleFrom(
                              backgroundColor: option.$1.withAlpha(50),
                              side: BorderSide(
                                  color: highlight?.toARGB32() ==
                                          option.$1.toARGB32()
                                      ? colors.onSurface
                                      : colors.outlineVariant),
                              shape: const CircleBorder(),
                              minimumSize: const Size(44, 44)),
                          onPressed: () => onHighlight(option.$1),
                          icon: Icon(
                              highlight?.toARGB32() == option.$1.toARGB32()
                                  ? Icons.check_rounded
                                  : Icons.circle,
                              size: 20,
                              color:
                                  highlight?.toARGB32() == option.$1.toARGB32()
                                      ? colors.onSurface
                                      : option.$1)),
                    IconButton(
                        tooltip: 'Remove highlight',
                        onPressed: () => onHighlight(null),
                        style: IconButton.styleFrom(
                            minimumSize: const Size(44, 44)),
                        icon: const Icon(Icons.format_color_reset)),
                  ]),
                ])));
  }
}
