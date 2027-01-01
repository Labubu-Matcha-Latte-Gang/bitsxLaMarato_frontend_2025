import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

Widget _harness({
  required AppState appState,
  required String currentRoute,
  Widget? child,
  Key? appKey,
}) {
  return AppScope(
    state: appState,
    child: MaterialApp(
      key: appKey ?? ValueKey(currentRoute),
      theme: nsTheme(Brightness.light),
      darkTheme: nsTheme(Brightness.dark),
      themeMode: appState.themeMode,
      initialRoute: '/shell',
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => settings.name == '/'
            ? const Scaffold(body: Text('LANDING_HOME'))
            : PatientShell(
                currentRoute: currentRoute,
                child: child ??
                    Center(
                      child: NsButton('Acció', onPressed: () {}),
                    ),
              ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    ApiService.reset();
    await DemoMode.deactivate();
  });

  tearDown(() async {
    await DemoMode.deactivate();
    ApiService.reset();
  });

  testWidgets('839 vs 840 px switches between bottom bar and 116 px sidebar',
      (tester) async {
    await DemoMode.activate(role: 'patient');
    final appState = AppState();
    addTearDown(appState.dispose);

    // 839 px -> bottom bar with Més
    tester.view.physicalSize = const Size(839, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(appState: appState, currentRoute: '/patient'));
    await tester.pump();

    expect(find.text('Avui'), findsOneWidget);
    expect(find.text('Diari'), findsOneWidget);
    expect(find.text('Activitats'), findsOneWidget);
    expect(find.text('Informe'), findsOneWidget);
    expect(find.text('Més'), findsOneWidget);
    expect(find.text('Recomanades'), findsNothing);
    expect(find.text('Tests'), findsNothing);
    expect(find.text('Supera’t'), findsNothing);
    expect(find.text('Tanca la sessió'), findsNothing);

    // 840 px -> 116 px sidebar with all 7 entries and sign-out
    tester.view.physicalSize = const Size(840, 900);
    await tester.pumpWidget(_harness(appState: appState, currentRoute: '/patient'));
    await tester.pump();

    expect(find.text('Més'), findsNothing);
    for (final label in [
      'Avui',
      'Diari',
      'Recomanades',
      'Activitats',
      'Tests',
      'Supera’t',
      'Informe',
      'Tanca la sessió',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    final navSemantics = find.bySemanticsLabel('Principal');
    expect(tester.getSize(navSemantics).width, 116);
  });

  testWidgets('current selection follows Spec 2.2 on wide and narrow widths',
      (tester) async {
    await DemoMode.activate(role: 'patient');
    final appState = AppState();
    addTearDown(appState.dispose);
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;

    // Narrow: /tests highlights Activitats; /recommended and /superat highlight Més.
    final handle = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(_harness(appState: appState, currentRoute: '/tests'));
      await tester.pump();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Activitats'))
            .getSemanticsData()
            .hasFlag(SemanticsFlag.isSelected),
        isTrue,
      );

      for (final route in ['/recommended', '/superat']) {
        await tester.pumpWidget(_harness(appState: appState, currentRoute: route));
        await tester.pump();
        expect(
          tester
              .getSemantics(find.bySemanticsLabel('Més'))
              .getSemanticsData()
              .hasFlag(SemanticsFlag.isSelected),
          isTrue,
        );
      }

      // Wide: /tests highlights Tests directly.
      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpWidget(_harness(
        appState: appState,
        currentRoute: '/tests',
        appKey: UniqueKey(),
      ));
      await tester.pump();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Tests'))
            .getSemanticsData()
            .hasFlag(SemanticsFlag.isSelected),
        isTrue,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('where selected is not read, the current page is in its name',
      (tester) async {
    nsStateInName = true;
    addTearDown(() => nsStateInName = false);
    final handle = tester.ensureSemantics();
    final appState = AppState();
    addTearDown(appState.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
        _harness(appState: appState, currentRoute: '/superat'));
    await tester.pump();
    expect(find.bySemanticsLabel('Més, pàgina actual'), findsOneWidget);
    expect(find.bySemanticsLabel('Avui'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Més, pàgina actual'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Supera’t, pàgina actual'), findsOneWidget);
    expect(find.bySemanticsLabel('Tests'), findsOneWidget);
    // Seen without colour too.
    expect(
        find.byWidgetPredicate((w) => w is NsIconView && w.icon == NsIcon.tick),
        findsOneWidget);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(_harness(
        appState: appState, currentRoute: '/patient', appKey: UniqueKey()));
    await tester.pump();
    expect(find.bySemanticsLabel('Avui, pàgina actual'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('strip shows only in demo and Surt de la demo returns to / at once',
      (tester) async {
    final appState = AppState();
    addTearDown(appState.dispose);
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    // Signed in -> no strip.
    await SessionManager.saveToken('real-tok');
    await SessionManager.saveUserData({'email': 'p@e.cat', 'user_type': 'patient'});
    await tester.pumpWidget(_harness(appState: appState, currentRoute: '/patient'));
    await tester.pump();
    expect(find.textContaining('Mode demo:'), findsNothing);
    expect(find.text('Surt de la demo'), findsNothing);

    // Demo -> strip visible; pressing Surt de la demo leaves without a dialog.
    await DemoMode.activate(role: 'patient');
    await tester.pumpWidget(_harness(appState: appState, currentRoute: '/patient'));
    await tester.pump();
    expect(
      find.text('Mode demo: dades de mostra, no es crida cap servei extern.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Surt de la demo'));
    await tester.pumpAndSettle();

    expect(find.text('LANDING_HOME'), findsOneWidget);
    expect(DemoMode.isActive, isFalse);
    // Stored real token preserved by DemoMode.deactivate.
    expect(await SessionManager.getToken(), 'real-tok');
  });

  testWidgets(
      'plain button in shell has 18 px text, sign-out dialog has 16 px and clears the right session',
      (tester) async {
    final appState = AppState();
    addTearDown(appState.dispose);
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;

    // Signed-in session
    await SessionManager.saveToken('signed-tok');
    await SessionManager.saveUserData({'email': 'p@e.cat', 'user_type': 'patient'});
    await tester.pumpWidget(_harness(appState: appState, currentRoute: '/patient'));
    await tester.pump();

    final shellButtonText = tester.widget<Text>(find.text('Acció'));
    expect(shellButtonText.style?.fontSize, 18);

    await tester.tap(find.text('Tanca la sessió'));
    await tester.pumpAndSettle();

    expect(find.text('Vols tancar la sessió?'), findsOneWidget);
    expect(find.text('Tornaràs a la pàgina d’inici.'), findsOneWidget);
    final dialogConfirmText = tester.widget<Text>(find.text('Tanca la sessió').last);
    expect(dialogConfirmText.style?.fontSize, 16);

    await tester.tap(find.text('Tanca la sessió').last);
    await tester.pumpAndSettle();
    expect(find.text('LANDING_HOME'), findsOneWidget);
    expect(await SessionManager.getToken(), isNull);
    expect(SessionManager.kind.value, SessionKind.none);

    // Demo session
    await DemoMode.activate(role: 'patient');
    await tester.pumpWidget(_harness(
      appState: appState,
      currentRoute: '/patient',
      appKey: UniqueKey(),
    ));
    await tester.pump();

    await tester.tap(find.text('Tanca la sessió'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sortiràs de la demo i tornaràs a la pàgina d’inici.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tanca la sessió').last);
    await tester.pumpAndSettle();
    expect(find.text('LANDING_HOME'), findsOneWidget);
    expect(DemoMode.isActive, isFalse);
  });

  testWidgets('narrow Més dialog opens at 16 px with entries and sign-out',
      (tester) async {
    await DemoMode.activate(role: 'patient');
    final appState = AppState();
    addTearDown(appState.dispose);
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(_harness(appState: appState, currentRoute: '/patient'));
    await tester.pump();
    await tester.tap(find.text('Més'));
    await tester.pumpAndSettle();

    expect(find.text('Més opcions'), findsOneWidget);
    for (final label in ['Recomanades', 'Tests', 'Supera’t', 'Tanca la sessió']) {
      expect(find.text(label), findsOneWidget);
    }
    final moreCtx = tester.element(find.text('Més opcions'));
    expect(NsTextSize.of(moreCtx), 16);
    expect(tester.widget<Text>(find.text('Recomanades')).style?.fontSize, 16);
  });

  testWidgets('renders at all six window sizes and text scale 2.0 without FlutterError',
      (tester) async {
    await DemoMode.activate(role: 'patient');
    final appState = AppState();
    addTearDown(appState.dispose);

    for (final scale in [1.0, 2.0]) {
      await pumpAtSizes(
        tester,
        () => AppScope(
          state: appState,
          child: const PatientShell(
            currentRoute: '/patient',
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text('Hola, Demo')],
                ),
              ),
            ),
          ),
        ),
        textScale: scale,
      );
    }
  });
}
