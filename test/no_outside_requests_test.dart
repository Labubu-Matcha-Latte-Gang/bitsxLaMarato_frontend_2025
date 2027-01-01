// The Android app has no content policy, so this test is its only guard: only the two files in _services may talk to the network.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _network = RegExp(
  r'Image\.network|NetworkImage|SvgPicture\.network|\bHttpClient\(|\bWebSocket\b|\bHttpRequest\b|\bfetch\('
  r'|package:google_fonts/|package:http/',
);

/// The only files that make requests; test/demo/no_real_client_test.dart checks each of their functions.
/// Everything else in lib/services goes through ApiService and is checked here like the rest.
const _services = {'lib/services/api_service.dart', 'lib/services/qr_api_service.dart'};

/// The demo client needs the types of package:http, but must not send anything itself.
const _demoClient = 'lib/demo/demo_http_client.dart';
final _httpCall = RegExp(r'\b(Io|Browser)?Client\(|\bhttp\.(get|post|put|patch|delete|head|read|readBytes)\b');

/// Files outside [_services] that load from the network. There is none; never add a row.
const _old = <String>{};

void main() {
  test('only the two service files reach the network', () {
    final found = <String>{};
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart') || _services.contains(path)) continue;
      final pattern = path == _demoClient ? _httpCall : _network;
      if (pattern.hasMatch(file.readAsStringSync())) found.add(path);
    }
    expect(found, _old);
  });
}
