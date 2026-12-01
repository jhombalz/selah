import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:selah/features/audio/chapter_audio.dart';

// Models a platform retaining decoded audio until explicitly unloaded.
class RetainingPlayer extends Fake implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast(sync: true);
  Uri? buffered, audible;
  bool isPlaying = false;
  ProcessingState processing = ProcessingState.idle;
  Duration at = Duration.zero;
  Completer<void>? pendingLoad;
  final loads = <Uri>[];
  void emit(ProcessingState value) {
    processing = value;
    states.add(PlayerState(isPlaying, value));
  }

  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Stream<PlayerException> get errorStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<Duration> createPositionStream(
          {int steps = 800,
          Duration minPeriod = const Duration(milliseconds: 200),
          Duration maxPeriod = const Duration(milliseconds: 200)}) =>
      const Stream.empty();
  @override
  Duration get position => at;
  @override
  Duration? get duration => const Duration(minutes: 3);
  @override
  bool get playing => isPlaying;
  @override
  ProcessingState get processingState => processing;
  @override
  Future<void> pause() async {
    isPlaying = false;
  }

  @override
  Future<void> stop() async {
    isPlaying = false;
    buffered = null;
    audible = null;
    emit(ProcessingState.idle);
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {}
  @override
  Future<Duration?> setAudioSource(AudioSource source,
      {bool preload = true,
      int? initialIndex,
      Duration? initialPosition}) async {
    final url = (source as UriAudioSource).uri;
    loads.add(url);
    await pendingLoad?.future;
    buffered ??= url;
    at = initialPosition ?? Duration.zero;
    emit(ProcessingState.ready);
    return duration;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    at = position ?? Duration.zero;
  }

  @override
  Future<void> play() async {
    audible = buffered;
    isPlaying = true;
    emit(ProcessingState.ready);
  }

  @override
  Future<void> dispose() async {
    await states.close();
  }
}

void main() {
  final first = Uri.parse(
      'https://content.swncdn.com/biblestudytools/audio/nlt-mp3/01_ge_001.mp3');
  final second = Uri.parse(
      'https://content.swncdn.com/biblestudytools/audio/nlt-mp3/01_ge_002.mp3');
  test(
      'Chapter handoff unloads old buffered audio before playing the new source',
      () async {
    final player = RetainingPlayer();
    final backend = StreamingAudioBackend(
        audioPlayer: player, configureSession: () async {});
    addTearDown(backend.dispose);
    await backend.load(first);
    await backend.play();
    expect(player.audible, first);
    player.emit(ProcessingState.completed);
    await backend.load(second);
    await backend.play();
    expect(player.audible, second);
    expect(player.position, Duration.zero);
    final events = <AudioSignal>[];
    final sub = backend.signals.listen(events.add);
    // A queued event from the completed track must not complete the new one.
    player.states.add(PlayerState(true, ProcessingState.completed));
    await Future<void>.delayed(Duration.zero);
    expect(events.where((event) => event.completed), isEmpty);
    await sub.cancel();
  });

  test('A stopped or superseded load cannot become playable after it finishes',
      () async {
    final player = RetainingPlayer()..pendingLoad = Completer<void>();
    final backend = StreamingAudioBackend(
        audioPlayer: player, configureSession: () async {});
    addTearDown(backend.dispose);
    final oldLoad = backend.load(first);
    await Future<void>.delayed(Duration.zero);
    final nextLoad = backend.load(second);
    player.pendingLoad!.complete();
    await oldLoad;
    await nextLoad;
    await backend.play();
    expect(player.audible, second);
    player.pendingLoad = Completer<void>();
    final cancelled = backend.load(first);
    await Future<void>.delayed(Duration.zero);
    await backend.stop();
    player.pendingLoad!.complete();
    await cancelled;
    await backend.play();
    expect(player.audible, isNull);
    expect(player.playing, isFalse);
  });
}
