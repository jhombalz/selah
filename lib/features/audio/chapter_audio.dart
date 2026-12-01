import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../data/book_names.dart';

enum ChapterAudioStatus { idle, loading, playing, paused, error }

class RecordedAudioCatalog {
  final Map<String, Uri> chapters;
  final String narrator, source, license, editionNote;
  final String translation;
  final Map<String, RecordedAudioCatalog> alternatives;
  const RecordedAudioCatalog(
      this.chapters, this.narrator, this.source, this.license, this.editionNote,
      {this.translation = 'web', this.alternatives = const {}});
  static Future<RecordedAudioCatalog> load() async {
    final editions = <String, RecordedAudioCatalog>{};
    for (final id in ['web', 'bsb', 'mbbceb99', 'mbb05', 'nlt']) {
      editions[id] = RecordedAudioCatalog.fromJson(
          jsonDecode(await rootBundle.loadString('assets/audio/$id.json'))
              as Map<String, dynamic>);
    }
    final web = editions['web']!;
    return RecordedAudioCatalog(
        web.chapters, web.narrator, web.source, web.license, web.editionNote,
        alternatives: {
          'bsb': editions['bsb']!,
          'mbbceb99': editions['mbbceb99']!,
          'mbb05': editions['mbb05']!,
          'nlt': editions['nlt']!
        });
  }

  factory RecordedAudioCatalog.fromJson(Map<String, dynamic> json) {
    final translation = json['translation'] as String;
    if (translation != 'web' &&
        translation != 'bsb' &&
        translation != 'mbbceb99' &&
        translation != 'mbb05' &&
        translation != 'nlt') {
      throw const FormatException('Unexpected audio edition.');
    }
    final chapters = <String, Uri>{};
    for (final entry in (json['chapters'] as Map<String, dynamic>).entries) {
      final uri = Uri.parse(entry.value as String);
      if (!RegExp(r'^\w+\.\d+$').hasMatch(entry.key) ||
          uri.scheme != 'https' ||
          uri.host !=
              (translation == 'web'
                  ? 'www.publicdomainaudiobibles.com'
                  : translation == 'mbbceb99' || translation == 'mbb05'
                      ? 'archive.org'
                      : translation == 'nlt'
                          ? 'content.swncdn.com'
                          : 'openbible.com') ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment ||
          (translation == 'bsb' && !uri.path.startsWith('/audio/souer/')) ||
          (translation == 'nlt' &&
              !RegExp(r'^/biblestudytools/audio/nlt-mp3/\d{2}_[a-z0-9]+_\d{3}\.mp3$')
                  .hasMatch(uri.path)) ||
          (translation == 'mbbceb99' &&
              !RegExp(r'^/download/cebuanobiblemp3/B\d{2}___\d{2}_[A-Za-z0-9_]+_N2CEBRPV\.mp3$')
                  .hasMatch(uri.path)) ||
          (translation == 'mbb05' &&
              !RegExp(r'^/download/tagalogbibleaudio/B\d{2}___\d{2}_[A-Za-z0-9_]+_N2TGLMBB\.mp3$')
                  .hasMatch(uri.path)) ||
          !uri.path.endsWith('.mp3')) {
        throw const FormatException('Invalid audio chapter mapping.');
      }
      chapters[entry.key] = uri;
    }
    return RecordedAudioCatalog(
        chapters,
        json['narrator'] as String,
        json['source'] as String,
        json['license'] as String,
        json['editionNote'] as String,
        translation: translation);
  }
  Uri? chapter(String translation, String book, int chapter) =>
      translation == this.translation
          ? chapters['$book.$chapter']
          : alternatives[translation]?.chapter(translation, book, chapter);
}

class AudioSignal {
  final Uri? source;
  final bool playing, loading, completed, failed;
  final Duration? position, duration;
  final bool progressOnly;
  const AudioSignal(
      {this.playing = false,
      this.loading = false,
      this.completed = false,
      this.failed = false,
      this.position,
      this.duration,
      this.progressOnly = false,
      this.source});
}

abstract class ChapterAudioBackend {
  Stream<AudioSignal> get signals;
  Future<void> load(Uri url);
  Future<void> play();
  Future<void> pause();
  Future<void> rewind();
  Future<void> stop();
  Future<void> dispose();
}

