import 'features/plans/reading_plans_card.dart';
import 'features/web/web_app_controller.dart';
import 'features/web/web_app_actions.dart';
import 'features/reader/reader_notes_panel.dart';
import 'features/common/selah_dialog.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'features/audio/bible_media_handler.dart';
import 'package:flutter/foundation.dart'
    show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'data/bible.dart';
import 'features/reader/reader_toolbar.dart';
import 'features/reader/chapter_navigation.dart';
import 'features/reader/reader_preferences_sheet.dart';
import 'features/reader/passage_paragraph.dart';
import 'data/user_database.dart';
import 'data/bible_search.dart';
import 'features/search/search_page.dart';
import 'features/reader/passage_picker.dart';
import 'features/reader/verse_actions_panel.dart';
import 'features/reader/reader_scroll_intent.dart';
import 'features/reader/chapter_completion_card.dart';
import 'features/branding/selah_brand.dart';
import 'data/translations.dart';
import 'data/repository_translation.dart';
import 'features/translations/translations_page.dart';
import 'data/scripture_range.dart';
import 'features/reader/passage_selection_layer.dart';
import 'data/user_backup.dart';
import 'features/backup/backup_page.dart';
import 'features/audio/chapter_audio.dart';
import 'features/audio/audio_play_button.dart';
import 'features/home/daily_verse_card.dart';
import 'data/daily_verse.dart';
import 'data/growth_entry.dart';
import 'features/growth/growth_page.dart';
import 'features/memory/memory_page.dart';
import 'features/assessment/assessment_page.dart';
import 'features/study/study_notes_sheet.dart';
import 'features/assessment/assessment_controller.dart';
import 'features/growth/growth_share.dart';
import 'features/focus/focus_controller.dart';
import 'features/focus/focus_page.dart';
import 'features/videos/online_bible_videos_page.dart';
import 'data/video_search.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BibleMediaHandler.initialize();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Source Serif 4'],
        await rootBundle.loadString('assets/fonts/source-serif-4/OFL.txt'));
  });
  runApp(const SelahApp());
}

class SelahApp extends StatefulWidget {
  final WebAppController? webController;
  final Bible? initialBible;
  final UserDatabase? database;
  final UserData? initialData;
  final ChapterAudioController? audioController;
  final BibleMediaHandler? mediaHandler;
  const SelahApp(
      {super.key,
      this.webController,
      this.initialBible,
      this.database,
      this.initialData,
      this.audioController,
      this.mediaHandler});

  @override
  State<SelahApp> createState() => _SelahAppState();
}

class _SelahAppState extends State<SelahApp> {
  late final webController = widget.webController ?? createWebAppController();
  final notePanelKey = GlobalKey<ReaderNotesPanelState>();
  bool notePanelOpen = false;
  String? noteReference;
  void webChanged() {
    if (mounted) {
      setState(() {
        if (page == 1) readerControlsVisible = !webController.fullscreen;
      });
    }
  }

  Future<void> toggleNotes() async {
    if (notePanelOpen &&
        !(await (notePanelKey.currentState?.flush() ?? Future.value(true)))) {
      return;
    }
    if (mounted) {
      setState(() {
        notePanelOpen = !notePanelOpen;
        noteReference = null;
      });
    }
  }

  Future<bool> savePanelNote(
      String reference, String text, String translation) async {
    await save(
        () => database.setNote(
            reference, text.trim().isEmpty ? null : text.trim(),
            sourceTranslation: translation), () {
      if (text.trim().isEmpty) {
        notes.remove(reference);
        noteTranslations.remove(reference);
      } else {
        notes[reference] = text.trim();
        noteTranslations.putIfAbsent(reference, () => translation);
      }
    });
    return saveError == null;
  }

  bool dark = false;
  bool readerControlsVisible = true;
  final readerScrollIntent = ReaderScrollIntent();
  bool readerUserScrolling = false;
  bool readerRevealAtTopOnly = false;
  late final AssessmentController assessments;
  bool assessmentPageOpen = false;
  Route<void>? assessmentRoute;
  bool savingCompletion = false;
  double fontSize = 21;
  int page = 0;
  final saved = <String>{};
  final highlights = <String, Color>{};
  final notes = <String, String>{};
  Bible? bible;
  Bible? bundledBible;
  final noteTranslations = <String, String>{};
  final verseAnchors = <String, GlobalKey>{};
  String? selectedPassage;
  late final chapterAudio = widget.audioController ?? ChapterAudioController();
  late final mediaHandler = widget.mediaHandler ?? BibleMediaHandler.instance;
  bool followAudio = true;
  bool paragraphs = false;
  bool redLetters = true;
  final paragraphGeometry = ParagraphGeometry();
  bool audioFollowSuspended = false;
  bool audioScrollAnimating = false;
  int audioScrollGeneration = 0;
  String? audioFollowScope;
  ChapterAudioStatus lastAudioStatus = ChapterAudioStatus.idle;
  DateTime? lastAudioPositionSave;
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  String? lastAudioError;
  final focus = FocusController();
  late final focusRoutes = FocusRouteObserver(scheduleFocusSync);
  bool focusSyncScheduled = false;
  Bible get selectedBible => bible!;

  bool focusAvailable = false, focusEnabled = false;
  String? pendingFocusAction;
  GrowthEntry? activeGrowthSession;

  void focusChanged() {
    if (!mounted) return;
    if (focusAvailable != focus.available ||
        focusEnabled != focus.status.enabled) {
      setState(() {
        focusAvailable = focus.available;
        focusEnabled = focus.status.enabled;
      });
    }
  }

