import 'package:flutter/foundation.dart';

class WebAppController extends ChangeNotifier {
  bool get isWeb => false;
  bool get supportsFullscreen => false;
  bool get fullscreen => false;
  Future<void> toggleFullscreen() async {}
}
