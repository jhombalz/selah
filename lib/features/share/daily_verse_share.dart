import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/bible.dart';
import '../../data/growth_entry.dart';
import '../growth/growth_share.dart';
import 'verse_media.dart';
import 'verse_playback.dart';

Future<void> previewDailyVerseShare(
    BuildContext context, Bible bible, String reference,
    {DateTime? date, Future<Bible> Function(String)? resolve}) async {
  if (resolve != null) {
    try {
      bible = await resolve(reference);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Could not load the selected translation. Please try again.')));
      }
      return;
    }
    if (!context.mounted) return;
  }
  final content = VerseMediaContent.fromBible(bible, reference);
  final text = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => DailyVerseShareSheet(
          content: content,
          dateLabel: MaterialLocalizations.of(context)
              .formatMediumDate(date ?? DateTime.now())));
  if (text == true && context.mounted) {
    await previewGrowthShare(
        context,
        bible,
        GrowthEntry.create(
            kind: 'session',
            title: 'Verse of the Day',
            translation: bible.id,
            reference: reference));
  }
}

class DailyVerseShareSheet extends StatefulWidget {
  final VerseMediaContent content;
  final String dateLabel;
  final VerseAudio? audio;
  final VersePlayback? playback;
  const DailyVerseShareSheet(
      {super.key,
      required this.content,
      required this.dateLabel,
      this.audio,
      this.playback});
  @override
  State<DailyVerseShareSheet> createState() => _DailyVerseShareSheetState();
}