  void scheduleFocusSync() {
    if (focusSyncScheduled || !mounted) return;
    focusSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusSyncScheduled = false;
      if (!mounted) return;
      final action = pendingFocusAction;
      if (action != null && bible != null) {
        pendingFocusAction = null;
        if (action != 'assessment') {
          navigatorKey.currentState?.popUntil((route) => route.isFirst);
        }
        if (action == 'read') {
          openChapter(bookIndex, chapterIndex, offset: resumeOffset);
        } else if (action == 'settings') {
          openFocusPage();
        } else if (action == 'journey') {
          openGrowthPage();
        } else if (action == 'assessment') {
          unawaited(openAssessments(resume: true));
        }
      }
      unawaited(focus.readingVisible((page == 1 &&
          bible != null &&
          !(navigatorKey.currentState?.canPop() ?? false))));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void openFocusPage() {
    Navigator.of(navigatorKey.currentContext!).push<void>(MaterialPageRoute(
        builder: (_) => FocusPage(
            controller: focus,
            onRead: () {
              navigatorKey.currentState?.popUntil((route) => route.isFirst);
              openChapter(bookIndex, chapterIndex, offset: resumeOffset);
            })));
  }

  Future<void> openAssessments({bool resume = false}) async {
    if (assessmentPageOpen) {
      navigatorKey.currentState
          ?.popUntil((route) => route == assessmentRoute || route.isFirst);
      assessments.resume();
      return;
    }
    assessmentPageOpen = true;
    if (resume) await assessments.refresh();
    if (!mounted) return;
    try {
      final route = MaterialPageRoute<void>(
          builder: (_) => AssessmentPage(
              database: database,
              controller: assessments,
              initialAttemptId: resume
                  ? assessments.active?.id ?? assessments.latestId
                  : null));
      assessmentRoute = route;
      await navigatorKey.currentState!.push<void>(route);
    } finally {
      assessmentPageOpen = false;
      assessmentRoute = null;
    }
  }

  void readGrowthPassage(GrowthEntry entry) {
    final parts = entry.reference!.split('.');
    final book = bible!.books.indexWhere((book) => book.id == parts[0]);
    final chapter = int.parse(parts[1]) - 1;
    final firstVerse = bible!.books[book].chapters[chapter].firstWhere(
        (verse) => Bible.overlaps(
            '${parts[0]}.${parts[1]}.${verse.number}', entry.reference!));
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    activeGrowthSession = entry.kind == 'weekly' ? null : entry;
    openChapter(book, chapter,
        targetVerse: '${parts[0]}.${parts[1]}.${firstVerse.number}');
  }

  String get currentGrowthReference {
    final verses = bible!.books[bookIndex].chapters[chapterIndex];
    return '$chapterReference.${verses.first.number.split('-').first}-${verses.last.number.split('-').last}';
  }

  void openGrowthPage() => selectPage(2);

  Future<void> openSearch(BuildContext context) async {
    await chapterAudio.stop();
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (searchContext) => Scaffold(
            appBar: AppBar(title: const Text('Search the Bible')),
            body: SearchPage(
                search: searchEngine ??= BibleSearch(bible!),
                initialQuery: searchQuery,
                initialBook: searchBook,
                initialPhrase: searchPhrase,
                onOptionsChanged: (query, book, phrase) {
                  searchQuery = query;
                  searchBook = book;
                  searchPhrase = phrase;
                },
                onOpen: (hit) {
                  Navigator.of(searchContext).pop();
                  openChapter(hit.bookIndex, hit.chapterIndex,
                      targetVerse: hit.key);
                }))));
  }

  Future<void> continueGrowthSession() async {
    final active = activeGrowthSession;
    if (active == null || bible == null) return;
    late GrowthEntry entry;
    try {
      final matches = (await database.growthEntries())
          .where((entry) => entry.id == active.id);
      if (matches.isEmpty) {
        if (mounted) setState(() => activeGrowthSession = null);
        return;
      }
      entry = matches.first;
      entry.step = 2;
      await database.saveGrowth(entry);
      activeGrowthSession = entry;
    } catch (_) {
      messengerKey.currentState?.showSnackBar(const SnackBar(
          content: Text('Could not save your session. Please try again.')));
      return;
    }
    if (!mounted) return;
    await Navigator.of(navigatorKey.currentContext!).push<void>(
        MaterialPageRoute(
            builder: (_) => GrowthEditor(
                database: database,
                bible: selectedBible,
                resolve: null,
                entry: entry,
                onRead: readGrowthPassage)));
    if (mounted && entry.completed) setState(() => activeGrowthSession = null);
  }

  void audioChanged() {
    if (!mounted) return;
    syncMediaNotification();
    if (audioFollowScope != chapterAudio.scope) {
      audioFollowScope = chapterAudio.scope;
      audioFollowSuspended = false;
      lastAudioPositionSave = null;
    }
    if (lastAudioStatus != chapterAudio.status ||
        lastAudioError != chapterAudio.error) {
      setState(() {});
    }
    lastAudioStatus = chapterAudio.status;
    if (!chapterAudio.playing) {
      if (audioScrollAnimating && readerScroll.hasClients) {
        audioScrollGeneration++;
        readerScroll.jumpTo(readerScroll.offset);
        audioScrollAnimating = false;
        saveAudioPosition();
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => scrollWithAudio());
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    if (chapterAudio.error != null && chapterAudio.error != lastAudioError) {
      messengerKey.currentState
          ?.showSnackBar(SnackBar(content: Text(chapterAudio.error!)));
    }
    lastAudioError = chapterAudio.error;
  }

  void continueChapterAudio(String scope) {
    unawaited(skipAudioChapter(1, completedScope: scope));
  }

  Future<void> mediaMoves = Future.value();
  Future<void> skipAudioChapter(int direction, {String? completedScope}) {
    return mediaMoves = mediaMoves.catchError((Object _) {}).then((_) async {
      if (!mounted || bible == null || chapterAudio.scope == null) return;
      if (completedScope != null &&
          (chapterAudio.scope != completedScope ||
              completedScope !=
                  '${bible!.id}:${bible!.books[bookIndex].id}.${chapterIndex + 1}')) {
        return;
      }
      var book = bookIndex, chapter = chapterIndex + direction;
      if (chapter < 0) {
        book--;
        if (book < 0) return;
        chapter = bible!.books[book].chapters.length - 1;
      } else if (chapter >= bible!.books[book].chapters.length) {
        book++;
        chapter = 0;
      }
      if (book >= bible!.books.length) {
        if (completedScope != null) await chapterAudio.stop();
        return;
      }
      openChapter(book, chapter, preserveAudio: true);
      await chapterAudio.toggle(bible!.id, bible!.books[book].id, chapter + 1,
          continuePlayback: completedScope != null,
          chapterText: speechChapterText(book, chapter));
    });
  }

  void syncMediaNotification() {
    if (bible == null || mediaHandler == null) return;
    final active = chapterAudio.scope != null &&
        chapterAudio.status != ChapterAudioStatus.error;
    final speech = ChapterAudioController.usesSpeech(
        bible!.id, bible!.books[bookIndex].id);
    mediaHandler!.update(
        id: active ? chapterAudio.scope : null,
        title: '${bible!.books[bookIndex].name} ${chapterIndex + 1}',
        edition: bible!.abbreviation,
        playing: chapterAudio.playing || chapterAudio.loading,
        loading: chapterAudio.loading,
        hasPrevious: bookIndex > 0 || chapterIndex > 0,
        hasNext: bookIndex < bible!.books.length - 1 ||
            chapterIndex < bible!.books[bookIndex].chapters.length - 1,
        position: speech ? Duration.zero : chapterAudio.position,
        duration: speech || chapterAudio.duration == Duration.zero
            ? null
            : chapterAudio.duration);
  }

  void saveAudioPosition() {
    if (!mounted || page != 1 || bible == null || !readerScroll.hasClients) {
      return;
    }
    resumeOffset = readerScroll.offset;
    final values = {
      'lastChapter': chapterReference,
      'scrollOffset': '$resumeOffset'
    };
    save(() => database.setPreferences(values));
    lastAudioPositionSave = DateTime.now();
  }

  void scrollWithAudio() {
    if (!mounted ||
        page != 1 ||
        !followAudio ||
        audioFollowSuspended ||
        !chapterAudio.playing ||
        selectedPassage != null ||
        bible == null ||
        (navigatorKey.currentState?.canPop() ?? false) ||
        chapterAudio.scope != '${bible!.id}:$chapterReference' ||
        !readerScroll.hasClients) {
      return;
    }
    final progress = chapterAudio.progress;
    if (progress == null) return;
    final verses = bible!.books[bookIndex].chapters[chapterIndex];
    final prefix = chapterReference;
    final first = verseAnchors['$prefix.${verses.first.number}']
        ?.currentContext
        ?.findRenderObject();
    final last = verseAnchors['$prefix.${verses.last.number}']
        ?.currentContext
        ?.findRenderObject();
    final viewport =
        readerScroll.position.context.notificationContext?.findRenderObject();
    if (first is! RenderBox ||
        last is! RenderBox ||
        viewport is! RenderBox ||
        !first.hasSize ||
        !last.hasSize ||
        !viewport.hasSize) {
      return;
    }
    final origin = viewport.localToGlobal(Offset.zero).dy;
    final start =
        readerScroll.offset + first.localToGlobal(Offset.zero).dy - origin;
    final end = readerScroll.offset +
        last.localToGlobal(Offset(0, last.size.height)).dy -
        origin;
    final target =
        (start + (end - start) * progress - viewport.size.height * .28)
            .clamp(0.0, readerScroll.position.maxScrollExtent);
    if ((target - readerScroll.offset).abs() < 1) return;
    final generation = ++audioScrollGeneration;
    audioScrollAnimating = true;
    unawaited(readerScroll
        .animateTo(target,
            duration: const Duration(milliseconds: 450), curve: Curves.linear)
        .whenComplete(() {
      if (!mounted || generation != audioScrollGeneration) return;
      audioScrollAnimating = false;
      if (lastAudioPositionSave == null ||
          DateTime.now().difference(lastAudioPositionSave!).inSeconds >= 5) {
        saveAudioPosition();
      }
    }));
  }

  void toggleAudioFollowing({bool? enabled}) {
    enabled ??= !followAudio || audioFollowSuspended;
    setState(() {
      followAudio = enabled!;
      audioFollowSuspended = false;
    });
    if (!enabled && audioScrollAnimating && readerScroll.hasClients) {
      audioScrollGeneration++;
      readerScroll.jumpTo(readerScroll.offset);
      audioScrollAnimating = false;
      saveAudioPosition();
    }
    save(() => database.setPreferences({'audioFollow': '$enabled'}));
    if (enabled) scrollWithAudio();
  }

  Future<void> audioInfo(BuildContext context) async {
    final catalog = await RecordedAudioCatalog.load();
    if (!context.mounted) return;
    showDialog<void>(
        context: context,
        builder: (context) => SelahDialog(
              title: const Text('Bible audio'),
              content: SingleChildScrollView(
                  child: SelectableText(
                      'Tagalog MBB05 uses TGLMBB recordings from Internet Archive for the New Testament and a Filipino voice for Old Testament TTS. NLT streams recorded narration from BibleStudyTools (internet required). MBBCEB99 uses Faith Comes By Hearing CEBRPV recordings hosted on Internet Archive for the New Testament (internet required). Its Old Testament and Open APD/OCCB use a Filipino/Tagalog voice to read Cebuano; pronunciation may be inaccurate. All speech uses the selected chapter text. A matching device/browser voice is required; offline speech depends on an installed offline voice. Resume starts near the paused word when the voice supports progress, otherwise the current segment repeats. Auto-scroll follows speech progress; manual scrolling suspends following. Speech may stop when the browser or app is suspended.\n\nRecorded narration is available for NLT, WEB, BSB and the MBBCEB99/MBB05 New Testaments and requires an internet connection.\n\n${[
                catalog,
                ...catalog.alternatives.values
              ].map((edition) => '${edition.translation.toUpperCase()} · ${edition.narrator}\n${edition.editionNote}\n${edition.license}\nSource: ${edition.source}').join('\n\n')}')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'))
              ],
            ));
  }

  String? loadError;
  int bookIndex = 0;
  int chapterIndex = 0;
  final readerScroll = ScrollController();
  final homeScroll = ScrollController();
  late final UserDatabase database;
  late final DailyVerseRepository dailyVerses;
  List<ReadingEntry> history = [];
  String? saveError;
  double resumeOffset = 0;
  Future<void> pendingWrites = Future.value();
  BibleSearch? searchEngine;
  String searchQuery = '';
  String? searchBook;
  bool searchPhrase = false;
  String? focusedVerse;

  List<String> relatedReferences(String verse, Iterable<String> references) =>
      references.where((key) => Bible.overlaps(key, verse)).toList();
  Color? verseHighlight(String verse) {
    if (highlights.containsKey(verse)) return highlights[verse];
    final related = relatedReferences(verse, highlights.keys);
    return related.isEmpty ? null : highlights[related.first];
  }

  String? visibleVerse() {
    if (!readerScroll.hasClients) return focusedVerse;
    final viewport =
        readerScroll.position.context.notificationContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return focusedVerse;
    final top = viewport.localToGlobal(Offset.zero).dy;
    for (final verse in bible!.books[bookIndex].chapters[chapterIndex]) {
      final key =
          '${bible!.books[bookIndex].id}.${chapterIndex + 1}.${verse.number}';
      final box = verseAnchors[key]?.currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.hasSize &&
          box.localToGlobal(Offset(0, box.size.height)).dy > top + 4) {
        return key;
      }
    }
    return focusedVerse;
  }

  Future<void> activateBible(Bible selected, {bool persist = true}) async {
    await chapterAudio.stop();
    final bookId = bible!.books[bookIndex].id;
    final target = page == 1 ? visibleVerse() : null;
    await pendingWrites;
    if (persist) {
      await database.setPreferences({
        'translation': selected.id,
        'readerTranslation': selected.id,
        'scrollOffset': '0'
      });
    }
    if (!mounted) return;
    setState(() {
      bible = selected;
      selectedPassage = null;
      bookIndex = selected.books.indexWhere((book) => book.id == bookId);
      if (bookIndex < 0) bookIndex = 0;
      chapterIndex =
          chapterIndex.clamp(0, selected.books[bookIndex].chapters.length - 1);
      final chapter = selected.books[bookIndex].chapters[chapterIndex];
      final verse = target == null
          ? chapter.first
          : chapter.firstWhere(
              (verse) => Bible.overlaps(target,
                  '${selected.books[bookIndex].id}.${chapterIndex + 1}.${verse.number}'),
              orElse: () => chapter.first);
      focusedVerse = target == null
          ? null
          : '${selected.books[bookIndex].id}.${chapterIndex + 1}.${verse.number}';
      verseAnchors.clear();
      searchEngine = null;
      paragraphGeometry.ranges.clear();
      resumeOffset = 0;
      readerControlsVisible = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !readerScroll.hasClients) return;
      final anchor = verseAnchors[focusedVerse]?.currentContext;
      if (anchor != null) {
        Scrollable.ensureVisible(anchor, alignment: .12);
      } else {
        readerScroll.jumpTo(0);
      }
    });
  }

  Future<void> manageTranslations(BuildContext context) async {
    unawaited(chapterAudio.stop());
    await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => TranslationsPage(
              database: database,
              bundled: bundledBible!,
              activeId: bible!.id,
              onSelect: activateBible,
              onRemove: (id) async {
                await pendingWrites;
                await database.removeTranslation(id);
                if (bible!.id == id) {
                  await activateBible(bundledBible!);
                }
              },
            )));
    final data = await database.load();
    if (mounted) {
      setState(() {
        saved
          ..clear()
          ..addAll(data.bookmarks);
        notes
          ..clear()
          ..addAll(data.notes);
        noteTranslations
          ..clear()
          ..addAll(data.noteTranslations);
        highlights
          ..clear()
          ..addAll(data.highlights.map((k, v) => MapEntry(k, Color(v))));
        history = data.history;
        fontSize =
            (double.tryParse(data.preferences['fontSize'] ?? '') ?? fontSize)
                .clamp(16, 32);
      });
    }
  }

  String get chapterReference =>
      '${bible!.books[bookIndex].id}.${chapterIndex + 1}';

  void applyData(UserData data) {
    saved.clear();
    notes.clear();
    noteTranslations.clear();
    highlights.clear();
    bookIndex = 0;
    chapterIndex = 0;
    saved.addAll(data.bookmarks);
    notes.addAll(data.notes);
    noteTranslations.addAll(data.noteTranslations);
    highlights.addAll(
        data.highlights.map((key, value) => MapEntry(key, Color(value))));
    history = data.history;
    dark = data.preferences['dark'] == 'true';
    followAudio = data.preferences['audioFollow'] != 'false';
    final savedSpeed = double.tryParse(data.preferences['speechSpeed'] ?? '');
    chapterAudio.speechSpeed =
        [.75, 1.0, 1.25, 1.5].contains(savedSpeed) ? savedSpeed! : 1;
    paragraphs = data.preferences['paragraphs'] == 'true';
    redLetters = data.preferences['redLetters'] != 'false';
    fontSize = (double.tryParse(data.preferences['fontSize'] ?? '') ?? 21)
        .clamp(16, 32);
    resumeOffset =
        (double.tryParse(data.preferences['scrollOffset'] ?? '') ?? 0);
    if (!resumeOffset.isFinite || resumeOffset < 0) resumeOffset = 0;
    final location = data.preferences['lastChapter']?.split('.');
    if (location != null && location.length == 2) {
      final index = bible!.books.indexWhere((b) => b.id == location[0]);
      final chapter = int.tryParse(location[1]);
      if (index >= 0 &&
          chapter != null &&
          chapter >= 1 &&
          chapter <= bible!.books[index].chapters.length) {
        bookIndex = index;
        chapterIndex = chapter - 1;
      }
    }
  }

  Future<void> manageBackups(BuildContext context) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => BackupPage(
                canon: bundledBible!,
                capture: () async {
                  await pendingWrites;
                  return BackupService(database, bundledBible!).capture();
                },
                restore: (backup, mode) async {
                  await pendingWrites;
                  final result = await BackupService(database, bundledBible!)
                      .restore(backup, mode);
                  Bible restoredBible = bundledBible!;
                  final id = result.data.preferences['readerTranslation'] ??
                      result.data.preferences['translation'] ??
                      'cebocb';
                  if (id != 'cebocb') {
                    try {
                      restoredBible = await loadInstalledBible(database, id) ??
                          bundledBible!;
                    } catch (_) {
                      /* The restored user data is intact; keep reading available. */
                    }
                  }
                  if (mounted) {
                    setState(() {
                      bible = restoredBible;
                      applyData(result.data);
                      searchEngine = null;
                      focusedVerse = null;
                      selectedPassage = null;
                      verseAnchors.clear();
                      readerControlsVisible = true;
                    });
                  }
                  return result;
                },
              )));

  String translationNameFor(String id) {
    for (final spec in translationCatalog) {
      if (spec.id == id) return spec.abbreviation;
    }
    return id.toUpperCase();
  }

  Future<void> save(Future<void> Function() action, [VoidCallback? success]) {
    final write = pendingWrites.then((_) => action()).then((_) {
      if (mounted) {
        setState(() {
          saveError = null;
          success?.call();
        });
      }
    }).catchError((Object error) {
      if (mounted) {
        setState(() => saveError =
            'Your latest change could not be saved. Please try it again.');
      }
    });
    pendingWrites = write;
    return write;
  }

  void updatePreference(String key, String value, VoidCallback success) {
    save(() => database.setPreferences({key: value}), success);
  }

  Future<void> selectPage(int value) async {
    if (value != 1 && notePanelOpen) {
      if (!(await (notePanelKey.currentState?.flush() ?? Future.value(true)))) {
        return;
      }
      if (!mounted) return;
      setState(() => notePanelOpen = false);
    }
    if (value == 0 && page == 0 && homeScroll.hasClients) {
      unawaited(homeScroll.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
      return;
    }
    if (value != 1) unawaited(chapterAudio.stop());
    if (value == 1) {
      openChapter(bookIndex, chapterIndex, offset: resumeOffset);
    } else {
      setState(() {
        page = value;
        selectedPassage = null;
        readerControlsVisible = true;
      });
    }
  }

  void openChapter(int book, int chapter,
      {double offset = 0, String? targetVerse, bool preserveAudio = false}) {
    final keepHidden =
        page == 1 && !readerControlsVisible && targetVerse == null;
    readerRevealAtTopOnly = keepHidden;
    readerScrollIntent.reset();
    readerUserScrolling = false;
    if (!preserveAudio &&
        (page != 1 || book != bookIndex || chapter != chapterIndex)) {
      unawaited(chapterAudio.stop());
    }
    setState(() {
      page = 1;
      selectedPassage = null;
      readerControlsVisible = !keepHidden;
      bookIndex = book;
      chapterIndex = chapter;
      resumeOffset = offset;
      focusedVerse = targetVerse;
      verseAnchors.clear();
      paragraphGeometry.ranges.clear();
    });
    final reference = chapterReference;
    save(() async {
      await database.visit(reference, offset: offset);
      final data = await database.load();
      if (mounted) setState(() => history = data.history);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && readerScroll.hasClients) {
        final targetContext = verseAnchors[targetVerse]?.currentContext;
        if (targetVerse != null && targetContext != null) {
          Scrollable.ensureVisible(targetContext, alignment: 0.12);
        } else {
          readerScroll
              .jumpTo(offset.clamp(0, readerScroll.position.maxScrollExtent));
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    webController.addListener(webChanged);
    focus.addListener(focusChanged);
    focus.onAction = (action) {
      pendingFocusAction = action;
      scheduleFocusSync();
    };
    unawaited(focus.start());
    chapterAudio.addListener(audioChanged);
    chapterAudio.onCompleted = continueChapterAudio;
    mediaHandler?.onPlay = () async {
      if (mounted &&
          bible != null &&
          !chapterAudio.playing &&
          !chapterAudio.loading) {
        await toggleReaderAudio();
      }
    };
    mediaHandler?.onPause = chapterAudio.pause;
    mediaHandler?.onStop = chapterAudio.stop;
    mediaHandler?.onSkip = (direction) => skipAudioChapter(direction);
    database = widget.database ?? UserDatabase.local();
    assessments = AssessmentController(database)..start();
    dailyVerses = DailyVerseRepository(database: database);
    if (widget.initialBible != null && widget.initialData != null) {
      bible = widget.initialBible;
      bundledBible = widget.initialBible;
      applyData(widget.initialData!);
    } else {
      loadBible();
    }
  }

  Future<void> loadBible() async {
    setState(() => loadError = null);
    try {
      final bundled = widget.initialBible ?? await Bible.load();
      final userData = await database.load();
      await database.customStatement('DELETE FROM licensed_chapter_cache');
      Bible loaded = bundled;
      final selectedId = userData.preferences['readerTranslation'] ??
          userData.preferences['translation'] ??
          'cebocb';
      String? warning;
      if (selectedId != 'cebocb') {
        try {
          final installed = await loadInstalledBible(database, selectedId);
          loaded = installed ?? bundled;
          if (installed == null &&
              (selectedId == 'niv' || selectedId == 'nlt')) {
            warning =
                'Download ${selectedId.toUpperCase()} once in Bible translations for offline reading. Your personal data is kept.';
          }
        } catch (_) {
          warning =
              'The selected translation could not be opened. The bundled Cebuano Bible is available; you can re-download the other edition in Settings.';
        }
      }
      if (mounted) {
        setState(() {
          bible = loaded;
          bundledBible = bundled;
          saveError = warning;
          applyData(userData);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => loadError =
            'SELAH or local storage could not be opened. Please retry. Your stored data has not been reset.');
      }
    }
  }

  @override
  void dispose() {
    webController.removeListener(webChanged);
    webController.dispose();
    assessments.dispose();
    focus.removeListener(focusChanged);
    focus.dispose();
    dailyVerses.dispose();
    chapterAudio.removeListener(audioChanged);
    chapterAudio.onCompleted = null;
    mediaHandler?.unbind();
    chapterAudio.dispose();
    readerScroll.dispose();
    homeScroll.dispose();
    if (widget.database == null) {
      pendingWrites.whenComplete(database.close);
    }
    super.dispose();
  }

  void moveChapter(int direction) {
    int book = bookIndex;
    int chapter = chapterIndex + direction;
    if (chapter < 0) {
      book--;
      chapter = bible!.books[book].chapters.length - 1;
    } else if (chapter >= bible!.books[book].chapters.length) {
      book++;
      chapter = 0;
    }
    openChapter(book, chapter);
  }

  Future<void> showCopyright(BuildContext context) async {
    final notice = bible!.id == 'cebocb'
        ? await rootBundle.loadString('assets/bible/LICENSE.txt')
        : bible!.licenseText;
    if (!context.mounted) return;
    showDialog<void>(
        context: context,
        builder: (context) => SelahDialog(
              title: const Text('Bible copyright & license'),
              content: SizedBox(
                  width: 620,
                  child: SingleChildScrollView(child: SelectableText(notice))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'))
              ],
            ));
  }

  ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff24634d),
      brightness: brightness,
    ).copyWith(
      primary: Color(dark ? 0xffa0cdb7 : 0xff24634d),
      onPrimary: Color(dark ? 0xff18201c : 0xfff7f3ea),
      primaryContainer: Color(dark ? 0xff304e3f : 0xffdce9df),
      onPrimaryContainer: Color(dark ? 0xffe7e5dc : 0xff244735),
      surface: Color(dark ? 0xff18201c : 0xfff7f3ea),
      onSurface: Color(dark ? 0xffe7e5dc : 0xff292d29),
      onSurfaceVariant: Color(dark ? 0xffadb6ac : 0xff62685f),
      surfaceContainerLowest: Color(dark ? 0xff141b17 : 0xfffcf9f3),
      surfaceContainerLow: Color(dark ? 0xff202c25 : 0xffeff1e9),
      surfaceContainer: Color(dark ? 0xff25332c : 0xffe8ede4),
      surfaceContainerHigh: Color(dark ? 0xff2d3b33 : 0xffe0e6dc),
      surfaceContainerHighest: Color(dark ? 0xff35443b : 0xffd8dfd4),
      secondary: Color(dark ? 0xffc7af7d : 0xff766039),
      onSecondary: Color(dark ? 0xff241e12 : 0xffffffff),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      dialogTheme: DialogThemeData(
          backgroundColor: scheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
      bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: scheme.surface,
          showDragHandle: true,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
      appBarTheme: AppBarTheme(
          backgroundColor: scheme.surface,
          foregroundColor: scheme.onSurface,
          surfaceTintColor: Colors.transparent),
    );
  }

  Future<void> annotate(String verse) async {
    if (webController.isWeb) {
      if (notePanelOpen && notePanelKey.currentState != null) {
        await notePanelKey.currentState!.select(verse);
        return;
      }
      setState(() {
        noteReference = verse;
        notePanelOpen = true;
      });
      return;
    }
    final controller = TextEditingController(text: notes[verse]);
    final route = DialogRoute<void>(
      context: navigatorKey.currentContext!,
      builder: (context) => SelahDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Row(children: [
          Expanded(
              child: Text(
                  notes.containsKey(verse) ? 'Edit your note' : 'Write a note',
                  style: const TextStyle(
                      fontFamily: 'SourceSerif4', fontSize: 28))),
          IconButton(
              tooltip: 'Close note',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded)),
        ]),
        content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                          color:
                              Theme.of(context).colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(18)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${bible!.reference(verse)} · ${bible!.abbreviation}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color:
                                        Theme.of(context).colorScheme.primary)),
                            const SizedBox(height: 10),
                            Text(bible!.verse(verse).text,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontFamily: 'SourceSerif4',
                                    fontSize: 17,
                                    height: 1.5)),
                          ])),
                  const SizedBox(height: 22),
                  const Text('Your reflection',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: controller,
                    minLines: 4,
                    maxLines: 8,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                        hintText: 'What speaks to you in this passage?',
                        filled: true,
                        fillColor:
                            Theme.of(context).colorScheme.surfaceContainerLow,
                        contentPadding: const EdgeInsets.all(18),
                        border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                            borderRadius: BorderRadius.circular(18)),
                        enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide.none,
                            borderRadius: BorderRadius.circular(18)),
                        focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.primary),
                            borderRadius: BorderRadius.circular(18))),
                  ),
                  const SizedBox(height: 12),
                  Text(
                      'Only on this device. Included in your user-data backups.',
                      style: TextStyle(
                          fontSize: 12,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant)),
                ]))),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final text = controller.text.trim();
              await save(
                  () => database.setNote(verse, text.isEmpty ? null : text,
                      sourceTranslation: bible!.id), () {
                if (text.isEmpty) {
                  notes.remove(verse);
                  noteTranslations.remove(verse);
                } else {
                  notes[verse] = text;
                  noteTranslations.putIfAbsent(verse, () => bible!.id);
                }
              });
              if (context.mounted && saveError == null) Navigator.pop(context);
            },
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Save note'),
          ),
        ],
      ),
    );
    await Navigator.of(navigatorKey.currentContext!).push(route);
    // The field remains mounted during the closing animation and keyboard resize.
    await route.completed;
    controller.dispose();
  }

  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [focusRoutes],
        scaffoldMessengerKey: messengerKey,
        debugShowCheckedModeBanner: false,
        title: 'SELAH',
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => FocusTimerFrame(
            controller: focus,
            child: AssessmentTimerFrame(
                controller: assessments,
                onOpen: () => unawaited(openAssessments(resume: true)),
                child: child ?? const SizedBox.shrink())),
        home: LayoutBuilder(
          builder: (context, constraints) {
            scheduleFocusSync();
            final wide = constraints.maxWidth >= 840;
            final readingFocus = page == 1 && !readerControlsVisible;
            final content = bible == null
                ? Center(
                    child: loadError == null
                        ? const CircularProgressIndicator()
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(loadError!),
                            TextButton(
                                onPressed: loadBible,
                                child: const Text('Retry')),
                          ]))
                : page == 0
                    ? home(context)
                    : page == 1
                        ? reader(context)
                        : page == 2
                            ? GrowthPage(
                                database: database,
                                bible: selectedBible,
                                resolve: null,
                                currentReference: currentGrowthReference,
                                embedded: true,
                                onRead: readGrowthPassage)
                            : page == 3
                                ? library(context)
                                : settings(context);
            return Scaffold(
              appBar: readingFocus
                  ? null
                  : page == 1 && bible != null
                      ? AppBar(
                          automaticallyImplyLeading: false,
                          titleSpacing: 16,
                          toolbarHeight: 72,
                          title: readerToolbar(context),
                        )
                      : AppBar(
                          toolbarHeight: 72,
                          title: const SelahBrand(),
                          actions: [
                            WebAppActions(controller: webController),
                            IconButton(
                              tooltip: dark ? 'Light theme' : 'Dark theme',
                              onPressed: () {
                                final value = !dark;
                                updatePreference(
                                    'dark', '$value', () => dark = value);
                              },
                              icon: Icon(
                                dark
                                    ? Icons.light_mode_outlined
                                    : Icons.dark_mode_outlined,
                              ),
                            ),
                            const SizedBox(width: 16),
                          ],
                        ),
              body: Stack(children: [
                Padding(
                    padding: EdgeInsets.only(
                        right: notePanelOpen && constraints.maxWidth >= 1100
                            ? 360
                            : 0),
                    child: SafeArea(
                        top: readingFocus,
                        bottom: readingFocus,
                        child: Column(children: [
                          if (saveError != null)
                            MaterialBanner(
                              content: Text(saveError!),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        setState(() => saveError = null),
                                    child: const Text('Dismiss'))
                              ],
                            ),
                          Expanded(
                              child: Row(
                            children: [
                              if (wide &&
                                  !readingFocus &&
                                  !webController.fullscreen)
                                NavigationRail(
                                  selectedIndex: page,
                                  onDestinationSelected: selectPage,
                                  labelType: NavigationRailLabelType.all,
                                  backgroundColor: Colors.transparent,
                                  destinations: const [
                                    NavigationRailDestination(
                                        icon: Icon(Icons.home_outlined),
                                        label: Text('Home')),
                                    NavigationRailDestination(
                                      icon: Icon(Icons.auto_stories_outlined),
                                      label: Text('Bible'),
                                    ),
                                    NavigationRailDestination(
                                      icon: Icon(Icons.spa_outlined),
                                      label: Text('Devotion',
                                          textAlign: TextAlign.center),
                                    ),
                                    NavigationRailDestination(
                                      icon: Icon(Icons.bookmarks_outlined),
                                      label: Text('Saved'),
                                    ),
                                    NavigationRailDestination(
                                      icon: Icon(Icons.tune),
                                      label: Text('Settings'),
                                    ),
                                  ],
                                ),
                              Expanded(
                                  key: const ValueKey('page-content'),
                                  child: content),
                            ],
                          )),
                        ]))),
                if (notePanelOpen && bible != null)
                  Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: constraints.maxWidth >= 1100
                          ? 360
                          : constraints.maxWidth.clamp(0, 400).toDouble(),
                      child: Material(
                          elevation: 8,
                          child: ReaderNotesPanel(
                              key: notePanelKey,
                              bible: bible!,
                              notes: notes,
                              noteTranslations: noteTranslations,
                              currentChapter: chapterReference,
                              initialReference: noteReference,
                              onSave: savePanelNote,
                              onClose: toggleNotes))),
              ]),
              bottomNavigationBar:
                  wide || readingFocus || webController.fullscreen
                      ? null
                      : NavigationBar(
                          selectedIndex: page,
                          onDestinationSelected: selectPage,
                          destinations: const [
                            NavigationDestination(
                                icon: Icon(Icons.home_outlined), label: 'Home'),
                            NavigationDestination(
                              icon: Icon(Icons.auto_stories_outlined),
                              label: 'Bible',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.spa_outlined),
                              label: 'Devotion',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.bookmarks_outlined),
                              label: 'Saved',
                            ),
                            NavigationDestination(
                              icon: Icon(Icons.tune),
                              label: 'Settings',
                            ),
                          ],
                        ),
            );
          },
        ),
      );

  Widget centered(Widget child) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: child,
        ),
      );

  String chapterLabel(String reference) {
    final parts = reference.split('.');
    final books = selectedBible.books.where((book) => book.id == parts.first);
    return books.isEmpty ? reference : '${books.first.name} ${parts.last}';
  }

  void openReference(String reference) {
    final parts = reference.split('.');
    final book = bible!.books.indexWhere((book) => book.id == parts.first);
    final chapter = int.tryParse(parts.last);
    if (book >= 0 &&
        chapter != null &&
        chapter >= 1 &&
        chapter <= bible!.books[book].chapters.length) {
      openChapter(book, chapter - 1);
    }
  }

  Widget historyTile(BuildContext context, ReadingEntry entry,
          {VoidCallback? close}) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: entry.completed
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14)),
            child: Icon(
                entry.completed ? Icons.check_rounded : Icons.history_rounded,
                size: 21,
                color: entry.completed
                    ? Theme.of(context).colorScheme.onPrimaryContainer
                    : Theme.of(context).colorScheme.onSurfaceVariant)),
        title: Text(chapterLabel(entry.reference),
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
            '${MaterialLocalizations.of(context).formatMediumDate(entry.visitedAt.toLocal())} · ${entry.completed ? 'Read' : 'Opened'}',
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
        trailing: Icon(Icons.chevron_right_rounded,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
        onTap: () {
          close?.call();
          openReference(entry.reference);
        },
      );

  Widget journeyStat(BuildContext context,
          {required IconData icon,
          required int count,
          required String label}) =>
      Expanded(
          child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon,
                        size: 20, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 10),
                    Text('$count',
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w600)),
                    Text(label,
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant)),
                  ])));

  Future<void> openVideos({String? reference}) async {
    await chapterAudio.stop();
    if (!mounted) return;
    final edition = selectedBible;
    final videoSearch = VideoSearchRepository();
    await Navigator.of(navigatorKey.currentContext!)
        .push(MaterialPageRoute<void>(
            builder: (videoContext) => OnlineBibleVideosPage(
                  repository: videoSearch,
                  database: database,
                  reference: reference,
                  referenceLabel: reference == null
                      ? null
                      : reference.split('.').length == 3
                          ? edition.reference(reference)
                          : reference.contains('.')
                              ? chapterLabel(reference)
                              : edition.books
                                  .firstWhere((book) => book.id == reference)
                                  .name,
                  initialLanguage:
                      edition.language.toLowerCase().contains('tagalog')
                          ? 'Tagalog'
                          : 'English',
                  onRead: (video) {
                    Navigator.of(videoContext).pop();
                    final selected = video.referenceFor(reference);
                    final parts = selected.split('.');
                    openChapter(
                        edition.books.indexWhere((book) => book.id == parts[0]),
                        int.parse(parts[1]) - 1,
                        targetVerse: parts.length == 3 ? selected : null);
                  },
                  onReflect: (video) {
                    final entry = GrowthEntry.create(
                        kind: 'session',
                        title: 'Reflect: ${video.title}',
                        translation: edition.id,
                        reference:
                            video.referenceFor(reference).split('.').length == 3
                                ? video.referenceFor(reference)
                                : '${video.referenceFor(reference)}.1');
                    entry.step = 2;
                    Navigator.of(videoContext).push(MaterialPageRoute<void>(
                        builder: (_) => GrowthEditor(
                            database: database,
                            bible: edition,
                            entry: entry,
                            onRead: readGrowthPassage)));
                  },
                )));
  }

  Widget home(BuildContext context) {
    final completed = history.where((entry) => entry.completed).length;
    return centered(CustomScrollView(
        key: const PageStorageKey('home-scroll'),
        controller: homeScroll,
        primary: false,
        physics: const ClampingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverPadding(
              padding: const EdgeInsets.all(28),
              sliver: SliverList.list(children: [
                const SizedBox(height: 16),
                Text('PAUSE. REFLECT. GROW.',
                    style: TextStyle(
                        letterSpacing: 3,
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary)),
                const SizedBox(height: 20),
                const Text('Pause here.\nGrow in the Word.',
                    style: TextStyle(
                        fontFamily: 'SourceSerif4', fontSize: 36, height: 1.2)),
                const SizedBox(height: 16),
                const Text(
                    'Find a quiet moment with Scripture, one chapter at a time.'),
                const SizedBox(height: 28),
                Card(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  history.isEmpty
                                      ? 'YOUR FIRST MOMENT'
                                      : 'PICK UP WHERE YOU PAUSED',
                                  style: const TextStyle(
                                      fontSize: 11, letterSpacing: 2)),
                              const SizedBox(height: 12),
                              Text(chapterLabel(chapterReference),
                                  style: const TextStyle(
                                      fontFamily: 'SourceSerif4',
                                      fontSize: 28)),
                              Text(
                                  '${selectedBible.title} · ${selectedBible.language}'),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                  onPressed: () => openChapter(
                                      bookIndex, chapterIndex,
                                      offset: resumeOffset),
                                  icon: const Icon(Icons.menu_book_outlined),
                                  label: const Text('Continue Reading')),
                            ]))),
                const SizedBox(height: 24),
                DailyVerseCard(
                    bible: bible!,
                    selectedBible: selectedBible,
                    resolve: null,
                    repository: dailyVerses,
                    onOpen: (reference) {
                      final parts = reference.split('.');
                      openChapter(
                          bible!.books
                              .indexWhere((book) => book.id == parts[0]),
                          int.parse(parts[1]) - 1,
                          targetVerse: reference);
                    }),
                const SizedBox(height: 24),
                Card(
                    child: ListTile(
                        contentPadding: const EdgeInsets.all(20),
                        leading: const Icon(Icons.spa_outlined, size: 32),
                        title: const Text('My time with God'),
                        subtitle: const Text(
                            'Pause. Read. Reflect. Pray. Live.\nGuided moments and your private prayer journal.'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: openGrowthPage)),
                Card(
                    child: ListTile(
                        leading: const Icon(Icons.quiz_outlined),
                        title: const Text('Bible assessments'),
                        subtitle: const Text(
                            'Five levels · Learn, reflect, and grow in understanding'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => openAssessments())),
                Card(
                    child: ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  leading: const Icon(Icons.ondemand_video_outlined, size: 32),
                  title: const Text('Discover with videos'),
                  subtitle: const Text(
                      'Find Bible teaching on YouTube or explore BibleProject.\nWatch. Read. Reflect.'),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openVideos(),
                )),
                const SizedBox(height: 24),
                ReadingPlansCard(
                    database: database,
                    bible: selectedBible,
                    onRead: (reference) => readGrowthPassage(GrowthEntry.create(
                        kind: 'weekly',
                        title: 'Reading plan',
                        reference: reference,
                        translation: selectedBible.id))),
                const SizedBox(height: 20),
                Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Your reading journey',
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 6),
                              Text('A little each day, at your own pace.',
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant)),
                              const SizedBox(height: 22),
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                        '${(completed / 1189 * 100).toStringAsFixed(1)}%',
                                        style: const TextStyle(
                                            fontFamily: 'SourceSerif4',
                                            fontSize: 36)),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                        child: Padding(
                                            padding: EdgeInsets.only(bottom: 7),
                                            child: Text('of the Bible read',
                                                style:
                                                    TextStyle(fontSize: 12)))),
                                  ]),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                  value: completed / 1189,
                                  minHeight: 8,
                                  borderRadius: BorderRadius.circular(8)),
                              const SizedBox(height: 12),
                              Text(
                                  '$completed of 1,189 chapters marked as read',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant)),
                              const SizedBox(height: 22),
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    journeyStat(context,
                                        icon: Icons.bookmark_border_rounded,
                                        count: saved.length,
                                        label: 'Bookmarks'),
                                    const SizedBox(width: 12),
                                    journeyStat(context,
                                        icon: Icons.edit_note_rounded,
                                        count: notes.length,
                                        label: 'Reflections'),
                                  ]),
                            ]))),
                const SizedBox(height: 28),
                Text('Recently opened',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (history.isEmpty)
                  Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.auto_stories_outlined,
                                    color:
                                        Theme.of(context).colorScheme.primary),
                                const SizedBox(height: 12),
                                const Text('Your next chapter starts here.',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 8),
                                const Text(
                                    'Recently opened chapters will appear here. Mark a chapter as read when you finish.'),
                              ]))),
                if (history.isNotEmpty)
                  Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        for (int index = 0;
                            index < history.take(5).length;
                            index++) ...[
                          if (index > 0)
                            Divider(
                                height: 1,
                                indent: 78,
                                endIndent: 18,
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant
                                    .withValues(alpha: .5)),
                          historyTile(context, history[index]),
                        ],
                      ])),
                if (history.length > 5)
                  TextButton(
                      onPressed: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => SelahDialog(
                                title: const Text('Reading history'),
                                content: SizedBox(
                                    width: 560,
                                    height: 460,
                                    child: ListView.builder(
                                        itemCount: history.length,
                                        itemBuilder: (context, index) =>
                                            historyTile(context, history[index],
                                                close: () => Navigator.pop(
                                                    dialogContext)))),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext),
                                      child: const Text('Close'))
                                ],
                              )),
                      child: const Text('View reading history')),
                const SizedBox(height: 24),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.lock_outline_rounded,
                      size: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(
                          'Your reflections stay on this device. No account needed.',
                          style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant))),
                ]),
              ]))
        ]));
  }

  Future<void> pickPassage(BuildContext context) async {
    await chapterAudio.stop();
    if (!context.mounted) return;
    final selection = await PassagePicker.open(context,
        bible: selectedBible,
        currentBook: bookIndex,
        currentChapter: chapterIndex);
    if (selection != null && mounted) {
      openChapter(selection.book, selection.chapter);
    }
  }

  Future<void> adjustText(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * .9),
      builder: (context) => ReaderPreferencesSheet(
          fontSize: fontSize,
          paragraphs: paragraphs,
          redLetters: redLetters,
          speechSpeed: chapterAudio.speechSpeed,
          onSpeechSpeed: ChapterAudioController.usesSpeech(
                  bible!.id, bible!.books[bookIndex].id)
              ? (value) => unawaited(changeSpeechSpeed(value))
              : null,
          onSize: (value, persist) {
            setState(() => fontSize = value);
            if (persist) updatePreference('fontSize', '$value', () {});
          },
          onParagraphs: (value) {
            setState(() {
              paragraphs = value;
              verseAnchors.clear();
              paragraphGeometry.ranges.clear();
            });
            save(() => database.setPreferences({'paragraphs': '$value'}));
          },
          onRedLetters: (value) {
            setState(() => redLetters = value);
            save(() => database.setPreferences({'redLetters': '$value'}));
          }));

  String? speechChapterText(int book, int chapter) => ChapterAudioController
          .usesSpeech(bible!.id, bible!.books[book].id)
      ? '${bible!.books[book].name} ${chapter + 1}. ${bible!.books[book].chapters[chapter].map((v) => v.text).join(' ')}'
      : null;

  bool filipinoVoiceAccepted = false;
  Future<void> changeSpeechSpeed(double value) async {
    final scope = chapterAudio.scope;
    final wasPlaying = chapterAudio.playing;
    final edition = bible!.id;
    final book = bookIndex, chapter = chapterIndex;
    chapterAudio.speechSpeed = value;
    save(() => database.setPreferences({'speechSpeed': '$value'}));
    if (wasPlaying &&
        ChapterAudioController.usesSpeech(edition, bible!.books[book].id)) {
      await chapterAudio.toggle(edition, bible!.books[book].id, chapter + 1,
          chapterText: speechChapterText(book, chapter));
      if (!mounted ||
          scope != chapterAudio.scope ||
          bible!.id != edition ||
          bookIndex != book ||
          chapterIndex != chapter) {
        return;
      }
      await chapterAudio.toggle(edition, bible!.books[book].id, chapter + 1,
          chapterText: speechChapterText(book, chapter));
    }
  }

  bool speechNoticeOpen = false;
  Future<void> toggleReaderAudio() async {
    final edition = bible!.id;
    final book = bookIndex, chapter = chapterIndex;
    if (edition != 'mbb05' &&
        ChapterAudioController.usesFilipinoVoice(edition) &&
        ChapterAudioController.usesSpeech(edition, bible!.books[book].id) &&
        !filipinoVoiceAccepted) {
      if (speechNoticeOpen) return;
      speechNoticeOpen = true;
      bool? accepted;
      try {
        accepted = await showDialog<bool>(
          context: navigatorKey.currentContext!,
          builder: (context) => SelahDialog(
            title: const Text('Read Cebuano with a Filipino voice?'),
            content: const Text(
                'This voice is designed for Filipino/Tagalog. It will read the Cebuano words as written, but pronunciation may be inaccurate. An installed Filipino voice is required; offline playback depends on your voice engine.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Use Filipino voice')),
            ],
          ),
        );
      } finally {
        speechNoticeOpen = false;
      }
      if (!mounted || accepted != true) return;
      filipinoVoiceAccepted = true;
    }
    if (!mounted ||
        bible!.id != edition ||
        bookIndex != book ||
        chapterIndex != chapter) {
      return;
    }
    await chapterAudio.toggle(edition, bible!.books[book].id, chapter + 1,
        chapterText: speechChapterText(book, chapter));
  }

  String get audioLabel {
    final speech = ChapterAudioController.usesSpeech(
        bible!.id, bible!.books[bookIndex].id);
    final action = chapterAudio.playing
        ? 'Pause'
        : chapterAudio.status == ChapterAudioStatus.paused
            ? 'Resume'
            : 'Play';
    return speech
        ? '$action ${bible!.abbreviation} text-to-speech · ${ChapterAudioController.usesFilipinoVoice(bible!.id) ? 'Filipino voice' : 'Device voice'}'
        : '$action ${bible!.abbreviation} audio${chapterAudio.playing ? '' : ' · Internet required'}';
  }

  List<InlineSpan> scriptureSpans(BuildContext context, BibleVerse verse) {
    final red = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xffffa59b)
        : const Color(0xffa52c30);
    final segments = verse.readingFormat?.segments;
    if (segments == null || segments.isEmpty) {
      return [TextSpan(text: verse.text)];
    }
    return [
      for (final segment in segments)
        TextSpan(
            text: segment.text,
            style: TextStyle(
                color: redLetters && segment.wordsOfJesus ? red : null,
                fontStyle: segment.italic ? FontStyle.italic : null))
    ];
  }

  Future<void> showTranslationFootnotes(String reference) => showDialog<void>(
      context: navigatorKey.currentContext!,
      builder: (context) => SelahDialog(
            title: Text('${bible!.reference(reference)} · Footnotes'),
            content: SizedBox(
                width: 480,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${bible!.title} · Translation footnotes',
                          style: Theme.of(context).textTheme.labelLarge),
                      const SizedBox(height: 16),
                      for (final note
                          in bible!.verse(reference).readingFormat?.notes ??
                              <String>[])
                        Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: SelectableText(note,
                                style: const TextStyle(
                                    fontFamily: 'SourceSerif4',
                                    fontSize: 18,
                                    height: 1.5))),
                      const Text(
                          'Source: AO Lab structured edition. These are publisher notes, separate from your personal reflections.',
                          style: TextStyle(fontSize: 12)),
                    ])),
          ));

  List<InlineSpan> verseIndicators(String reference, BibleVerse verse) => [
        if (verse.readingFormat?.notes.isNotEmpty ?? false)
          WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: IconButton(
                  key: ValueKey('translation-footnotes-$reference'),
                  tooltip: 'Translation footnotes',
                  iconSize: 17,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => showTranslationFootnotes(reference),
                  icon: const Icon(Icons.chat_bubble_outline_rounded))),
        if (relatedReferences(reference, notes.keys).isNotEmpty)
          WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: IconButton(
                  key: ValueKey('verse-note-$reference'),
                  tooltip: 'Open note',
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    final related = relatedReferences(reference, notes.keys);
                    if (related.length == 1) {
                      annotate(related.first);
                    } else {
                      showVerseActions(navigatorKey.currentContext!, reference);
                    }
                  },
                  icon: const Icon(Icons.sticky_note_2_outlined))),
        if (relatedReferences(reference, saved).isNotEmpty)
          const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(Icons.bookmark, size: 16)),
      ];

  Future<void> openCrossReference(String reference) async {
    final query = reference.replaceAll('–', '-').replaceAll('—', '-');
    final result = await (searchEngine ??= BibleSearch(bible!)).search(query);
    if (!mounted) return;
    if (result.hits.isNotEmpty) {
      final hit = result.hits.first;
      openChapter(hit.bookIndex, hit.chapterIndex, targetVerse: hit.key);
    } else {
      searchQuery = query;
      unawaited(openSearch(navigatorKey.currentContext!));
    }
  }

  List<Widget> chapterContent(
      BuildContext context, BibleBook book, List<BibleVerse> verses) {
    final result = <Widget>[];
    if (bible!.id == 'nlt' && book.id == 'NUM' && chapterIndex < 2) {
      result.add(Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16)),
          child: const Text(nltRepositoryWarning,
              style: TextStyle(fontSize: 14))));
    }
    var group = <BibleVerse>[];
    void flush() {
      if (group.isEmpty) return;
      result.add(PassageParagraph(
          key: ValueKey(
              'paragraph-${bible!.id}-$chapterReference-${group.first.number}'),
          verses: List.of(group),
          prefix: chapterReference,
          fontSize: fontSize,
          redLetters: redLetters,
          anchors: verseAnchors,
          geometry: paragraphGeometry,
          background: (reference) => selectedPassage != null &&
                  Bible.overlaps(selectedPassage!, reference)
              ? Theme.of(context).colorScheme.primaryContainer
              : reference == focusedVerse
                  ? Theme.of(context).colorScheme.primaryContainer
                  : verseHighlight(reference)?.withAlpha(65),
          onVerse: (reference) => showVerseActions(context, reference),
          indicators: verseIndicators));
      group = [];
    }

    for (final verse in verses) {
      final format = verse.readingFormat;
      if (!paragraphs ||
          format == null ||
          format.paragraph ||
          format.headings.isNotEmpty) {
        flush();
      }
      if (format != null) {
        for (final heading in format.headings) {
          result.add(Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 12),
              child: Text(heading,
                  style: TextStyle(
                      fontFamily: 'SourceSerif4',
                      fontSize: fontSize * .95,
                      fontWeight: FontWeight.w700))));
        }
        if (format.crossReferences.isNotEmpty) {
          result.add(Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(spacing: 4, children: [
                for (final reference in format.crossReferences)
                  TextButton(
                      style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 40),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      onPressed: () => openCrossReference(reference),
                      child: Text(reference,
                          style: const TextStyle(
                              fontFamily: 'SourceSerif4',
                              fontStyle: FontStyle.italic,
                              fontSize: 14)))
              ])));
        }
      }
      if (paragraphs) {
        group.add(verse);
      } else {
        result.add(verseTile('$chapterReference.${verse.number}'));
      }
    }
    flush();
    return result;
  }

  Widget readerToolbar(BuildContext context) => ReaderToolbar(
      webActions: WebAppActions(
          controller: webController,
          onNotes: toggleNotes,
          notesOpen: notePanelOpen),
      chapter: chapterLabel(chapterReference),
      abbreviation: bible!.abbreviation,
      translation: bible!.title,
      onSearch: () {
        if (searchQuery.isEmpty) searchQuery = chapterLabel(chapterReference);
        unawaited(openSearch(navigatorKey.currentContext!));
      },
      onBooks: () => pickPassage(context),
      onTranslation: () => manageTranslations(context),
      onTextSize: () => adjustText(context),
      hasAudio: ChapterAudioController.available(bible!.id),
      playing: chapterAudio.playing,
      loading: chapterAudio.loading,
      audioLabel: audioLabel,
      onAudio: toggleReaderAudio);

  Widget reader(BuildContext context) {
    final book = bible!.books[bookIndex];
    final chapter = book.chapters[chapterIndex];
    final completed = history
        .any((entry) => entry.reference == chapterReference && entry.completed);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final content = Column(children: [
      if (activeGrowthSession != null)
        Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: ListTile(
                dense: true,
                leading: const Icon(Icons.spa_outlined),
                title: const Text('Your quiet moment'),
                trailing: TextButton(
                    onPressed: continueGrowthSession,
                    child: const Text('Continue reflection')))),
      Expanded(
          child: centered(PassageSelectionLayer(
              key: ValueKey('select-${bible!.id}-$chapterReference'),
              scrollController: readerScroll,
              references: [
                for (final verse in chapter)
                  '${book.id}.${chapterIndex + 1}.${verse.number}'
              ],
              anchors: verseAnchors,
              hitTestVerse: paragraphs ? paragraphGeometry.hit : null,
              onChanged: (reference) =>
                  setState(() => selectedPassage = reference),
              onFinished: (reference) async {
                if (!mounted || page != 1) return;
                if (readerScroll.hasClients) {
                  resumeOffset = readerScroll.offset;
                  final preferences = {
                    'lastChapter': chapterReference,
                    'scrollOffset': '$resumeOffset'
                  };
                  save(() => database.setPreferences(preferences));
                }
                try {
                  await showVerseActions(context, reference);
                } finally {
                  if (mounted) setState(() => selectedPassage = null);
                }
              },
              child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (selectedPassage != null) return false;
                    if (notification.depth != 0) return false;
                    if (notification is OverscrollNotification &&
                        notification.overscroll < 0 &&
                        notification.metrics.pixels <= 12 &&
                        (notification.dragDetails != null ||
                            readerUserScrolling)) {
                      readerRevealAtTopOnly = false;
                      if (!readerControlsVisible) {
                        setState(() => readerControlsVisible = true);
                      }
                    }
                    if (notification is UserScrollNotification) {
                      readerUserScrolling =
                          notification.direction != ScrollDirection.idle;
                    }
                    if (notification is UserScrollNotification &&
                        notification.direction == ScrollDirection.idle) {
                      readerScrollIntent.reset();
                    }
                    if (notification is UserScrollNotification &&
                        notification.direction != ScrollDirection.idle &&
                        chapterAudio.playing &&
                        !audioFollowSuspended) {
                      setState(() => audioFollowSuspended = true);
                      audioScrollGeneration++;
                      audioScrollAnimating = false;
                    }
                    if (notification is ScrollUpdateNotification &&
                        (notification.dragDetails != null ||
                            readerUserScrolling)) {
                      final show = readerScrollIntent.update(
                          notification.scrollDelta ?? 0,
                          notification.metrics.pixels,
                          visible: readerControlsVisible);
                      if (show == true &&
                          readerRevealAtTopOnly &&
                          notification.metrics.pixels > 12) {
                        return false;
                      }
                      if (show == true) readerRevealAtTopOnly = false;
                      if (show != null && readerControlsVisible != show) {
                        setState(() => readerControlsVisible = show);
                      }
                    }
                    return false;
                  },
                  child: NotificationListener<ScrollEndNotification>(
                    onNotification: (notification) {
                      if (selectedPassage != null || audioScrollAnimating) {
                        return false;
                      }
                      resumeOffset = notification.metrics.pixels
                          .clamp(0, notification.metrics.maxScrollExtent);
                      final values = {
                        'lastChapter': chapterReference,
                        'scrollOffset': '$resumeOffset'
                      };
                      save(() => database.setPreferences(values));
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: readerScroll,
                      padding: const EdgeInsets.fromLTRB(18, 30, 18, 24),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('${book.name} ${chapterIndex + 1}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontFamily: 'SourceSerif4',
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 36),
                            ...chapterContent(context, book, chapter),
                            const SizedBox(height: 24),
                            ChapterCompletionCard(
                                completed: completed,
                                saving: savingCompletion,
                                chapter: '${book.name} ${chapterIndex + 1}',
                                onToggle: () async {
                                  final reference = chapterReference;
                                  setState(() => savingCompletion = true);
                                  await save(() async {
                                    await database.setCompleted(
                                        reference, !completed);
                                    final data = await database.load();
                                    if (mounted) {
                                      setState(() => history = data.history);
                                    }
                                  });
                                  if (mounted) {
                                    setState(() => savingCompletion = false);
                                  }
                                }),
                            const SizedBox(height: 12),
                            TextButton.icon(
                              onPressed: () =>
                                  openVideos(reference: chapterReference),
                              icon: const Icon(Icons.ondemand_video_outlined),
                              label: const Text(
                                  'Explore this chapter with videos'),
                            ),
                            TextButton(
                                onPressed: () => showCopyright(context),
                                child: const Text('Bible copyright & license')),
                          ]),
                    ),
                  ))))),
      if (!wide)
        SizedBox(width: double.infinity, child: readerDock(context, book)),
    ]);
    if (!wide) {
      return Stack(children: [
        Positioned.fill(child: content),
        if (webController.fullscreen && !readerControlsVisible)
          Positioned(
              top: 12,
              right: 16,
              child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  shape: const CircleBorder(),
                  child: IconButton(
                      tooltip: 'Exit fullscreen reading',
                      onPressed: () async {
                        try {
                          await webController.toggleFullscreen();
                        } catch (_) {
                          if (mounted) {
                            messengerKey.currentState?.showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Press Esc to exit fullscreen.')));
                          }
                        }
                      },
                      icon: const Icon(Icons.fullscreen_exit)))),
      ]);
    }
    return Stack(children: [
      Positioned.fill(child: content),
      if (webController.fullscreen && !readerControlsVisible)
        Positioned(
            top: 12,
            right: 16,
            child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                shape: const CircleBorder(),
                child: IconButton(
                    tooltip: 'Exit fullscreen reading',
                    onPressed: () async {
                      try {
                        await webController.toggleFullscreen();
                      } catch (_) {
                        if (mounted) {
                          messengerKey.currentState?.showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Press Esc to exit fullscreen.')));
                        }
                      }
                    },
                    icon: const Icon(Icons.fullscreen_exit)))),
      if (webController.isWeb)
        Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
                child: Material(
                    key: const ValueKey('web-reading-controls'),
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    elevation: 3,
                    borderRadius: BorderRadius.circular(36),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          chapterArrow(context,
                              previous: true,
                              enabled: bookIndex > 0 || chapterIndex > 0),
                          if (ChapterAudioController.available(bible!.id)) ...[
                            const SizedBox(width: 12),
                            AudioPlayButton(
                                playing: chapterAudio.playing,
                                loading: chapterAudio.loading,
                                label: audioLabel,
                                onPressed: toggleReaderAudio),
                            const SizedBox(width: 12),
                          ],
                          chapterArrow(context,
                              previous: false,
                              enabled: bookIndex < bible!.books.length - 1 ||
                                  chapterIndex < book.chapters.length - 1),
                        ])))))
      else ...[
        Positioned(
            left: 16,
            bottom: 16,
            child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18),
                child: chapterArrow(context,
                    previous: true,
                    enabled: bookIndex > 0 || chapterIndex > 0))),
        Positioned(
            right: 16,
            bottom: 16,
            child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18),
                child: chapterArrow(context,
                    previous: false,
                    enabled: bookIndex < bible!.books.length - 1 ||
                        chapterIndex < book.chapters.length - 1))),
        if (!readerControlsVisible &&
            ChapterAudioController.available(bible!.id))
          Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                  child: AudioPlayButton(
                      playing: chapterAudio.playing,
                      loading: chapterAudio.loading,
                      label: audioLabel,
                      onPressed: toggleReaderAudio))),
      ],
    ]);
  }

  Widget readerDock(BuildContext context, BibleBook book) {
    final hasAudio = ChapterAudioController.available(bible!.id);
    final navigation = ChapterNavigation(
        label: selectedPassage == null
            ? '${book.name} ${chapterIndex + 1}'
            : bible!.reference(selectedPassage!),
        controlsVisible: readerControlsVisible,
        onPrevious:
            bookIndex > 0 || chapterIndex > 0 ? () => moveChapter(-1) : null,
        onNext: bookIndex < bible!.books.length - 1 ||
                chapterIndex < book.chapters.length - 1
            ? () => moveChapter(1)
            : null,
        onPick: () => pickPassage(context));
    return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: readerControlsVisible
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                : const EdgeInsets.all(8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (hasAudio &&
                  (chapterAudio.playing ||
                      chapterAudio.status == ChapterAudioStatus.paused))
                Align(
                    alignment: Alignment.centerRight,
                    child: Tooltip(
                        message:
                            'Approximate chapter progress, without verse timing. Scrolling manually pauses following.',
                        child: TextButton.icon(
                            onPressed: toggleAudioFollowing,
                            icon: Icon(
                                followAudio && !audioFollowSuspended
                                    ? Icons.sync_rounded
                                    : Icons.vertical_align_center_rounded,
                                size: 18),
                            label: Text(audioFollowSuspended
                                ? 'Resume auto-scroll'
                                : followAudio
                                    ? 'Auto-scroll on'
                                    : 'Auto-scroll off')))),
              Row(children: [
                if (hasAudio) ...[
                  AudioPlayButton(
                      playing: chapterAudio.playing,
                      loading: chapterAudio.loading,
                      label: audioLabel,
                      onPressed: toggleReaderAudio),
                  const SizedBox(width: 8),
                ],
                Expanded(child: navigation),
              ])
            ]),
          ),
        )));
  }

  Widget chapterArrow(BuildContext context,
          {required bool previous, required bool enabled}) =>
      IconButton(
          tooltip: previous ? 'Previous chapter' : 'Next chapter',
          style: IconButton.styleFrom(
              minimumSize: const Size(52, 52),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          onPressed: enabled ? () => moveChapter(previous ? -1 : 1) : null,
          icon: Icon(previous ? Icons.chevron_left : Icons.chevron_right,
              size: 30));

  Future<void> colorPassage(String reference, int? color) {
    final changed = recolorPassage(
        highlights.map((key, value) => MapEntry(key, value.toARGB32())),
        reference,
        color);
    final prior = relatedReferences(reference, highlights.keys);
    return save(
        () => database.transaction(() async {
              for (final key in prior) {
                await database.setHighlight(key, null);
              }
              for (final entry in changed.entries) {
                if (highlights[entry.key]?.toARGB32() != entry.value ||
                    prior.contains(entry.key)) {
                  await database.setHighlight(entry.key, entry.value);
                }
              }
            }), () {
      highlights
        ..clear()
        ..addAll(changed.map((key, value) => MapEntry(key, Color(value))));
    });
  }

  Future<void> showVerseActions(BuildContext context, String verse) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        constraints: BoxConstraints(
            maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * .9),
        builder: (sheetContext) => VerseActionsPanel(
            reference: bible!.reference(verse),
            translation: bible!.abbreviation,
            preview: bible!.verse(verse).text,
            highlight: verseHighlight(verse),
            onHighlight: (color) async {
              await colorPassage(verse, color?.toARGB32());
              if (sheetContext.mounted && saveError == null) {
                Navigator.pop(sheetContext);
              }
            },
            actions: [
              ListTile(
                leading: const Icon(Icons.ondemand_video_outlined),
                title: const Text('Explore with videos'),
                subtitle: const Text('Search this reference on YouTube'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  openVideos(reference: verse);
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark_outline),
                title: Text(
                  (verse.contains('-')
                          ? saved.contains(verse)
                          : relatedReferences(verse, saved).isNotEmpty)
                      ? 'Remove bookmark'
                      : verse.contains('-')
                          ? 'Bookmark selection'
                          : 'Bookmark verse',
                ),
                onTap: () async {
                  final related = verse.contains('-')
                      ? [if (saved.contains(verse)) verse]
                      : relatedReferences(verse, saved);
                  final add = related.isEmpty;
                  await save(
                      () => database.transaction(() async {
                            if (add) {
                              await database.setBookmark(verse, true);
                            } else {
                              for (final reference in related) {
                                await database.setBookmark(reference, false);
                              }
                            }
                          }), () {
                    if (add) {
                      saved.add(verse);
                    } else {
                      saved.removeAll(related);
                    }
                  });
                  if (sheetContext.mounted && saveError == null) {
                    Navigator.pop(sheetContext);
                  }
                },
              ),
              ListTile(
                  leading: const Icon(Icons.psychology_outlined),
                  title: const Text('Memorize passage'),
                  onTap: () {
                    final edition = selectedBible;
                    Navigator.pop(sheetContext);
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => MemoryPage(
                            database: database,
                            bible: edition,
                            initialReference: verse)));
                  }),
              for (final reference in relatedReferences(verse, notes.keys))
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title:
                      Text('Edit reflection · ${bible!.reference(reference)}'),
                  subtitle: Text(
                      'Created in ${translationNameFor(noteTranslations[reference] ?? 'cebocb')}'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    annotate(reference);
                  },
                ),
              ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: const Text('Share passage'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    final selection = GrowthEntry.create(
                        kind: 'session',
                        title: 'Scripture',
                        translation: bible!.id,
                        reference: verse);
                    final related = relatedReferences(verse, notes.keys);
                    selection.reflection = related
                        .map((reference) => notes[reference]!)
                        .join('\n\n');
                    previewGrowthShare(context, selectedBible, selection,
                        resolve: null);
                  }),
              ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Study notes'),
                  subtitle:
                      const Text('Tyndale · English · saved after opening'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showStudyNotes(context, bible!, database, verse);
                  }),
              if (!notes.containsKey(verse))
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title:
                      Text(webController.isWeb ? 'Note' : 'Write a reflection'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    annotate(verse);
                  },
                ),
            ]),
      );

  Widget verseTile(String verse) => Builder(
        builder: (context) => Padding(
          key: verseAnchors.putIfAbsent(verse, () => GlobalKey()),
          padding: const EdgeInsets.only(bottom: 4),
          child: InkWell(
            key: ValueKey('verse-$verse'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => showVerseActions(context, verse),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(
                border: verse == focusedVerse ||
                        (selectedPassage != null &&
                            Bible.overlaps(selectedPassage!, verse))
                    ? Border.all(
                        color: Theme.of(context).colorScheme.primary, width: 2)
                    : null,
                color: selectedPassage != null &&
                        Bible.overlaps(selectedPassage!, verse)
                    ? Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withAlpha(180)
                    : verseHighlight(verse)?.withAlpha(65),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${bible!.verse(verse).number}  ',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.primary,
                            fontFamily: 'sans-serif',
                          ),
                        ),
                        ...scriptureSpans(context, bible!.verse(verse)),
                        if (bible!
                                .verse(verse)
                                .readingFormat
                                ?.notes
                                .isNotEmpty ??
                            false)
                          WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: IconButton(
                                  key: ValueKey('translation-footnotes-$verse'),
                                  tooltip: 'Translation footnotes',
                                  iconSize: 17,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      showTranslationFootnotes(verse),
                                  icon: const Icon(
                                      Icons.chat_bubble_outline_rounded))),
                        if (relatedReferences(verse, notes.keys).isNotEmpty)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: IconButton(
                              key: ValueKey('verse-note-$verse'),
                              tooltip: 'Open note',
                              iconSize: 18,
                              visualDensity: VisualDensity.compact,
                              color: Theme.of(context).colorScheme.primary,
                              onPressed: () {
                                final references =
                                    relatedReferences(verse, notes.keys);
                                if (references.length == 1) {
                                  annotate(references.first);
                                } else {
                                  showVerseActions(context, verse);
                                }
                              },
                              icon: const Icon(Icons.sticky_note_2_outlined),
                            ),
                          ),
                      ],
                    ),
                    style: TextStyle(
                      fontFamily: 'SourceSerif4',
                      fontSize: fontSize,
                      height: 1.7,
                    ),
                  ),
                  if (relatedReferences(verse, saved).isNotEmpty)
                    const Icon(Icons.bookmark, size: 16),
                ],
              ),
            ),
          ),
        ),
      );

  Widget library(BuildContext context) {
    final references = {...saved, ...notes.keys, ...highlights.keys}.toList()
      ..sort();
    return centered(
      ListView(
        padding: const EdgeInsets.all(28),
        children: [
          Text(
            'Your reflections',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          Card(
              child: ListTile(
                  leading: const Icon(Icons.spa_outlined),
                  title: const Text('My time with God & prayers'),
                  subtitle: const Text(
                      'Guided sessions, drafts, and your prayer journal'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: openGrowthPage)),
          const SizedBox(height: 16),
          Card(
              child: ListTile(
                  leading: const Icon(Icons.psychology_outlined),
                  title: const Text('Verse memorization'),
                  subtitle: Text(
                      'Practice and review in ${selectedBible.abbreviation}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => MemoryPage(
                              database: database, bible: selectedBible))))),
          const SizedBox(height: 16),
          if (references.isEmpty)
            const Text(
              'A space for the words you want to return to. Tap a verse in the reader to begin.',
            ),
          for (final verse in references) ...[
            Text(
              '${selectedBible.reference(verse)} · ${selectedBible.abbreviation}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            verseTile(verse),
          ],
        ],
      ),
    );
  }

  Widget settings(BuildContext context) => centered(
        ListView(
          padding: const EdgeInsets.all(28),
          children: [
            Text(
              'Make room for reflection',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 24),
            if (focusAvailable)
              ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Focus Mode'),
                  subtitle: const Text('Read before opening selected apps'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: openFocusPage),
            ListTile(
              leading: const Icon(Icons.translate),
              title: const Text('Bible translations'),
              subtitle: Text(
                  '${selectedBible.abbreviation} · ${selectedBible.language}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => manageTranslations(context),
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text('Backup & restore'),
              subtitle:
                  const Text('Export or restore your personal reading data'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => manageBackups(context),
            ),
            ListTile(
              leading: const Icon(Icons.headphones_outlined),
              title: const Text('Audio narration'),
              subtitle: const Text('WEB & BSB · Internet required'),
              trailing: const Icon(Icons.info_outline),
              onTap: () => audioInfo(context),
            ),
            SwitchListTile(
                secondary: const Icon(Icons.unfold_more_rounded),
                title: const Text('Follow audio'),
                subtitle: const Text(
                    'Scroll with chapter playback. Approximate timing; manual scrolling pauses following.'),
                value: followAudio,
                onChanged: (value) {
                  if (value != followAudio) {
                    toggleAudioFollowing(enabled: value);
                  }
                }),
            SwitchListTile(
              title: const Text('Dark theme'),
              value: dark,
              onChanged: (value) =>
                  updatePreference('dark', '$value', () => dark = value),
            ),
            const ListTile(title: Text('Reading font size')),
            Slider(
              label: '${fontSize.round()}',
              value: fontSize,
              min: 16,
              max: 32,
              divisions: 16,
              onChanged: (value) => updatePreference(
                  'fontSize', '$value', () => fontSize = value),
            ),
            Text(
              'Pause. Reflect. Grow.',
              style: TextStyle(fontFamily: 'SourceSerif4', fontSize: fontSize),
            ),
            const SizedBox(height: 32),
            TextButton(
              onPressed: () =>
                  showLicensePage(context: context, applicationName: 'SELAH'),
              child: const Text('Font & app licenses'),
            ),
            TextButton(
              onPressed: () => showCopyright(context),
              child: const Text('Bible copyright & license'),
            ),
            const Text(
              'English interface · Complete Cebuano Bible included\nNo account required.\nNotes, bookmarks, highlights, preferences, progress, and history are saved locally. Use Backup & restore to keep a copy outside the app. Clearing app or browser site data removes local records.',
            ),
          ],
        ),
      );
}
