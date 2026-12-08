import 'verse_playback_base.dart';
import 'verse_playback_stub.dart'
    if (dart.library.js_interop) 'verse_playback_web.dart' as platform;
export 'verse_playback_base.dart';

VersePlayback createVersePlayback() => platform.createVersePlayback();
