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

bool _keepsLinks = false;

/// A link in the semantics tree has an address, so that a screen reader knows
/// it as one. The app opens it itself: the browser must not as well.
void keepSemanticLinksInApp() {
  if (_keepsLinks) return;
  _keepsLinks = true;
  web.document.addEventListener(
      'click',
      ((web.Event event) {
        final target = event.target as web.Element?;
        if (target?.closest('flt-semantics-host a[href^="#/"]') != null) {
          event.preventDefault();
        }
      }).toJS,
      true.toJS);
}

/// A browser keeps no temporary files of this app.
Future<void> deleteTempFiles() async {}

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
