// The team's place and the landing's three dialogs.
import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_screen.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/places/team_place.dart';
import 'package:bitsxlamarato_frontend_2025/l10n/landing_strings.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

/// The team as the old landing page wrote it: name, LinkedIn, GitHub, role,
/// Catalan and English text.
const _team = [
  [
    'Erik Batiste',
    'https://www.linkedin.com/in/erikbatisteviader/',
    'https://github.com/Ki-re',
    'DevOps & Backend',
    'Infraestructura, CI/CD, contenidorització i integració de serveis al núvol.',
    'Infrastructure, CI/CD, containerisation and cloud service integration.',
  ],
  [
    'Oriol Orbea',
    'https://www.linkedin.com/in/oriol-orbea-suari/',
    'https://github.com/oorbea',
    'Backend & Full Stack',
    'Arquitectura del backend amb Python/Flask, API RESTful i integració Frontend.',
    'Backend architecture with Python/Flask, RESTful API and Frontend integration.',
  ],
  [
    'Ernest Rull',
    'https://www.linkedin.com/in/ernest-rull-turigas/',
    'https://github.com/Yearsuck',
    'Lead Frontend',
    'Arquitectura UI amb Flutter, tests cognitius gamificats i sistema de rols.',
    'UI architecture with Flutter, gamified cognitive tests and role system.',
  ],
  [
    'Kaleb Grove',
    'https://www.linkedin.com/in/kaleb-grove/',
    'https://github.com/kalebgrove',
    'Frontend & Games',
    'Disseny d\'interfície, jocs interactius i experiència d\'usuari amb Flutter.',
    'Interface design, interactive games and user experience with Flutter.',
  ],
];

class _Launcher extends UrlLauncherPlatform {
  final opened = <(String, PreferredLaunchMode)>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return true;
  }
}

void main() {
  late AppState state;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset();
    state = AppState();
  });

  tearDown(() async {
    state.dispose();
    await DemoMode.deactivate();
    ApiService.reset();
  });

  Widget landing([int place = 4]) => AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (_, __) => LandingScreen(initialPlace: place),
      ));

  Future<void> pump(WidgetTester tester,
      {int place = 4, Size size = const Size(1440, 2000)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: landing(place),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings, builder: (_) => Text('screen ${settings.name}')),
    ));
    await tester.pumpAndSettle();
  }

  Finder inTeam(String text) =>
      find.descendant(of: find.byType(TeamPlace), matching: find.text(text));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('names, roles, texts and links are those of the old landing', () {
    String plain(String text) => text.replaceAll('’', '\'');
    expect(teamMembers, hasLength(_team.length));
    for (final (i, member) in teamMembers.indexed) {
      final old = _team[i].map(plain).toList();
      String text(String part, String lang) =>
          plain(landingText('${member.key}$part', lang));
      expect([
        text('Name', 'ca'),
        'https://www.linkedin.com/in/${member.linkedin}/',
        'https://github.com/${member.github}',
        text('Role', 'ca'),
        text('Text', 'ca'),
        text('Text', 'en'),
      ], old);
    }
  });

  for (final lang in ['ca', 'en']) {
    testWidgets('the place fits every size in $lang', (tester) async {
      await state.setLanguage(lang);
      await pumpAtSizes(tester, landing);
    });

    testWidgets('the dialogs fit every size in $lang, also at text scale 2',
        (tester) async {
      await state.setLanguage(lang);
      // In a short window the button may be out of sight: press it directly.
      Future<void> open(Finder text) async {
        await tester.pumpAndSettle();
        tester
            .widget<NsPressable>(find
                .ancestor(of: text, matching: find.byType(NsPressable))
                .first)
            .onPressed!();
        await tester.pumpAndSettle();
      }

      for (final button in [
        () => inTeam(landingText('technologies', lang)),
        () => inTeam(landingText('oriolName', lang)),
      ]) {
        for (final scale in [1.0, 2.0]) {
          await pumpAtSizes(tester, landing,
              textScale: scale,
              act: () => open(button()),
              check: (_) => expect(find.byType(NsDialog), findsOneWidget));
        }
      }
      await pumpAtSizes(tester, () => landing(2),
          act: () => open(find.text(landingText('moreMetrics', lang))),
          check: (_) => expect(find.byType(NsDialog), findsOneWidget));
    });
  }

  testWidgets('the nine metrics, in three columns from 760 px', (tester) async {
    for (final (width, columns) in [(760.0, 3), (759.0, 1)]) {
      await pump(tester, place: 2, size: Size(width, 2000));
      await tap(tester, find.text(landingText('moreMetrics', 'ca')));
      for (var i = 1; i <= 9; i++) {
        expect(find.text(landingText('metric${i}Text', 'ca')), findsWidgets);
      }
      final lefts = {
        for (var i = 1; i <= 3; i++)
          tester.getTopLeft(find.text(landingText('group$i', 'ca'))).dx
      };
      expect(lefts, hasLength(columns));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(NsDialog), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the technologies, with a close button', (tester) async {
    await state.setLanguage('en');
    await pump(tester);
    await tap(tester, inTeam('Technologies used'));
    expect(find.text('Azure OpenAI'), findsOneWidget);
    expect(find.text('Data persistence'), findsOneWidget);
    await tap(tester, find.text('Close'));
    expect(find.byType(NsDialog), findsNothing);
  });

  testWidgets('a face opens its dialog; the links open in a new tab',
      (tester) async {
    final launcher = _Launcher();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    await pump(tester);
    for (final (i, member) in teamMembers.indexed) {
      await tap(tester, inTeam(_team[i][0]));
      expect(find.text(landingText('${member.key}Text', 'ca')), findsOneWidget);
      await tap(tester, find.text('LinkedIn'));
      await tap(tester, find.text('GitHub'));
      await tap(tester, find.text('Tanca'));
    }
    expect(launcher.opened, [
      for (final member in _team) ...[
        (member[1], PreferredLaunchMode.externalApplication),
        (member[2], PreferredLaunchMode.externalApplication),
      ]
    ]);
  });

  testWidgets('the last buttons start the demo; the link signs in',
      (tester) async {
    await pump(tester);
    await tap(tester, inTeam('Demo doctor'));
    expect(SessionManager.kind.value, SessionKind.demoDoctor);
    expect(find.text('screen /doctor'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await DemoMode.deactivate();
    await pump(tester);
    await tap(tester, inTeam('Entra amb un compte'));
    expect(find.text('screen /auth'), findsOneWidget);
  });
}