/// Speak bounded chunks so Android input limits cannot truncate long chapters.
/// Word-boundary progress drives following and resumes near the paused word.
class DeviceSpeechBackend implements ChapterAudioBackend {
  final FlutterTts tts;
  final events = StreamController<AudioSignal>.broadcast();
  DeviceSpeechBackend({FlutterTts? engine}) : tts = engine ?? FlutterTts();
  List<String> chunks = [];
  int cursor = 0, generation = 0;
  int wordOffset = 0;
  bool disposed = false;
  double speed = 1;
  Future<void> setSpeed(double value) async {
    speed = value.clamp(.75, 1.5);
    // Android's plugin maps 0.5 to normal; Web Speech uses 1.0 directly.
    await tts.setSpeechRate(kIsWeb ? speed : speed / 2);
  }

  @override
  Stream<AudioSignal> get signals => events.stream;
  void emit(AudioSignal signal) {
    if (!disposed) events.add(signal);
  }

  static List<String> splitText(String text) {
    final chunks = <String>[];
    var chunk = '';
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      if (chunk.length + word.length > 500 && chunk.isNotEmpty) {
        chunks.add(chunk);
        chunk = '';
      }
      chunk = chunk.isEmpty ? word : '$chunk $word';
    }
    if (chunk.isNotEmpty) chunks.add(chunk);
    return chunks;
  }

  @override
  Future<void> load(Uri url) async {
    chunks = splitText(url.data!.contentAsString());
    cursor = 0;
    wordOffset = 0;
    if (chunks.isEmpty) throw StateError('No chapter text');
    await tts.awaitSpeakCompletion(true);
    final language = url.data!.parameters['language'] ?? 'en-US';
    var ready = await tts.setLanguage(language) == 1;
    if (!ready && language == 'fil-PH') {
      ready = await tts.setLanguage('tl-PH') == 1;
    }
    if (!ready) {
      throw StateError('Requested speech voice unavailable');
    }
    await setSpeed(speed);
  }

  @override
  Future<void> play() async {
    final run = ++generation;
    while (!disposed && run == generation && cursor < chunks.length) {
      final chunk = chunks[cursor];
      final offset = wordOffset.clamp(0, chunk.length);
      final spoken = chunk.substring(offset);
      final preceding =
          chunks.take(cursor).fold<int>(0, (n, s) => n + s.length);
      final total = chunks.fold<int>(0, (n, s) => n + s.length);
      tts.setProgressHandler((text, start, end, word) {
        if (disposed || run != generation || text != spoken) return;
        wordOffset = (offset + start).clamp(0, chunk.length);
        emit(AudioSignal(
            progressOnly: true,
            position: Duration(milliseconds: preceding + wordOffset),
            duration: Duration(milliseconds: total)));
      });
      emit(AudioSignal(
          progressOnly: true,
          position: Duration(milliseconds: preceding + offset),
          duration: Duration(milliseconds: total)));
      final result = await tts.speak(spoken);
      if (disposed || run != generation) return;
      if (result != 1) throw StateError('Speech playback failed');
      cursor++;
      wordOffset = 0;
    }
    if (!disposed && run == generation) {
      emit(const AudioSignal(completed: true));
    }
  }

  @override
  Future<void> pause() async {
    generation++;
    await tts.stop();
  }

  @override
  Future<void> rewind() async {
    await stop();
  }

  @override
  Future<void> stop() async {
    generation++;
    cursor = 0;
    wordOffset = 0;
    await tts.stop();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await stop();
    await events.close();
  }
}

