import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/demo never imports api_service, dart:io or constructs http.Client',
      () {
    final clientCtor = RegExp(r'\b(?:Io|Browser)?Client\(');
    final files = Directory('lib/demo')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    expect(files, isNotEmpty);
    for (final file in files) {
      final src = file.readAsStringSync();
      final path = file.path.replaceAll(r'\', '/');
      expect(src, isNot(contains('api_service.dart')), reason: path);
      expect(src, isNot(contains('dart:io')), reason: path);
      expect(clientCtor.hasMatch(src), isFalse, reason: path);
    }
  });
}
