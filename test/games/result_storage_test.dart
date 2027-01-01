import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/result_sender.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import '../utils/test_secure_storage.dart';

class _BreakingStore extends InMemorySecureStore {
  bool broken = false;

  @override
  Future<String?> read(String key) async {
    if (broken) throw StateError('storage');
    return super.read(key);
  }
}

void main() {
  test('a storage that cannot be read leaves the result to be sent again',
      () async {
    final store = _BreakingStore();
    SessionManager.configure(secureStore: store);
    await SessionManager.saveToken(
        'h.${base64Url.encode(utf8.encode('{"sub":"a"}'))}.s');
    store.broken = true;

    final sender = ResultSender(title: 'Sudoku', score: 8, seconds: 61)
      ..onScreen = () => true;
    await pumpEventQueue();

    expect(sender.value, SendState.failed);
  });
}