class StreamingAudioBackend implements ChapterAudioBackend {
  String mediaTitle = 'Bible audio';
  String mediaAlbum = 'SELAH';
  final AudioPlayer player;
  final Future<void> Function() configureSession;
  Future<void> _loads = Future.value();
  int _loadGeneration = 0;
  Uri? _source;
  bool _ready = false, _completionDelivered = false;
  final events = StreamController<AudioSignal>.broadcast();
  late final StreamSubscription<PlayerState> states;
  late final StreamSubscription<PlayerException> errors;
  late final StreamSubscription<Duration> positions;
  late final StreamSubscription<Duration?> durations;
  StreamingAudioBackend(
      {AudioPlayer? audioPlayer, Future<void> Function()? configureSession})
      : player = audioPlayer ?? AudioPlayer(),
        configureSession = configureSession ?? _configureSession {
    states = player.playerStateStream.listen((state) {
      if (!_ready ||
          state.processingState != player.processingState ||
          state.playing != player.playing) {
        return;
      }
      if (state.processingState == ProcessingState.completed) {
        if (_completionDelivered) return;
        _completionDelivered = true;
      }
      events.add(AudioSignal(
        source: _source,
        playing: state.playing,
        loading: state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering,
        completed: state.processingState == ProcessingState.completed,
        position: player.position,
        duration: player.duration,
      ));
    });
    void progress() {
      if (!_ready) return;
      events.add(AudioSignal(
          progressOnly: true,
          source: _source,
          position: player.position,
          duration: player.duration));
    }

    positions = player
        .createPositionStream(
            minPeriod: const Duration(milliseconds: 500),
            maxPeriod: const Duration(milliseconds: 500))
        .listen((_) => progress());
    durations = player.durationStream.listen((_) => progress());
    errors = player.errorStream
        .listen((_) => events.add(AudioSignal(failed: true, source: _source)));
  }
  @override
  Stream<AudioSignal> get signals => events.stream;
  static Future<void> _configureSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
  }

  @override
  Future<void> load(Uri url) {
    final generation = ++_loadGeneration;
    _ready = false;
    _source = null;
    _completionDelivered = false;
    final pending = _loads.then((_) async {
      if (generation != _loadGeneration) return;
      await configureSession();
      if (generation != _loadGeneration) return;
      await player.pause();
      // Clear the previous platform stream, not just its playback position.
      // The app's separate chapter media handler stays active during this load.
      await player.stop();
      if (generation != _loadGeneration) return;
      await player.setLoopMode(LoopMode.off);
      await player.setAudioSource(AudioSource.uri(url),
          initialPosition: Duration.zero);
      if (generation != _loadGeneration) return;
      await player.seek(Duration.zero);
      if (generation != _loadGeneration) return;
      _source = url;
      _ready = true;
    });
    _loads = pending.catchError((Object _) {});
    return pending;
  }

  @override
  Future<void> play() => _ready ? player.play() : Future.value();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> rewind() async {
    _completionDelivered = false;
    await player.seek(Duration.zero);
  }

  @override
  Future<void> stop() async {
    _loadGeneration++;
    _ready = false;
    _source = null;
    await player.stop();
  }

  @override
  Future<void> dispose() async {
    _loadGeneration++;
    _ready = false;
    _source = null;
    await states.cancel();
    await errors.cancel();
    await positions.cancel();
    await durations.cancel();
    await player.dispose();
    await events.close();
  }
}

/// Manual chapter/edition changes invalidate pending loads. Natural completion
/// can request continuation from the reader's canonical chapter order.
class ChapterAudioController extends ChangeNotifier {
  double speechSpeed = 1;
  void Function(String scope)? onCompleted;
  final ChapterAudioBackend Function() backendFactory;
  final ChapterAudioBackend Function() speechBackendFactory;
  final Future<RecordedAudioCatalog> Function() catalogLoader;
  ChapterAudioController(
      {ChapterAudioBackend Function()? backendFactory,
      ChapterAudioBackend Function()? speechBackendFactory,
      Future<RecordedAudioCatalog> Function()? catalogLoader})
      : backendFactory = backendFactory ?? StreamingAudioBackend.new,
        speechBackendFactory = speechBackendFactory ?? DeviceSpeechBackend.new,
        catalogLoader = catalogLoader ?? RecordedAudioCatalog.load;
  ChapterAudioBackend? _backend;
  bool _speechBackend = false;
  StreamSubscription<AudioSignal>? _subscription;
  Future<RecordedAudioCatalog>? _catalog;
  ChapterAudioStatus status = ChapterAudioStatus.idle;
  String? error;
  String? _scope;
  String? get scope => _scope;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  double? get progress => duration.inMicroseconds > 0
      ? (position.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0)
      : null;
  Uri? _loaded;
  bool _completed = false;
  bool _acceptSignals = false;
  bool _disposed = false;
  int _generation = 0;
  Future<void> _stopping = Future.value();

