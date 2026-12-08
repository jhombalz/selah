import 'package:flutter/foundation.dart';

class VersePlayback extends ChangeNotifier {
  bool get supported => false;
  bool playing = false, paused = false;
  String? error;
  void play(String text, String language) {}
  void pause() {}
  void resume() {}
  void stop() {}
}
