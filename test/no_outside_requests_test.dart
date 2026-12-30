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

/// Old screens that still load something from outside. Each row goes with its file; the last ones in T46.
const _old = {
  'lib/features/screens/landing/landing_page.dart',
  'lib/features/screens/doctor/doctor_patient_detail_page.dart',
  'lib/features/screens/patient/qr_generate_page.dart',
  'lib/features/screens/patient/flashcards.dart',
};

void main() {
  test('only the two service files reach the network', () {
    final found = <String>{};
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart') || _services.contains(path)) continue;
      final pattern = path == _demoClient ? _httpCall : _network;
      if (pattern.hasMatch(file.readAsStringSync())) found.add(path);
    }
    // Equal, not "contains": a row whose file is gone or clean must be taken out of the list.
    expect(found, _old);
  });
}