  static bool available(String translation) =>
      translation == 'web' ||
      translation == 'bsb' ||
      translation == 'nlt' ||
      usesSpeech(translation);
  static bool usesFilipinoVoice(String translation) =>
      translation == 'mbbceb99' ||
      translation == 'cebocb' ||
      translation == 'mbb05';
  static const newTestamentBooks = {
    'MAT',
    'MRK',
    'LUK',
    'JHN',
    'ACT',
    'ROM',
    '1CO',
    '2CO',
    'GAL',
    'EPH',
    'PHP',
    'COL',
    '1TH',
    '2TH',
    '1TI',
    '2TI',
    'TIT',
    'PHM',
    'HEB',
    'JAS',
    '1PE',
    '2PE',
    '1JN',
    '2JN',
    '3JN',
    'JUD',
    'REV'
  };
  static bool usesSpeech(String translation, [String? book]) =>
      translation == 'cebocb' ||
      ((translation == 'mbbceb99' || translation == 'mbb05') &&
          !newTestamentBooks.contains(book));
  bool get _speechScope => usesSpeech(
      _scope?.split(':').first ?? '', _scope?.split(':').last.split('.').first);
  bool get playing => status == ChapterAudioStatus.playing;
  bool get loading => status == ChapterAudioStatus.loading;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void _failed() {
    _generation++;
    status = ChapterAudioStatus.error;
    error = _speechScope
        ? 'Text-to-speech could not play. Install or enable ${usesFilipinoVoice(_scope!.split(':').first) ? 'a Filipino/Tagalog' : 'an English'} speech voice in your device or browser, then retry.'
        : 'Audio could not play. Check your internet connection and tap Play to retry.';
    _acceptSignals = false;
    _loaded = null;
    _catalog = null;
    position = Duration.zero;
    duration = Duration.zero;
    if (_backend != null) {
      _stopping = _backend!.stop().catchError((Object _) {});
    }
    _emit();
  }

  ChapterAudioBackend get backend {
    if (_backend == null) {
      _speechBackend = _speechScope;
      _backend = _speechBackend ? speechBackendFactory() : backendFactory();
      _subscription = _backend!.signals.listen((signal) {
        if (_disposed || !_acceptSignals) return;
        if (signal.source != null && signal.source != _loaded) return;
        if (signal.failed) {
          _failed();
          return;
        }
        if (signal.position != null) position = signal.position!;
        if (signal.duration != null) duration = signal.duration!;
        if (signal.progressOnly) {
          _emit();
          return;
        }
        if (signal.completed) {
          if (_completed) return;
          _completed = true;
          status = ChapterAudioStatus.idle;
        } else if (signal.loading) {
          status = ChapterAudioStatus.loading;
        } else {
          status = signal.playing
              ? ChapterAudioStatus.playing
              : ChapterAudioStatus.paused;
        }
        _emit();
        if (signal.completed && _completed && _scope != null) {
          onCompleted?.call(_scope!);
        }
      });
    }
    return _backend!;
  }

