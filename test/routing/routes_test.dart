import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/main.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/routing/page_transition.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/motion.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    SessionManager.themeDark.value = null;
    ApiService.reset();
    NavigationService.takeMessage();
  });

  tearDown(ApiService.reset);

  test('homeRoute and initial start resolve each session and landing section',
      () {
    expect(
      initialRoutePaths('/', SessionKind.none, respondedToday: false),
      ['/'],
    );
    expect(
      initialRoutePaths('/', SessionKind.patient, respondedToday: false),
      ['/patient'],
    );
    expect(
      initialRoutePaths('/', SessionKind.patient, respondedToday: true),
      ['/activities'],
    );
    expect(
      initialRoutePaths('/', SessionKind.doctor, respondedToday: false),
      ['/doctor'],
    );
    expect(
      initialRoutePaths('/', SessionKind.demoPatient, respondedToday: false),
      ['/patient'],
    );
    expect(
      initialRoutePaths('/', SessionKind.demoPatient, respondedToday: true),
      ['/activities'],
    );
    expect(
      initialRoutePaths('/', SessionKind.demoDoctor, respondedToday: false),
      ['/doctor'],
    );

    // /boira stays on landing even when a session is active.
    for (final kind in SessionKind.values) {
      expect(
        initialRoutePaths('/boira', kind, respondedToday: false),
        ['/boira'],
        reason: '$kind',
      );
      // In-app navigation to / shows landing even with a session.
      expect(
        resolveRoute('/', kind, respondedToday: false),
        '/',
        reason: 'in-app / for $kind',
      );
    }
  });

  test('aliases and unknown routes resolve as specified', () {
    expect(resolveRoute('/landing', SessionKind.none, respondedToday: false),
        '/');
    expect(resolveRoute('/initial', SessionKind.none, respondedToday: false),
        '/');
    expect(resolveRoute('/login', SessionKind.none, respondedToday: false),
        '/auth');
    expect(resolveRoute('/register', SessionKind.none, respondedToday: false),
        '/auth/register');

    expect(
      initialRoutePaths('/landing', SessionKind.doctor, respondedToday: false),
      ['/doctor'],
    );
    expect(
      initialRoutePaths('/initial', SessionKind.patient, respondedToday: true),
      ['/activities'],
    );

    expect(resolveRoute('/unknown', SessionKind.none, respondedToday: false),
        '/');
    expect(
      resolveRoute('/unknown', SessionKind.patient, respondedToday: false),
      '/patient',
    );
    expect(
      resolveRoute('/unknown', SessionKind.patient, respondedToday: true),
      '/activities',
    );
    expect(
      resolveRoute('/unknown', SessionKind.doctor, respondedToday: false),
      '/doctor',
    );
  });

  test('guard checks all route groups against every session kind', () {
    for (final kind in SessionKind.values) {
      final isPatient =
          kind == SessionKind.patient || kind == SessionKind.demoPatient;
      final isDoctor =
          kind == SessionKind.doctor || kind == SessionKind.demoDoctor;

      for (final p in [
        '/patient',
        '/diary',
        '/recommended',
        '/superat',
        '/activities',
        '/tests',
        '/activities/memory-animals',
        '/activities/memory-monuments',
        '/activities/sudoku?level=med',
        '/activities/wordle?level=hard',
        '/activities/sorting?level=flex',
        '/tests/stroop',
        '/qr',
      ]) {
        expect(
          resolveRoute(p, kind, respondedToday: false),
          isPatient ? p : '/auth',
          reason: '$p with $kind',
        );
      }

      for (final d in ['/doctor', '/doctor/patient?p=08a865c2']) {
        expect(
          resolveRoute(d, kind, respondedToday: false),
          isDoctor ? d : '/auth',
          reason: '$d with $kind',
        );
      }

      for (final pub in [
        '/',
        '/boira',
        '/parla',
        '/com',
        '/equip',
        '/auth',
        '/auth/register',
      ]) {
        expect(
          resolveRoute(pub, kind, respondedToday: false),
          pub,
          reason: '$pub with $kind',
        );
      }
    }
  });

  test('initialRoutePaths builds parent stacks for deep routes', () {
    expect(
      initialRoutePaths(
        '/doctor/patient?p=08a865c2',
        SessionKind.doctor,
        respondedToday: false,
      ),
      ['/doctor', '/doctor/patient?p=08a865c2'],
    );
    expect(
      initialRoutePaths(
        '/doctor/patient?p=08a865c2',
        SessionKind.patient,
        respondedToday: false,
      ),
      ['/auth'],
    );
    expect(
      initialRoutePaths(
        '/activities/sudoku?level=med',
        SessionKind.patient,
        respondedToday: false,
      ),
      ['/activities', '/activities/sudoku?level=med'],
    );
    expect(
      initialRoutePaths(
        '/tests/stroop',
        SessionKind.demoPatient,
        respondedToday: false,
      ),
      ['/tests', '/tests/stroop'],
    );
  });

  test('patientKey is stable FNV-1a and no route contains @', () {
    expect(patientKey('demo@exemple.test'), '08a865c2');
    expect(patientKey('  DEMO@EXEMPLE.TEST '), '08a865c2');
    expect(patientKey('maria@exemple.test'), '6c160bdb');
    expect(patientKey('joan@exemple.test'), '7320f837');
    expect(patientKey('demo@exemple.test'), isNot(contains('@')));

    for (final kind in SessionKind.values) {
      for (final path in [
        '/',
        '/auth',
        '/patient',
        '/activities',
        '/doctor',
        '/doctor/patient?p=${patientKey('demo@exemple.test')}',
      ]) {
        expect(resolveRoute(path, kind, respondedToday: false),
            isNot(contains('@')));
      }
    }
  });

  test('routeTitle formats every screen title with | NeuroSight', () {
    expect(routeTitle('/'), 'Inici | NeuroSight');
    expect(routeTitle('/auth'), 'Inicia sessió | NeuroSight');
    expect(routeTitle('/patient'), 'Avui | NeuroSight');
    expect(routeTitle('/doctor'), 'Els meus pacients | NeuroSight');
    expect(routeTitle('/doctor/patient'), 'Detall del pacient | NeuroSight');
  });

  testWidgets('signed out at /auth, sign in allows /patient, sign out blocks it',
      (tester) async {
    final state = AppState();
    addTearDown(state.dispose);
    ApiService.configure(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/user/login')) {
          return http.Response(
            jsonEncode({
              'access_token': 'tok',
              'already_responded_today': false,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'email': 'pacient@exemple.test',
            'name': 'Pat',
            'surname': 'Test',
            'role': {'role_type': 'patient'},
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(MyApp(appState: state, initialRoute: '/auth'));
    await tester.pump(const Duration(milliseconds: 400));

    await ApiService.loginUser(
      LoginRequest(email: 'pacient@exemple.test', password: 'pw'),
    );
    NavigationService.navigatorKey.currentState!.pushNamed('/patient');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final observerTop = ModalRoute.of(
        tester.element(find.byType(Scaffold).last))!.settings.name;
    expect(observerTop, '/patient');

    await SessionManager.logout();
    NavigationService.navigatorKey.currentState!.pushNamed('/patient');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final blockedTop = ModalRoute.of(
        tester.element(find.byType(Scaffold).last))!.settings.name;
    expect(blockedTop, '/auth');
  });

  testWidgets('redirectToLogin goes to /auth and leaves a one-time message',
      (tester) async {
    final state = AppState();
    addTearDown(state.dispose);
    await SessionManager.saveUserData({'user_type': 'patient'});

    await tester.pumpWidget(MyApp(appState: state, initialRoute: '/activities'));
    await tester.pump(const Duration(milliseconds: 400));

    NavigationService.redirectToLogin();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      ModalRoute.of(tester.element(find.byType(Scaffold).last))!.settings.name,
      '/auth',
    );
    expect(
      find.text(NavigationService.sessionExpiredMessage),
      findsOneWidget,
    );
    expect(NavigationService.takeMessage(), isNull);

    // Leaving /auth and coming back must not show the one-time message again.
    final nav = NavigationService.navigatorKey.currentState!;
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    nav.pushNamed('/auth');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(NavigationService.sessionExpiredMessage), findsNothing);
  });

  testWidgets('page transition direction, durations, calm and focus',
      (tester) async {
    expect(transitionDirection('/', '/patient'), 1);
    expect(transitionDirection('/patient', '/activities'), 1);
    expect(transitionDirection('/activities', '/patient'), -1);
    expect(transitionDirection('/doctor/patient', '/doctor'), -1);

    for (final isCalm in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      final observer = NsRouteObserver();
      final headings = <String, FocusNode>{
        '/patient': FocusNode(debugLabel: 'h-patient'),
        '/activities': FocusNode(debugLabel: 'h-activities'),
      };
      addTearDown(() {
        for (final n in headings.values) {
          n.dispose();
        }
      });

      Widget screen(String path, String heading) => Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Focus(
                  focusNode: headings[path],
                  skipTraversal: true,
                  child: Semantics(header: true, child: Text(heading)),
                ),
                TextButton(
                  onPressed: () =>
                      NavigationService.navigatorKey.currentState!.pushNamed(
                    path == '/patient' ? '/activities' : '/patient',
                  ),
                  child: Text('Go $path'),
                ),
              ],
            ),
          );

      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        navigatorKey: NavigationService.navigatorKey,
        navigatorObservers: [observer],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: isCalm),
          child: child!,
        ),
        onGenerateInitialRoutes: (initial) => [
          NsPageRoute<void>(
            settings: RouteSettings(name: initial),
            direction: 1,
            calm: isCalm,
            builder: (_) => screen(initial, 'Avui'),
          ),
        ],
        onGenerateRoute: (settings) {
          final path = settings.name ?? '/patient';
          return NsPageRoute<void>(
            settings: RouteSettings(name: path),
            direction: transitionDirection(observer.currentPath, path),
            calm: isCalm,
            builder: (_) =>
                screen(path, path == '/patient' ? 'Avui' : 'Activitats'),
          );
        },
        initialRoute: '/patient',
      ));
      await tester.pumpAndSettle();

      // Not focused on initial load.
      expect(headings['/patient']!.hasFocus, isFalse);

      await tester.tap(find.text('Go /patient'));
      await tester.pump();
      await tester.pump();

      final pushedRoute = ModalRoute.of(tester.element(find.text('Activitats')))!
          as TransitionRoute<dynamic>;
      expect(
        pushedRoute.transitionDuration,
        isCalm ? Duration.zero : NsDuration.pageIn,
      );
      expect(
        pushedRoute.reverseTransitionDuration,
        isCalm ? Duration.zero : NsDuration.pageOut,
      );

      if (!isCalm) {
        // Halfway through the 320 ms transition, incoming slides from +32 to 0.
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.getTopLeft(find.text('Activitats')).dx, greaterThan(0));
      }

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Activitats')).dx, 0);
      expect(headings['/activities']!.hasFocus, isTrue);

      // Backward transition: /activities -> /patient slides in from the left.
      await tester.tap(find.text('Go /activities'));
      await tester.pump();
      await tester.pump();
      if (!isCalm) {
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.getTopLeft(find.text('Avui')).dx, lessThan(0));
      }
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Avui')).dx, 0);
      expect(headings['/patient']!.hasFocus, isTrue);

      // Pop back to /activities and verify heading focus returns there.
      NavigationService.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(headings['/activities']!.hasFocus, isTrue);
    }
  });

  testWidgets(
      'platform tab title updates on push, unnamed route, pop, replace, removeUntil, language and theme',
      (tester) async {
    final labels = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setApplicationSwitcherDescription') {
        final args = call.arguments as Map<dynamic, dynamic>;
        labels.add(args['label'] as String);
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final state = AppState();
    addTearDown(state.dispose);

    Future<void> settleFrame() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    }

    ApiService.configure(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/activity')) {
          return http.Response('[]', 200);
        }
        return http.Response(
          jsonEncode({
            'id': 'q1',
            'question_text': 'Com et trobes avui?',
            'question_type': 'daily',
          }),
          200,
        );
      }),
    );

    await SessionManager.saveToken('tok');
    await SessionManager.saveUserData({'user_type': 'patient'});
    await tester.pumpWidget(MyApp(appState: state, initialRoute: '/auth'));
    await settleFrame();
    expect(labels.last, 'Inicia sessió | NeuroSight');

    final nav = NavigationService.navigatorKey.currentState!;
    nav.pushNamed('/patient');
    await settleFrame();
    expect(labels.last, 'Avui | NeuroSight');

    // An old screen pushed without a route name keeps the last named title.
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await settleFrame();
    expect(labels.last, 'Avui | NeuroSight');

    nav.pop();
    await settleFrame();
    expect(labels.last, 'Avui | NeuroSight');

    nav.pop();
    await settleFrame();
    expect(labels.last, 'Inicia sessió | NeuroSight');

    nav.pushReplacementNamed('/activities');
    await settleFrame();
    expect(labels.last, 'Activitats | NeuroSight');

    nav.pushNamedAndRemoveUntil('/patient', (_) => false);
    await settleFrame();
    expect(labels.last, 'Avui | NeuroSight');

    await state.setLanguage('en');
    await settleFrame();
    expect(labels.last, 'Avui | NeuroSight');

    await state.setDark(false);
    await settleFrame();
    expect(labels.last, 'Avui | NeuroSight');
  });
}
