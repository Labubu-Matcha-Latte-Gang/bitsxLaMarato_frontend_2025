// What the app needs from the browser, with a stand-in for Android and the VM.
export 'platform_stub.dart' if (dart.library.js_interop) 'platform_web.dart';
