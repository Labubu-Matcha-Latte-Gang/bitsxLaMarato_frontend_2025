import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/auth/auth_page.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    await DemoMode.deactivate();
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    SessionManager.themeDark.value = null;
    ApiService.reset();
    NavigationService.takeMessage();
  });

  tearDown(() async {
    await DemoMode.deactivate();
    ApiService.reset();
  });

  Widget buildAuthApp({
    Brightness brightness = Brightness.dark,
    Map<String, WidgetBuilder>? extraRoutes,
  }) {
    final state = AppState(isDark: brightness == Brightness.dark);
    addTearDown(state.dispose);
    return AppScope(
      state: state,
      child: MaterialApp(
        theme: nsTheme(brightness),
        navigatorKey: NavigationService.navigatorKey,
        initialRoute: '/auth',
        routes: {
          '/auth': (_) => const AuthPage(),
          '/patient': (_) => const Scaffold(body: Text('PATIENT_HOME')),
          '/activities': (_) => const Scaffold(body: Text('ACTIVITIES_HOME')),
          '/doctor': (_) => const Scaffold(body: Text('DOCTOR_HOME')),
          '/': (_) => const Scaffold(body: Text('LANDING_HOME')),
          if (extraRoutes != null) ...extraRoutes,
        },
      ),
    );
  }

  Finder submitButton() => find.widgetWithText(NsButton, 'Inicia sessió');

  testWidgets('field errors appear word for word and focus first invalid field',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(buildAuthApp());
    await tester.pump();

    await tester.tap(submitButton());
    await tester.pump();

    expect(
      find.text('Escriu un email vàlid, com nom@exemple.cat.'),
      findsOneWidget,
    );
    expect(find.text('Escriu la contrasenya.'), findsOneWidget);
    // The focus moved to the field, which reads it. Pressed again with the
    // focus already there, the error is said.
    await tester.pump();
    expect(tester.takeAnnouncements(), isEmpty);
    await tester.tap(submitButton());
    await tester.pump();
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['Escriu un email vàlid, com nom@exemple.cat.']);

    final emailEditable = tester.widget<EditableText>(
      find.descendant(
        of: find.byType(TextField).at(0),
        matching: find.byType(EditableText),
      ),
    );
    expect(emailEditable.focusNode.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField).at(0), 'ana@exemple.cat');
    await tester.tap(submitButton());
    await tester.pump();

    expect(
      find.text('Escriu un email vàlid, com nom@exemple.cat.'),
      findsNothing,
    );
    expect(find.text('Escriu la contrasenya.'), findsOneWidget);

    final passwordEditable = tester.widget<EditableText>(
      find.descendant(
        of: find.byType(TextField).at(1),
        matching: find.byType(EditableText),
      ),
    );
    expect(passwordEditable.focusNode.hasFocus, isTrue);
  });

  testWidgets('button shows progress and disables while request is in flight',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    final completer = Completer<http.Response>();
    var calls = 0;
    ApiService.configure(
      client: MockClient((request) {
        calls++;
        return completer.future;
      }),
    );

    await tester.pumpWidget(buildAuthApp());
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'ana@exemple.cat');
    await tester.enterText(find.byType(TextField).at(1), 'Secret123');
    await tester.tap(submitButton());
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<NsButton>(submitButton()).onPressed, isNull);

    await tester.tap(submitButton());
    await tester.pump();
    expect(calls, 1);

    completer.complete(http.Response('{"message":"Invalid"}', 401));
    await tester.pumpAndSettle();
  });

  testWidgets('server error displays in a live region above the login button',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    ApiService.configure(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/user/login')) {
          return http.Response('{"detail":"nope"}', 401);
        }
        return http.Response('{}', 500);
      }),
    );

    await tester.pumpWidget(buildAuthApp());
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'ana@exemple.cat');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.tap(submitButton());
    await tester.pumpAndSettle();

    const expected = 'Credencials incorrectes.';
    final errorText = find.text(expected);
    expect(errorText, findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);

    final liveSemantics = find.ancestor(
      of: errorText,
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    );
    expect(liveSemantics, findsOneWidget);

    expect(
      tester.getBottomLeft(errorText).dy,
      lessThanOrEqualTo(tester.getTopLeft(submitButton()).dy),
    );
  });

  testWidgets('network error displays Appendix B offline wording',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    ApiService.configure(
      client: MockClient((_) async => throw http.ClientException('offline')),
    );

    await tester.pumpWidget(buildAuthApp());
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'ana@exemple.cat');
    await tester.enterText(find.byType(TextField).at(1), 'Secret123');
    await tester.tap(submitButton());
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No s’ha pogut connectar. Comprova la connexió i torna-ho a provar.',
      ),
      findsOneWidget,
    );
  });

  for (final caseData in [
    (
      userType: 'doctor',
      respondedToday: false,
      expectedScreen: 'DOCTOR_HOME',
    ),
    (
      userType: 'patient',
      respondedToday: false,
      expectedScreen: 'PATIENT_HOME',
    ),
    (
      userType: 'patient',
      respondedToday: true,
      expectedScreen: 'ACTIVITIES_HOME',
    ),
    (
      userType: 'admin',
      respondedToday: false,
      expectedScreen: 'PATIENT_HOME',
    ),
    (
      userType: 'admin',
      respondedToday: true,
      expectedScreen: 'ACTIVITIES_HOME',
    ),
  ]) {
    testWidgets(
        'routes ${caseData.userType} (respondedToday=${caseData.respondedToday}) to ${caseData.expectedScreen}',
        (tester) async {
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;

      ApiService.configure(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/user/login')) {
            return http.Response(
              jsonEncode({
                'access_token': 'real-jwt',
                'already_responded_today': caseData.respondedToday,
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/user')) {
            return http.Response(
              jsonEncode({
                'email': 'u@exemple.cat',
                'name': 'Anna',
                'surname': 'Prova',
                'role': {
                  'role_type': caseData.userType,
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(buildAuthApp());
      await tester.pump();

      await tester.enterText(find.byType(TextField).at(0), 'u@exemple.cat');
      await tester.enterText(find.byType(TextField).at(1), 'Secret123');
      await tester.tap(submitButton());
      await tester.pumpAndSettle();

      expect(find.text(caseData.expectedScreen), findsOneWidget);
    });
  }

  testWidgets('deactivates demo mode before sending login request',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    await DemoMode.activate(role: 'patient');
    expect(DemoMode.isActive, isTrue);
    expect(SessionManager.isDemo, isTrue);

    bool? demoActiveWhenRequested;
    bool? sessionDemoWhenRequested;
    ApiService.configure(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/user/login')) {
          demoActiveWhenRequested = DemoMode.isActive;
          sessionDemoWhenRequested = SessionManager.isDemo;
          return http.Response(
            jsonEncode({
              'access_token': 'real-jwt',
              'already_responded_today': false,
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/user')) {
          return http.Response(
            jsonEncode({
              'email': 'u@exemple.cat',
              'name': 'Anna',
              'surname': 'Prova',
              'role': {'user_type': 'patient'},
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }),
    );

    await tester.pumpWidget(buildAuthApp());
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'u@exemple.cat');
    await tester.enterText(find.byType(TextField).at(1), 'Secret123');
    await tester.tap(submitButton());
    await tester.pumpAndSettle();

    expect(demoActiveWhenRequested, isFalse);
    expect(sessionDemoWhenRequested, isFalse);
    expect(find.text('PATIENT_HOME'), findsOneWidget);
  });

  testWidgets('royal side panel stays dark in light theme and enters demo',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(buildAuthApp(brightness: Brightness.light));
    await tester.pump();

    final panel = tester.widget<NsPanel>(find.byType(NsPanel));
    expect(panel.color, NsColors.dark.royal);

    await tester.tap(find.text('Demo doctor'));
    await tester.pumpAndSettle();
    expect(DemoMode.isActive, isTrue);
    expect(DemoMode.role, 'doctor');
    expect(find.text('DOCTOR_HOME'), findsOneWidget);
  });

  testWidgets('narrow layout side panel uses exact responsive gaps',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final entry in [
      (size: const Size(768, 1024), expectedGap: 12.0),
      (size: const Size(390, 844), expectedGap: 10.0),
      (size: const Size(360, 740), expectedGap: 8.0),
      (size: const Size(844, 390), expectedGap: 8.0),
    ]) {
      tester.view.physicalSize = entry.size;
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(buildAuthApp());
      await tester.pump();

      expect(
        find.text('La demo no demana cap compte i fa servir dades de mostra.'),
        findsNothing,
      );
      final patientRect =
          tester.getRect(find.widgetWithText(NsEntryButton, 'Demo pacient'));
      final doctorRect =
          tester.getRect(find.widgetWithText(NsEntryButton, 'Demo doctor'));
      expect(doctorRect.left - patientRect.right, entry.expectedGap);
    }
  });

  for (final tab in AuthTab.values) {
    testWidgets('${tab.name}: says that only the demo works', (tester) async {
      await pumpAtSizes(
        tester,
        () => AuthPage(initialTab: tab),
        act: () async => expect(
          find.textContaining('Només funciona la demo'),
          findsOneWidget,
        ),
      );
    });
  }

  testWidgets('AuthPage fits every size without FlutterError', (tester) async {
    await pumpAtSizes(tester, () => const AuthPage());
  });
}
