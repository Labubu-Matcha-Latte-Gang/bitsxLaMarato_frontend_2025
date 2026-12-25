import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
}
