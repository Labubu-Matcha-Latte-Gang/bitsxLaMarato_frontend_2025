import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

web.MediaQueryList get _motionQuery =>
    web.window.matchMedia('(prefers-reduced-motion: reduce)');

bool get reducedMotion => _motionQuery.matches;

/// Returns the function that stops listening.
void Function() onReducedMotionChange(void Function() callback) {
  final query = _motionQuery;
  final listener = ((web.Event _) => callback()).toJS;
  query.addEventListener('change', listener);
  return () => query.removeEventListener('change', listener);
}

void setHtmlLang(String lang) =>
    web.document.documentElement?.setAttribute('lang', lang);

/// Says on the page whether the app is calm, so a browser test can read it.
void setHtmlCalm(bool calm) =>
    web.document.documentElement?.setAttribute('data-calm', '$calm');

// Storage can be switched off in the browser, and then every access throws.
String? sessionGet(String key) {
  try {
    return web.window.sessionStorage.getItem(key);
  } catch (_) {
    return null;
  }
}

void sessionSet(String key, String? value) {
  try {
    value == null
        ? web.window.sessionStorage.removeItem(key)
        : web.window.sessionStorage.setItem(key, value);
  } catch (_) {}
}

/// Downloads the file under [name].
Future<void> saveFile(String name, Uint8List bytes, String mime) async {
  final url = web.URL.createObjectURL(
      web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime)));
  web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..click();
  // The download may still be reading the URL when click() returns.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}
