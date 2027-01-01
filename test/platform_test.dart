import 'dart:io';

import 'package:bitsxlamarato_frontend_2025/platform/platform_stub.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

/// Any of these outside the two files below breaks the Android build.
void main() {
  test('web libraries are imported only by the two web files', () {
    final webImport = RegExp(
      r'''^\s*(import|export)\s+['"](dart:(html|js)|package:web/)''',
      multiLine: true,
    );
    final importers = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => webImport.hasMatch(f.readAsStringSync()))
        .map((f) => f.path.replaceAll(r'\', '/'))
        .toList()
      ..sort();

    expect(importers, [
      'lib/features/screens/micro/web_audio_recorder_web.dart',
      'lib/platform/platform_web.dart',
    ]);
  });

  test('signing out removes the report files and voice pieces of a phone',
      () async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    final folder = await Directory.systemTemp.createTemp('ns_test');
    addTearDown(() => folder.delete(recursive: true));
    final before = tempFolder;
    tempFolder = () async => folder;
    addTearDown(() => tempFolder = before);
    const gone = ['informe_Nom_Prova.pdf', 'chunk_1700000000000.webm'];
    const kept = ['informe.txt', 'other.pdf'];
    for (final name in [...gone, ...kept]) {
      File('${folder.path}/$name').writeAsStringSync('x');
    }

    await SessionManager.logout();
    // Not awaited by the sign-out itself.
    await Future<void>.delayed(const Duration(milliseconds: 200));

    final left = folder.listSync().map((f) => f.uri.pathSegments.last).toList()
      ..sort();
    expect(left, kept);
  });
}
