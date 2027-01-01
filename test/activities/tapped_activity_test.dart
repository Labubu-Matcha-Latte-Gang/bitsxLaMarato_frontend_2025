// A result goes to the activity that was tapped, and the previous version's
// titles still open.
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/activity_row.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/catalogue_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/game_frame.dart';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../utils/test_secure_storage.dart';

Activity _activity(String title, {String type = 'logic', double level = 2}) =>
    Activity(
        id: 'tapped-1',
        title: title,
        description: 'Una activitat.',
        activityType: type,
        difficulty: level);

void main() {
  setUp(() => SessionManager.configure(secureStore: InMemorySecureStore()));
  tearDown(() {
    ApiService.setDemoClient(null);
    return SessionManager.leaveDemo();
  });

  test('titles the registry does not know open as they did before', () {
    String? route(String title, {String type = 'logic', double level = 2}) =>
        CatalogueItem.fromActivity(_activity(title, type: type, level: level))
            .route;

    expect(route('ACTIVITAT - Memory Monuments'),
        '/activities/memory-monuments');
    expect(route('Memory de banderes'), '/activities/memory-animals');
    expect(route('Memory: monument nou'), '/activities/memory-monuments');
    expect(route('Un sudoku fàcil'), '/activities/sudoku?level=easy');
    expect(route('Wordle difícil de tardor'), '/activities/wordle?level=hard');
    expect(route('Sudoku'), isNull);
    expect(route('Classifica', type: 'sorting', level: 3),
        '/activities/sorting?level=std');
    expect(route('Stroop curt'), '/tests/stroop');
    expect(route('Escacs'), isNull);
  });

  testWidgets('the tapped id reaches the route', (tester) async {
    Object? sent;
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      onGenerateRoute: (settings) {
        if (settings.name != '/') sent = settings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => settings.name != '/'
              ? const SizedBox()
              : Scaffold(
                  body: CataloguePage(
                      loadActivities: () async =>
                          [_activity('Memory dels animals')])),
        );
      },
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Memory')); // the family, then the game
    await tester.pumpAndSettle();
    await tester.tap(find.text('Memory Animals'));
    await tester.pumpAndSettle();
    expect(sent, 'tapped-1');
  });

  for (final (arguments, id) in [('tapped-1', 'tapped-1'), (null, 'by-title')]) {
    testWidgets('the result is sent for $id', (tester) async {
      final completed = <Object?>[];
      SessionManager.enterDemo({'user_type': 'patient'});
      ApiService.setDemoClient(MockClient((request) async {
        if (request.method == 'POST') {
          completed.add((jsonDecode(request.body) as Map)['id']);
          return http.Response('{}', 200);
        }
        return http.Response(
            '[{"id":"by-title","title":"Memory Animals"}]', 200);
      }));
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(name: '/', arguments: arguments),
          builder: (_) => Builder(
            builder: (context) => TextButton(
              onPressed: () => showGameResult(
                context,
                kind: GameResultKind.sorting,
                activity: 'Memory Animals',
                score: 5,
                seconds: 10,
                title: 'Fet',
                message: 'Fet.',
              ),
              child: const Text('acaba'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('acaba'));
      await tester.pumpAndSettle();
      expect(completed, [id]);
    });
  }
}
