import 'web_app_controller_base.dart';
import 'web_app_controller_stub.dart'
    if (dart.library.js_interop) 'web_app_controller_web.dart' as platform;
export 'web_app_controller_base.dart';

WebAppController createWebAppController() => platform.createWebAppController();
