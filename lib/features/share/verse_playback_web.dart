import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'verse_playback_base.dart';

@JS('window.speechSynthesis')
external JSAny? get _speech;

VersePlayback createVersePlayback() => BrowserVersePlayback();

class BrowserVersePlayback extends VersePlayback {
  web.SpeechSynthesisUtterance? _utterance;
  int _generation = 0;
  bool _disposed = false;
  @override
  bool get supported => _speech != null;
  @override
  void play(String text, String language) {
    if (_disposed || !supported || text.trim().isEmpty) return;
    stop();
    final run = ++_generation;
    try {
      final utterance = web.SpeechSynthesisUtterance(text)
        ..lang = language
        ..rate = 1;
      final voices = web.window.speechSynthesis.getVoices().toDart;
      final prefix = language.split('-').first.toLowerCase();
      final matching = voices
          .where((voice) =>
              voice.lang.toLowerCase().startsWith(prefix) ||
              (prefix == 'fil' && voice.lang.toLowerCase().startsWith('tl')))
          .toList();
      if (matching.isNotEmpty) utterance.voice = matching.first;
      utterance.onend = ((web.Event _) {
        if (_disposed || run != _generation) return;
        _utterance = null;
        playing = false;
        paused = false;
        notifyListeners();
      }).toJS;
      utterance.onerror = ((web.Event _) {
        if (_disposed || run != _generation) return;
        _utterance = null;
        playing = false;
        paused = false;
        error =
            'The browser could not read this verse. Check the available voices and try again.';
        notifyListeners();
      }).toJS;
      _utterance = utterance;
      error = null;
      playing = true;
      paused = false;
      // Called directly by the Play button to retain the browser user gesture.
      web.window.speechSynthesis.speak(utterance);
      notifyListeners();
    } catch (_) {
      _utterance = null;
      playing = false;
      paused = false;
      error = 'Speech playback is unavailable in this browser.';
      notifyListeners();
    }
  }

  @override
  void pause() {
    if (!playing || _utterance == null) return;
    web.window.speechSynthesis.pause();
    playing = false;
    paused = true;
    notifyListeners();
  }

  @override
  void resume() {
    if (!paused || _utterance == null) return;
    web.window.speechSynthesis.resume();
    playing = true;
    paused = false;
    notifyListeners();
  }

  @override
  void stop() {
    _generation++;
    if (_utterance != null && supported) web.window.speechSynthesis.cancel();
    _utterance = null;
    playing = false;
    paused = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    super.dispose();
  }
}
