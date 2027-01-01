import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/auth/auth_page.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

/// Exact JSON body sent by the old RegisterPacient / PatientRegistrationRequest.toJson().
Map<String, dynamic> expectedOldPatientRequestJson({
  required String name,
  required String surname,
  required String email,
  required String password,
  required String gender,
  required int age,
  required double heightCm,
  required double weightKg,
  required String ailments,
  required String treatments,
}) {
  final data = <String, dynamic>{
    'name': name,
    'surname': surname,
    'email': email,
    'password': password,
    'gender': gender,
    'age': age,
    'height_cm': heightCm,
    'weight_kg': weightKg,
  };
  if (ailments.isNotEmpty) data['ailments'] = ailments;
  if (treatments.isNotEmpty) data['treatments'] = treatments;
  return data;
}

/// Exact JSON body sent by the old RegisterDoctor / DoctorRegistrationRequest.toJson().
Map<String, dynamic> expectedOldDoctorRequestJson({
  required String name,
  required String surname,
  required String email,
  required String password,
  required String gender,
}) =>
    {
      'name': name,
      'surname': surname,
      'email': email,
      'password': password,
      'gender': gender,
    };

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

  Widget buildRegisterApp({Brightness brightness = Brightness.dark}) {
    final state = AppState(isDark: brightness == Brightness.dark);
    addTearDown(state.dispose);
    return AppScope(
      state: state,
      child: MaterialApp(
        theme: nsTheme(brightness),
        navigatorKey: NavigationService.navigatorKey,
        initialRoute: '/auth/register',
        routes: {
          '/auth': (_) => const AuthPage(),
          '/auth/register': (_) => const AuthPage(initialTab: AuthTab.register),
          '/patient': (_) => const Scaffold(body: Text('PATIENT_HOME')),
          '/doctor': (_) => const Scaffold(body: Text('DOCTOR_HOME')),
          '/': (_) => const Scaffold(body: Text('LANDING_HOME')),
        },
      ),
    );
  }

  Future<void> selectSex(WidgetTester tester, String label) async {
    await tester.tap(find.byType(NsSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('patient registration request body matches old form and opens /patient',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    Map<String, dynamic>? sentBody;
    String? sentPath;
    bool? demoActiveDuringRequest;
    ApiService.configure(
      client: MockClient((request) async {
        sentPath = request.url.path;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        demoActiveDuringRequest = DemoMode.isActive || SessionManager.isDemo;
        return http.Response(
          jsonEncode({
            'access_token': 'pat-jwt',
            'email': 'anna@exemple.cat',
            'name': 'Anna',
            'surname': 'Puig',
            'role': {
              'ailments': 'Cefalea',
              'gender': 'female',
              'age': 42,
              'treatments': 'Repos',
              'height_cm': 168.5,
              'weight_kg': 61.5,
              'doctors': <String>[],
            },
          }),
          201,
        );
      }),
    );

    await DemoMode.activate(role: 'patient');
    await tester.pumpWidget(buildRegisterApp());
    await tester.pump();

    expect(find.text('Crea un compte'), findsNWidgets(2));
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    expect(find.text('Registre de pacient'), findsOneWidget);
    expect(find.text('Pas 1 de 2'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '  Anna  ');
    await tester.enterText(find.byType(TextField).at(1), ' Puig ');
    await tester.enterText(find.byType(TextField).at(2), ' anna@exemple.cat ');
    await tester.enterText(find.byType(TextField).at(3), 'Secret123');
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    expect(find.text('Pas 2 de 2'), findsOneWidget);

    await selectSex(tester, 'Dona');
    await tester.enterText(find.byType(TextField).at(0), '42');
    // A decimal comma, as Catalan writes it, is sent as the same number.
    await tester.enterText(find.byType(TextField).at(1), '168.5');
    await tester.enterText(find.byType(TextField).at(2), '61,5');
    await tester.enterText(find.byType(TextField).at(3), ' Cefalea ');
    await tester.enterText(find.byType(TextField).at(4), ' Repos ');

    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pumpAndSettle();

    expect(sentPath, endsWith('/user/patient'));
    expect(demoActiveDuringRequest, isFalse);
    expect(
      sentBody,
      expectedOldPatientRequestJson(
        name: 'Anna',
        surname: 'Puig',
        email: 'anna@exemple.cat',
        password: 'Secret123',
        gender: 'female',
        age: 42,
        heightCm: 168.5,
        weightKg: 61.5,
        ailments: 'Cefalea',
        treatments: 'Repos',
      ),
    );
    expect(find.text('PATIENT_HOME'), findsOneWidget);
  });

  testWidgets('doctor registration request body matches old form and opens /doctor',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    Map<String, dynamic>? sentBody;
    String? sentPath;
    ApiService.configure(
      client: MockClient((request) async {
        sentPath = request.url.path;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'access_token': 'doc-jwt',
            'email': 'marc@exemple.cat',
            'name': 'Marc',
            'surname': 'Soler',
            'role': {
              'patients': <String>[],
            },
          }),
          201,
        );
      }),
    );

    await tester.pumpWidget(buildRegisterApp());
    await tester.pump();

    await tester.tap(find.text('Soc metge'));
    await tester.pump();
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    expect(find.text('Registre de metge'), findsOneWidget);
    expect(find.text('Pas 1 de 1'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), ' Marc ');
    await tester.enterText(find.byType(TextField).at(1), ' Soler ');
    await selectSex(tester, 'Home');
    await tester.enterText(find.byType(TextField).at(2), ' marc@exemple.cat ');
    await tester.enterText(find.byType(TextField).at(3), 'Doctor123');

    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pumpAndSettle();

    expect(sentPath, endsWith('/user/doctor'));
    expect(
      sentBody,
      expectedOldDoctorRequestJson(
        name: 'Marc',
        surname: 'Soler',
        email: 'marc@exemple.cat',
        password: 'Doctor123',
        gender: 'male',
      ),
    );
    expect(find.text('DOCTOR_HOME'), findsOneWidget);
  });

  testWidgets('every registration validation error message and numeric limits',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(buildRegisterApp());
    await tester.pump();

    // Doctor step 1 errors (includes sex on step 1).
    await tester.tap(find.text('Soc metge'));
    await tester.pump();
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pump();

    expect(find.text('Escriu el nom.'), findsOneWidget);
    expect(find.text('Escriu els cognoms.'), findsOneWidget);
    expect(find.text('Selecciona el sexe.'), findsOneWidget);
    expect(
      find.text('Escriu un email vàlid, com nom@exemple.cat.'),
      findsOneWidget,
    );
    expect(
      find.text('Calen 8 caràcters o més, amb majúscula, minúscula i número.'),
      findsOneWidget,
    );

    await tester.pump();
    tester.takeAnnouncements();
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pump();
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['Escriu el nom.']);

    // Go back, pick patient, check step 1 password rule and focus on first error.
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Enrere'));
    await tester.tap(find.widgetWithText(NsButton, 'Enrere'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Soc pacient'));
    await tester.tap(find.text('Soc pacient'));
    await tester.pump();
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'Anna');
    await tester.enterText(find.byType(TextField).at(1), 'Puig');
    await tester.enterText(find.byType(TextField).at(2), 'anna@exemple.cat');
    await tester.enterText(find.byType(TextField).at(3), 'weakpass');
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Continua'));
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    expect(
      find.text('Calen 8 caràcters o més, amb majúscula, minúscula i número.'),
      findsOneWidget,
    );
    final pwEditable = tester.widget<EditableText>(
      find.descendant(
        of: find.byType(TextField).at(3),
        matching: find.byType(EditableText),
      ),
    );
    expect(pwEditable.focusNode.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField).at(3), 'Strong12');
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Continua'));
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();
    expect(find.text('Pas 2 de 2'), findsOneWidget);

    // Patient step 2 empty errors + out-of-range limits.
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pump();

    expect(find.text('Selecciona el sexe.'), findsOneWidget);
    expect(find.text('Escriu l’edat en anys.'), findsOneWidget);
    expect(find.text('Escriu l’alçada en centímetres.'), findsOneWidget);
    expect(find.text('Escriu el pes en quilos.'), findsOneWidget);
    expect(find.text('Escriu el diagnòstic.'), findsOneWidget);
    expect(find.text('Escriu el tractament.'), findsOneWidget);

    // Check boundary invalid limits: age > 120, height < 50, weight > 350.
    await tester.ensureVisible(find.byType(NsSelect<String>));
    await selectSex(tester, 'Home');
    await tester.enterText(find.byType(TextField).at(0), '121');
    await tester.enterText(find.byType(TextField).at(1), '49');
    await tester.enterText(find.byType(TextField).at(2), '351');
    await tester.enterText(find.byType(TextField).at(3), 'Dx');
    await tester.enterText(find.byType(TextField).at(4), 'Tx');
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pump();

    expect(find.text('Escriu l’edat en anys.'), findsOneWidget);
    expect(find.text('Escriu l’alçada en centímetres.'), findsOneWidget);
    expect(find.text('Escriu el pes en quilos.'), findsOneWidget);

    // Negative age also invalid.
    await tester.enterText(find.byType(TextField).at(0), '-1');
    await tester.enterText(find.byType(TextField).at(1), '251');
    await tester.enterText(find.byType(TextField).at(2), '19');
    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pump();

    expect(find.text('Escriu l’edat en anys.'), findsOneWidget);
    expect(find.text('Escriu l’alçada en centímetres.'), findsOneWidget);
    expect(find.text('Escriu el pes en quilos.'), findsOneWidget);
  });

  testWidgets('Enrere keeps values entered across steps', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(buildRegisterApp());
    await tester.pump();

    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'Anna');
    await tester.enterText(find.byType(TextField).at(1), 'Puig');
    await tester.enterText(find.byType(TextField).at(2), 'anna@exemple.cat');
    await tester.enterText(find.byType(TextField).at(3), 'Strong12');
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    await selectSex(tester, 'Dona');
    await tester.enterText(find.byType(TextField).at(0), '50');
    await tester.enterText(find.byType(TextField).at(1), '170');
    await tester.enterText(find.byType(TextField).at(2), '65');
    await tester.enterText(find.byType(TextField).at(3), 'Fatiga');
    await tester.enterText(find.byType(TextField).at(4), 'Teràpia');

    // Back to step 1: step 1 fields still hold their values.
    await tester.tap(find.widgetWithText(NsButton, 'Enrere'));
    await tester.pump();
    expect(find.text('Pas 1 de 2'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text, 'Anna');
    expect(tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text, 'Puig');
    expect(tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text, 'anna@exemple.cat');
    expect(tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text, 'Strong12');

    // Back to step 0 and forward again: role, step 1 and step 2 values still kept.
    await tester.tap(find.widgetWithText(NsButton, 'Enrere'));
    await tester.pump();
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text, 'Anna');
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    expect(find.text('Dona'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text, '50');
    expect(tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text, '170');
    expect(tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text, '65');
    expect(tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text, 'Fatiga');
    expect(tester.widget<TextField>(find.byType(TextField).at(4)).controller!.text, 'Teràpia');
  });

  testWidgets('server failure keeps form and shows server error in live region',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    ApiService.configure(
      client: MockClient((_) async =>
          http.Response('{"message":"Correu ja registrat."}', 400)),
    );

    await tester.pumpWidget(buildRegisterApp());
    await tester.pump();

    await tester.tap(find.text('Soc metge'));
    await tester.pump();
    await tester.tap(find.widgetWithText(NsButton, 'Continua'));
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), 'Marc');
    await tester.enterText(find.byType(TextField).at(1), 'Soler');
    await selectSex(tester, 'Home');
    await tester.enterText(find.byType(TextField).at(2), 'marc@exemple.cat');
    await tester.enterText(find.byType(TextField).at(3), 'Doctor123');

    await tester.ensureVisible(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.tap(find.widgetWithText(NsButton, 'Crea el compte'));
    await tester.pumpAndSettle();

    expect(find.text('Correu ja registrat.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Pas 1 de 1'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text, 'Marc');
  });

  testWidgets('AuthPage registration fits all 6 sizes without FlutterError',
      (tester) async {
    await pumpAtSizes(
      tester,
      () => const AuthPage(initialTab: AuthTab.register),
    );
  });
}