class _DailyVerseShareSheetState extends State<DailyVerseShareSheet>
    with WidgetsBindingObserver {
  late final audio = widget.audio ?? VerseAudio();
  late final playback = widget.playback ?? createVersePlayback();
  late final image =
      renderVerseImage(widget.content, dateLabel: widget.dateLabel);
  String tab = 'image';
  bool busy = false;
  String? error;
  Uint8List? wave;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    playback.addListener(playbackChanged);
  }

  void playbackChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) playback.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    playback.removeListener(playbackChanged);
    playback.dispose();
    unawaited(audio.cancel().catchError((Object _) {}));
    super.dispose();
  }

  void message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
    }
  }

  Future<void> export(Uint8List bytes, String extension, String mime,
      {bool share = false}) async {
    setState(() => busy = true);
    try {
      final filename = '${widget.content.filename}.$extension';
      if (share) {
        final box = context.findRenderObject() as RenderBox?;
        await SharePlus.instance.share(ShareParams(
            files: [XFile.fromData(bytes, mimeType: mime, name: filename)],
            fileNameOverrides: [filename],
            text:
                '${widget.content.reference} · ${widget.content.translation}\n${widget.content.credit}',
            sharePositionOrigin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size));
      } else {
        final saved = await FilePicker.saveFile(
            fileName: filename,
            bytes: bytes,
            mimeType: mime,
            dialogTitle:
                extension == 'png' ? 'Save verse image' : 'Save verse audio');
        if (kIsWeb || saved != null) {
          message(kIsWeb ? 'Download started.' : 'Verse saved.');
        }
      }
    } catch (_) {
      message(share
          ? 'Sharing is unavailable here. Try Download instead.'
          : 'Could not save the verse. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> generate() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final generated = await audio.create(widget.content);
      if (mounted) setState(() => wave = generated);
    } catch (failure) {
      if (mounted) {
        setState(() => error = failure is PlatformException
            ? failure.message ?? 'The installed voice could not create audio.'
            : 'Could not create verse audio. Check the installed voice and try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
        top: false,
        child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .84,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                      child: Row(children: [
                        const Icon(Icons.ios_share_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('Share a little light',
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              Text(
                                  '${widget.content.reference} · ${widget.content.translation}',
                                  style: Theme.of(context).textTheme.bodySmall),
                            ])),
                        IconButton(
                            tooltip: 'Close verse sharing',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close)),
                      ])),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                                value: 'image',
                                icon: Icon(Icons.image_outlined),
                                label: Text('Image')),
                            ButtonSegment(
                                value: 'audio',
                                icon: Icon(Icons.headphones_outlined),
                                label: Text('Audio'))
                          ],
                          selected: {
                            tab
                          },
                          onSelectionChanged: busy
                              ? null
                              : (value) {
                                  if (value.first == 'image') playback.stop();
                                  setState(() => tab = value.first);
                                })),
                  const SizedBox(height: 12),
                  Expanded(
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: Column(children: [
                            if (tab == 'image')
                              FutureBuilder<Uint8List>(
                                  future: image,
                                  builder: (context, snapshot) {
                                    if (snapshot.hasError) {
                                      return const Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Text(
                                              'Could not create this image. You can still share the verse as text.'));
                                    }
                                    if (!snapshot.hasData) {
                                      return const Padding(
                                          padding: EdgeInsets.all(48),
                                          child: CircularProgressIndicator());
                                    }
                                    return Column(children: [
                                      InkWell(
                                          onTap: () => showDialog<void>(
                                              context: context,
                                              builder: (context) => Dialog(
                                                      child: Stack(children: [
                                                    InteractiveViewer(
                                                        minScale: .5,
                                                        maxScale: 5,
                                                        child: Image.memory(
                                                            snapshot.data!,
                                                            fit: BoxFit
                                                                .contain)),
                                                    Positioned(
                                                        right: 4,
                                                        top: 4,
                                                        child: IconButton(
                                                            tooltip:
                                                                'Close image',
                                                            onPressed: () =>
                                                                Navigator.pop(
                                                                    context),
                                                            icon: const Icon(
                                                                Icons.close)))
                                                  ]))),
                                          child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              child: Image.memory(
                                                  snapshot.data!,
                                                  semanticLabel:
                                                      'Verse image: ${widget.content.reference}',
                                                  fit: BoxFit.contain))),
                                      const SizedBox(height: 8),
                                      const Text('Tap the image to enlarge.',
                                          style: TextStyle(fontSize: 12)),
                                      const SizedBox(height: 12),
                                      Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            FilledButton.icon(
                                                onPressed: busy
                                                    ? null
                                                    : () => export(
                                                        snapshot.data!,
                                                        'png',
                                                        'image/png'),
                                                icon: const Icon(
                                                    Icons.download_outlined),
                                                label:
                                                    const Text('Download PNG')),
                                            OutlinedButton.icon(
                                                onPressed: busy
                                                    ? null
                                                    : () => export(
                                                        snapshot.data!,
                                                        'png',
                                                        'image/png',
                                                        share: true),
                                                icon:
                                                    const Icon(Icons.ios_share),
                                                label:
                                                    const Text('Share image')),
                                          ]),
                                    ]);
                                  })
                            else ...[
                              Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                      color: colors.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(20)),
                                  child: Column(children: [
                                    Icon(Icons.graphic_eq,
                                        size: 48, color: colors.primary),
                                    const SizedBox(height: 16),
                                    Text('Just today’s verse',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 8),
                                    Text(widget.content.text,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                            fontFamily: 'SourceSerif4',
                                            fontSize: 19,
                                            height: 1.5)),
                                    const SizedBox(height: 16),
                                    const Text(
                                        'Generated narration\nOnly this passage is spoken; no chapter recording is downloaded.',
                                        textAlign: TextAlign.center),
                                    const SizedBox(height: 12),
                                    if (playback.supported) ...[
                                      Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            FilledButton.icon(
                                                onPressed: () {
                                                  if (playback.playing) {
                                                    playback.pause();
                                                  } else if (playback.paused) {
                                                    playback.resume();
                                                  } else {
                                                    playback.play(
                                                        widget.content.text,
                                                        widget.content
                                                            .speechLanguage);
                                                  }
                                                },
                                                icon: Icon(playback.playing
                                                    ? Icons.pause_rounded
                                                    : Icons.play_arrow_rounded),
                                                label: Text(playback.playing
                                                    ? 'Pause'
                                                    : playback.paused
                                                        ? 'Resume'
                                                        : 'Play verse')),
                                            if (playback.playing ||
                                                playback.paused)
                                              OutlinedButton.icon(
                                                  onPressed: playback.stop,
                                                  icon: const Icon(
                                                      Icons.stop_rounded),
                                                  label: const Text('Stop')),
                                          ]),
                                      const SizedBox(height: 8),
                                      const Text(
                                          'Browser voice · Availability and pronunciation depend on your installed voices.',
                                          textAlign: TextAlign.center),
                                      if (widget.content.usesFilipinoForCebuano)
                                        const Text(
                                            'A Filipino voice is used for Cebuano words; pronunciation may differ.',
                                            textAlign: TextAlign.center),
                                      if (playback.error != null)
                                        Text(playback.error!,
                                            style:
                                                TextStyle(color: colors.error),
                                            textAlign: TextAlign.center),
                                      const SizedBox(height: 16),
                                    ],
                                    if (!audio.supported)
                                      const Text(
                                          'Audio file creation is available in SELAH for Android. This browser cannot export device speech as an audio file.',
                                          textAlign: TextAlign.center)
                                    else ...[
                                      const Text(
                                          'Uses an installed device voice. Some voices need an internet connection.',
                                          textAlign: TextAlign.center),
                                      if (widget.content.usesFilipinoForCebuano)
                                        const Padding(
                                            padding: EdgeInsets.only(top: 8),
                                            child: Text(
                                                'Uses a Filipino voice for Cebuano words; pronunciation may differ.',
                                                textAlign: TextAlign.center)),
                                      const SizedBox(height: 16),
                                      if (wave == null)
                                        FilledButton.icon(
                                            onPressed: busy ? null : generate,
                                            icon: const Icon(
                                                Icons.record_voice_over),
                                            label: Text(busy
                                                ? 'Creating audio…'
                                                : 'Create verse audio'))
                                      else
                                        Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            alignment: WrapAlignment.center,
                                            children: [
                                              FilledButton.icon(
                                                  onPressed: busy
                                                      ? null
                                                      : () => export(wave!,
                                                          'wav', 'audio/wav'),
                                                  icon: const Icon(
                                                      Icons.download_outlined),
                                                  label: const Text(
                                                      'Download audio')),
                                              OutlinedButton.icon(
                                                  onPressed: busy
                                                      ? null
                                                      : () => export(wave!,
                                                          'wav', 'audio/wav',
                                                          share: true),
                                                  icon: const Icon(
                                                      Icons.ios_share),
                                                  label: const Text(
                                                      'Share audio')),
                                            ]),
                                    ],
                                    if (error != null)
                                      Padding(
                                          padding:
                                              const EdgeInsets.only(top: 12),
                                          child: Text(error!,
                                              style: TextStyle(
                                                  color: colors.error),
                                              textAlign: TextAlign.center)),
                                  ])),
                            ],
                            const SizedBox(height: 16),
                            ExpansionTile(
                                title: const Text('Translation details'),
                                leading: const Icon(Icons.info_outline),
                                childrenPadding: const EdgeInsets.all(16),
                                children: [
                                  SelectableText(widget.content.details.isEmpty
                                      ? widget.content.credit
                                      : widget.content.details)
                                ]),
                          ]))),
                  const Divider(height: 1),
                  Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(children: [
                        const Icon(Icons.verified_user_outlined, size: 18),
                        const SizedBox(width: 8),
                        const Expanded(
                            child: Text(
                                'Verse only. No journal entries are included.',
                                style: TextStyle(fontSize: 12))),
                        TextButton(
                            onPressed: busy
                                ? null
                                : () => Navigator.pop(context, true),
                            child: const Text('Share text')),
                      ])),
                ])));
  }
}