  Future<void> toggle(String translation, String book, int chapter,
      {bool continuePlayback = false, String? chapterText}) async {
    if (_disposed) return;
    final scope = '$translation:$book.$chapter';
    if (!available(translation)) {
      await stop();
      return;
    }
    if (loading && _scope == scope) return;
    if (_scope != scope) {
      final natural = continuePlayback && _completed && _scope != null;
      final transition = ++_generation;
      _acceptSignals = false;
      _loaded = null;
      _completed = false;
      position = Duration.zero;
      duration = Duration.zero;
      _scope = scope;
      status = ChapterAudioStatus.loading;
      error = null;
      _emit();
      // A track change is not a stop: keep the Android media session alive.
      if (!natural && _backend != null) {
        _stopping = _backend!.stop().catchError((Object _) {});
      }
      await _stopping;
      if (_disposed || transition != _generation) return;
    }
    if (_backend != null && _speechBackend != usesSpeech(translation, book)) {
      final generation = _generation;
      await _subscription?.cancel();
      final old = _backend!;
      _backend = null;
      await old.dispose();
      if (_disposed || generation != _generation) return;
    }
    if (_disposed) return;
    if (playing) {
      await pause();
      return;
    }
    final generation = ++_generation;
    status = ChapterAudioStatus.loading;
    error = null;
    _acceptSignals = false;
    _emit();
    try {
      await _stopping;
      if (usesSpeech(translation, book) && backend is DeviceSpeechBackend) {
        await (backend as DeviceSpeechBackend).setSpeed(speechSpeed);
        if (_disposed || generation != _generation) return;
      }
      final catalog = usesSpeech(translation, book)
          ? null
          : await (_catalog ??= catalogLoader());
      if (_disposed || generation != _generation) return;
      final url = usesSpeech(translation, book)
          ? (chapterText == null || chapterText.trim().isEmpty
              ? null
              : Uri.dataFromString(chapterText,
                  mimeType: 'text/plain',
                  encoding: utf8,
                  parameters: {
                      'language':
                          usesFilipinoVoice(translation) ? 'fil-PH' : 'en-US'
                    }))
          : catalog!.chapter(translation, book, chapter);
      if (url == null) {
        throw StateError('No verified recording for this chapter.');
      }
      if (_loaded != url) {
        final output = backend;
        if (output is StreamingAudioBackend) {
          const ids = [
            'GEN',
            'EXO',
            'LEV',
            'NUM',
            'DEU',
            'JOS',
            'JDG',
            'RUT',
            '1SA',
            '2SA',
            '1KI',
            '2KI',
            '1CH',
            '2CH',
            'EZR',
            'NEH',
            'EST',
            'JOB',
            'PSA',
            'PRO',
            'ECC',
            'SNG',
            'ISA',
            'JER',
            'LAM',
            'EZK',
            'DAN',
            'HOS',
            'JOL',
            'AMO',
            'OBA',
            'JON',
            'MIC',
            'NAM',
            'HAB',
            'ZEP',
            'HAG',
            'ZEC',
            'MAL',
            'MAT',
            'MRK',
            'LUK',
            'JHN',
            'ACT',
            'ROM',
            '1CO',
            '2CO',
            'GAL',
            'EPH',
            'PHP',
            'COL',
            '1TH',
            '2TH',
            '1TI',
            '2TI',
            'TIT',
            'PHM',
            'HEB',
            'JAS',
            '1PE',
            '2PE',
            '1JN',
            '2JN',
            '3JN',
            'JUD',
            'REV'
          ];
          final index = ids.indexOf(book);
          output.mediaTitle =
              '${index < 0 ? book : englishBookNames[index]} $chapter';
          output.mediaAlbum = '${translation.toUpperCase()} • Bible';
        }
        await backend.load(url).timeout(const Duration(seconds: 25));
        if (_disposed || generation != _generation) return;
        _loaded = url;
        _completed = false;
      } else if (_completed) {
        position = Duration.zero;
        await backend.rewind();
        _completed = false;
      }
      if (_disposed || generation != _generation) return;
      _acceptSignals = true;
      status = ChapterAudioStatus.playing;
      _emit();
      unawaited(backend.play().catchError((Object _) {
        if (!_disposed && generation == _generation) _failed();
      }));
    } catch (_) {
      if (!_disposed && generation == _generation) _failed();
    }
  }

  Future<void> pause() async {
    if (_disposed || (!playing && !loading)) return;
    final buffering = loading;
    final generation = ++_generation;
    _acceptSignals = false;
    status = ChapterAudioStatus.paused;
    _emit();
    try {
      if (buffering) {
        _loaded = null;
        _stopping =
            _backend?.stop().catchError((Object _) {}) ?? Future.value();
        await _stopping;
      } else {
        await backend.pause();
      }
    } catch (_) {
      if (!_disposed && generation == _generation) _failed();
    }
  }

  Future<void> stop() {
    _generation++;
    _acceptSignals = false;
    _scope = null;
    _loaded = null;
    _completed = false;
    position = Duration.zero;
    duration = Duration.zero;
    status = ChapterAudioStatus.idle;
    error = null;
    _emit();
    if (_backend != null) {
      _stopping = _backend!.stop().catchError((Object _) {});
    }
    return _stopping;
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_subscription?.cancel() ?? Future.value());
    if (_backend != null) {
      unawaited(_backend!.dispose().catchError((Object _) {}));
    }
    super.dispose();
  }
}
