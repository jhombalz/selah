import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'web_app_controller_base.dart';

WebAppController createWebAppController() => BrowserAppController();

class BrowserAppController extends WebAppController {
  late final JSFunction listener;
  BrowserAppController() {
    listener = ((web.Event _) {
      notifyListeners();
    }).toJS;
    web.document.addEventListener('fullscreenchange', listener);
  }
  @override
  bool get isWeb => true;
  @override
  bool get supportsFullscreen => web.document.fullscreenEnabled;
  @override
  bool get fullscreen => web.document.fullscreenElement != null;
  @override
  Future<void> toggleFullscreen() async {
    if (!supportsFullscreen) {
      throw StateError('Fullscreen is unavailable in this browser.');
    }
    if (fullscreen) {
      await web.document.exitFullscreen().toDart;
    } else {
      await web.document.documentElement!.requestFullscreen().toDart;
    }
  }

  @override
  void dispose() {
    web.document.removeEventListener('fullscreenchange', listener);
    super.dispose();
  }
}
