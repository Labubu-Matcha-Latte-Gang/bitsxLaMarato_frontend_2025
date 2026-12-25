import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sudoku_easy.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

const _puzzle =
    '690170000350040100802360704000000908940000005000590630260050087081006490073082010';
const _solution =
    '694175823357248169812369754135627948946813275728594631269451387581736492473982516';

void main() {
  testWidgets('a finished Sudoku reports the time played', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The old board is 4 px wider than its frame; not what this test is about.
    final report = FlutterError.onError!;
    FlutterError.onError = (d) {
      if (!'${d.exception}'.contains('overflowed')) report(d);
    };
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    await SessionManager.saveToken('token');
    Map<String, dynamic>? sent;
    ApiService.configure(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/activity/complete')) {
          sent = json.decode(request.body) as Map<String, dynamic>;
        }
        return http.Response('{}', 500);
      }),
    );

    await tester.pumpWidget(
      const MaterialApp(home: SudokuEasyPage(activityId: 'an-id')),
    );
    await tester.pump();

    // The game reads the real clock, which pump() does not advance.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));

    final cells = find.byWidgetPredicate(
      (w) => w is GestureDetector && w.child is Container && w.onTap != null,
    );
    expect(cells, findsNWidgets(81));
    for (var i = 0; i < 81; i++) {
      if (_puzzle[i] != '0') continue;
      await tester.tap(cells.at(i));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, _solution[i]));
      await tester.pump();
    }
    await tester.tap(find.text('Check'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Acceptar'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }

    FlutterError.onError = report;
    expect(sent, isNotNull);
    expect(sent!['seconds_to_finish'], greaterThanOrEqualTo(3));
  });
}
