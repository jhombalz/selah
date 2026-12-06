import 'package:flutter/material.dart';
import '../../data/bible_video.dart';
import '../../data/user_database.dart';
import '../../data/video_search.dart';
import 'bible_videos_page.dart';

class OnlineBibleVideosPage extends StatefulWidget {
  final UserDatabase database;
  final VideoSearchRepository repository;
  final String? reference, referenceLabel;
  final String initialLanguage;
  final void Function(BibleVideo) onRead, onReflect;
  const OnlineBibleVideosPage(
      {super.key,
      required this.database,
      required this.repository,
      required this.onRead,
      required this.onReflect,
      this.reference,
      this.referenceLabel,
      this.initialLanguage = 'English'});
  @override
  State<OnlineBibleVideosPage> createState() => _OnlineBibleVideosPageState();
}

class _OnlineBibleVideosPageState extends State<OnlineBibleVideosPage> {
  late String language = widget.initialLanguage;
  List<BibleVideo> videos = [];
  String? cursor, error;
  bool loading = true, curated = false, all = false;
  int generation = 0, contextVersion = 0;
  @override
  void initState() {
    super.initState();
    search();
  }

  Future<void> search({bool more = false}) async {
    if (more && (loading || cursor == null)) return;
    final ticket = ++generation;
    setState(() {
      loading = true;
      error = null;
      if (!more) {
        videos = [];
        cursor = null;
        contextVersion++;
      }
    });
    try {
      final page = await widget.repository.search(
          reference: all ? null : widget.reference,
          language: language,
          cursor: more ? cursor : null);
      if (!mounted || ticket != generation || curated) return;
      setState(() {
        final ids = videos.map((video) => video.id).toSet();
        videos = [
          ...videos,
          ...page.videos.where((video) => ids.add(video.id))
        ];
        cursor = page.nextCursor;
        loading = false;
      });
    } catch (failure) {
      if (!mounted || ticket != generation || curated) return;
      setState(() {
        loading = false;
        error = failure is VideoSearchException
            ? failure.message
            : 'Video search could not be completed.';
      });
    }
  }

  void changeSource(bool useCurated) {
    generation++;
    setState(() {
      curated = useCurated;
      if (curated) {
        loading = false;
        cursor = null;
        error = null;
      }
      contextVersion++;
    });
    if (!curated) search();
  }

  void changeLanguage(String value) {
    setState(() {
      language = value;
      contextVersion++;
    });
    if (!curated) search();
  }

  @override
  void dispose() {
    generation++;
    widget.repository.close();
    super.dispose();
  }

  Widget controls() => Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Column(children: [
        Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              ChoiceChip(
                  label: const Text('YouTube search'),
                  selected: !curated,
                  onSelected: (_) {
                    if (curated) changeSource(false);
                  }),
              ChoiceChip(
                  label: const Text('BibleProject collection'),
                  selected: curated,
                  onSelected: (_) {
                    if (!curated) changeSource(true);
                  }),
              if (!curated && widget.reference != null)
                TextButton(
                    onPressed: () {
                      setState(() => all = !all);
                      search();
                    },
                    child: Text(
                        all ? 'For selected passage' : 'Browse all videos')),
            ]),
        if (!curated)
          const Text(
              'Established channels · Different Christian traditions · Read the passage in context.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11)),
        if (!curated && error != null)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error!, textAlign: TextAlign.center)),
      ]));

  @override
  Widget build(BuildContext context) {
    if (!curated && videos.isEmpty) {
      return Scaffold(
          appBar: AppBar(title: const Text('Discover'), actions: [
            DropdownButton<String>(
                value: language,
                items: ['English', 'Tagalog']
                    .map((value) =>
                        DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) changeLanguage(value);
                }),
            const SizedBox(width: 12),
          ]),
          body: Column(children: [
            controls(),
            Expanded(
                child: Center(
                    child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (loading)
                  const CircularProgressIndicator()
                else
                  const Icon(Icons.video_library_outlined, size: 48),
                const SizedBox(height: 20),
                Text(
                    loading
                        ? 'Searching Bible teaching videos…'
                        : error == null
                            ? 'No matching videos from the selected channels yet.'
                            : 'Online search is unavailable.',
                    textAlign: TextAlign.center),
                if (widget.referenceLabel != null && !all)
                  Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(widget.referenceLabel!)),
                const SizedBox(height: 16),
                if (!loading)
                  FilledButton(
                      onPressed: () => search(more: cursor != null),
                      child: Text(
                          cursor == null ? 'Try again' : 'Load more videos')),
                TextButton(
                    onPressed: () => changeSource(true),
                    child: const Text('Browse BibleProject instead')),
              ]),
            )))
          ]));
    }
    return BibleVideosPage(
        key: ValueKey('$contextVersion:$curated'),
        database: widget.database,
        initialLanguage: language,
        reference: curated || !all ? widget.reference : null,
        referenceLabel: curated || !all ? widget.referenceLabel : null,
        catalog: curated ? null : videos,
        extraHeader: controls(),
        onLanguageChanged: changeLanguage,
        onLoadMore: () => search(more: true),
        hasMore: !curated && cursor != null,
        loadingMore: !curated && loading,
        onRead: widget.onRead,
        onReflect: widget.onReflect);
  }
}
