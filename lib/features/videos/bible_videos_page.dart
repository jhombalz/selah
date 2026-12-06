import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../../data/bible_video.dart';
import '../../data/user_database.dart';

class BibleVideosPage extends StatefulWidget {
  final UserDatabase database;
  final String? reference, referenceLabel;
  final String initialLanguage;
  final void Function(BibleVideo) onRead, onReflect;
  const BibleVideosPage(
      {super.key,
      required this.database,
      required this.onRead,
      required this.onReflect,
      this.reference,
      this.referenceLabel,
      this.initialLanguage = 'English'});
  @override
  State<BibleVideosPage> createState() => _BibleVideosPageState();
}

class _BibleVideosPageState extends State<BibleVideosPage>
    with WidgetsBindingObserver {
  final pages = PageController();
  String language = 'English';
  final saved = <String>{};
  bool savedOnly = false, ready = false, saving = false;
  bool showAll = false;
  int index = 0;
  int visibleCount = 10;
  double overscroll = 0;
  bool turningPage = false;
  YoutubePlayerController? player;
  List<BibleVideo> get availableVideos {
    final list = bibleVideos
        .where((v) =>
            v.language == language && (!savedOnly || saved.contains(v.id)))
        .toList();
    final ranked = rankBibleVideos(list, widget.reference);
    final related = ranked
        .where((video) => video.match(widget.reference) != VideoMatch.general)
        .toList();
    if (widget.reference != null && !showAll && related.isNotEmpty) {
      return related;
    }
    return ranked;
  }

  List<BibleVideo> get videos => availableVideos.take(visibleCount).toList();

  void loadMore() {
    if (visibleCount >= availableVideos.length) return;
    setState(() {
      stop();
      visibleCount += 10;
    });
  }

  @override
  void initState() {
    super.initState();
    language = ['English', 'Tagalog'].contains(widget.initialLanguage)
        ? widget.initialLanguage
        : 'English';
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.database.load();
      if (!mounted) return;
      setState(() {
        saved.addAll(bibleVideos
            .where((v) => data.preferences[v.saveKey] == 'true')
            .map((v) => v.id));
        ready = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() => ready = true);
        message('Saved videos could not be loaded.');
      }
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  void stop() {
    final previous = player;
    player = null;
    if (previous != null) unawaited(previous.close());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && player != null) {
      unawaited(player!.pauseVideo());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop();
    pages.dispose();
    super.dispose();
  }

  void reset(VoidCallback change) {
    stop();
    setState(() {
      change();
      index = 0;
      visibleCount = 10;
    });
    if (pages.hasClients) pages.jumpToPage(0);
  }

  Future<void> saveVideo(BibleVideo video) async {
    setState(() => saving = true);
    try {
      final removing = saved.contains(video.id);
      if (removing) {
        await widget.database.removePreference(video.saveKey);
      } else {
        await widget.database.setPreferences({video.saveKey: 'true'});
      }
      if (!mounted) return;
      void updateSaved() {
        removing ? saved.remove(video.id) : saved.add(video.id);
      }

      if (savedOnly) {
        reset(updateSaved);
      } else {
        setState(updateSaved);
      }
    } catch (_) {
      if (mounted) message('Could not save this video. Please try again.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> external(String url) async {
    if (player != null) await player!.pauseVideo();
    try {
      if (!await launchUrl(Uri.parse(url),
              mode: LaunchMode.externalApplication) &&
          mounted) {
        message('Could not open this link.');
      }
    } catch (_) {
      if (mounted) message('Could not open this link.');
    }
  }

  void move(int delta) {
    if (turningPage || index + delta < 0 || index + delta > videos.length) {
      return;
    }
    turningPage = true;
    setState(stop);
    pages
        .animateToPage(index + delta,
            duration: const Duration(milliseconds: 280), curve: Curves.easeOut)
        .whenComplete(() => turningPage = false);
  }

  @override
  Widget build(BuildContext context) {
    final items = videos;
    return Scaffold(
      appBar: AppBar(title: const Text('Discover'), actions: [
        DropdownButton<String>(
            value: language,
            underline: const SizedBox.shrink(),
            items: ['English', 'Tagalog']
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (s) {
              if (s != null) reset(() => language = s);
            }),
        IconButton(
            tooltip: savedOnly ? 'Show all videos' : 'Saved videos',
            onPressed: () => reset(() => savedOnly = !savedOnly),
            icon: Icon(savedOnly ? Icons.bookmark : Icons.bookmark_border)),
      ]),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? const Center(
                  child: Text('No saved videos in this language yet.'))
              : Column(children: [
                  if (widget.reference != null)
                    Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Column(children: [
                          Text(
                              'For ${widget.referenceLabel ?? widget.reference}',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(
                              matchSummary(items.first.match(widget.reference)),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall),
                          if (items.any((video) =>
                              video.match(widget.reference) !=
                              VideoMatch.general))
                            TextButton(
                                onPressed: () =>
                                    reset(() => showAll = !showAll),
                                child: Text(showAll
                                    ? 'Show related videos'
                                    : 'Browse all videos')),
                        ])),
                  Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                          'BibleProject · Internet required · Swipe up to explore',
                          style: Theme.of(context).textTheme.bodySmall)),
                  Expanded(
                      child: NotificationListener<ScrollStartNotification>(
                          onNotification: (notification) {
                            overscroll = 0;
                            if (player != null) unawaited(player!.pauseVideo());
                            return false;
                          },
                          child: PageView.builder(
                            controller: pages,
                            scrollDirection: Axis.vertical,
                            itemCount: items.length + 1,
                            onPageChanged: (value) => setState(() {
                              stop();
                              index = value;
                            }),
                            itemBuilder: (context, i) => i == items.length
                                ? Center(
                                    child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(24),
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.spa_outlined,
                                                  size: 48),
                                              const SizedBox(height: 16),
                                              const Text('Pause and reflect.'),
                                              const SizedBox(height: 8),
                                              const Text(
                                                  'What will you carry into your day?'),
                                              const SizedBox(height: 20),
                                              if (items.length <
                                                  availableVideos.length)
                                                FilledButton.icon(
                                                  onPressed: loadMore,
                                                  icon: const Icon(
                                                      Icons.add_rounded),
                                                  label: const Text(
                                                      'Load more videos'),
                                                )
                                              else
                                                const Text(
                                                    'You have reached the end of this collection.'),
                                              TextButton(
                                                  onPressed: () => reset(() {}),
                                                  child: const Text(
                                                      'Back to the beginning')),
                                            ])))
                                : Center(
                                    child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 820),
                                        child: NotificationListener<
                                                OverscrollNotification>(
                                            onNotification: (notification) {
                                              if (notification.dragDetails ==
                                                  null) {
                                                return false;
                                              }
                                              overscroll +=
                                                  notification.overscroll;
                                              if (overscroll.abs() > 48) {
                                                move(overscroll > 0 ? 1 : -1);
                                                overscroll = 0;
                                              }
                                              return false;
                                            },
                                            child: SingleChildScrollView(
                                                physics:
                                                    const ClampingScrollPhysics(),
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        20, 8, 20, 24),
                                                child:
                                                    videoCard(items[i], i))))),
                          ))),
                  SafeArea(
                      top: false,
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                                tooltip: 'Previous video',
                                onPressed: index > 0 ? () => move(-1) : null,
                                icon: const Icon(Icons.keyboard_arrow_up)),
                            Text(index == items.length
                                ? 'Collection complete'
                                : '${index + 1} / ${items.length}'),
                            IconButton(
                                tooltip: 'Next video',
                                onPressed:
                                    index < items.length ? () => move(1) : null,
                                icon: const Icon(Icons.keyboard_arrow_down)),
                          ])),
                ]),
    );
  }

  Widget videoCard(BibleVideo video, int i) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(video.title, style: Theme.of(context).textTheme.headlineSmall),
        if (widget.reference != null) ...[
          const SizedBox(height: 8),
          Text(matchLabel(video.match(widget.reference)),
              style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: player != null && i == index
              ? YoutubePlayer(controller: player!, aspectRatio: 16 / 9)
              : AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ColoredBox(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: Center(
                          child: FilledButton.icon(
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('Watch video'),
                              onPressed: () => setState(() {
                                    stop();
                                    player =
                                        YoutubePlayerController.fromVideoId(
                                            videoId: video.id,
                                            autoPlay: true,
                                            params: const YoutubePlayerParams(
                                                showControls: true,
                                                showFullscreenButton: true));
                                  }))))),
        ),
        const SizedBox(height: 12),
        const Text(
            'BibleProject is the author and owner of this content. To find more BibleProject resources, visit bibleproject.com.',
            style: TextStyle(fontSize: 12)),
        Wrap(spacing: 8, children: [
          TextButton(
              onPressed: () => external('https://bibleproject.com/'),
              child: const Text('BibleProject')),
          TextButton(
              onPressed: () => external(video.url),
              child: const Text('Open on YouTube')),
        ]),
        const Text('A moment to reflect',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        const Text(
            'What does this help you notice about God? Read the passage and write a response in your own words.'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              onPressed: () {
                stop();
                widget.onRead(video);
              },
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Read passage')),
          OutlinedButton.icon(
              onPressed: saving ? null : () => saveVideo(video),
              icon: Icon(saved.contains(video.id)
                  ? Icons.bookmark
                  : Icons.bookmark_border),
              label: Text(saved.contains(video.id) ? 'Saved' : 'Save')),
          OutlinedButton.icon(
              onPressed: () {
                setState(stop);
                widget.onReflect(video);
              },
              icon: const Icon(Icons.edit_note),
              label: const Text('Reflect')),
        ]),
      ]);

  String matchLabel(VideoMatch match) => switch (match) {
        VideoMatch.passage => 'Covers your selected passage',
        VideoMatch.chapter => 'Covers your selected chapter',
        VideoMatch.book =>
          VideoSelection.tryParse(widget.reference)?.chapter == null
              ? 'About your selected book'
              : 'Related to your selected book',
        VideoMatch.general =>
          'General collection · not matched to this selection',
      };

  String matchSummary(VideoMatch match) => switch (match) {
        VideoMatch.passage => 'Videos covering this passage appear first.',
        VideoMatch.chapter =>
          'Videos covering this chapter appear first. They may discuss a broader passage.',
        VideoMatch.book => VideoSelection.tryParse(widget.reference)?.chapter ==
                null
            ? 'Videos about this book.'
            : 'No closer match for this selection. Showing videos about the book.',
        VideoMatch.general =>
          'No matching video in this language yet. Browse the general collection instead.',
      };
}
