// The landing: every size, its two languages, the dock, the keys and the address.
import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_bars.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_screen.dart';
import 'package:bitsxlamarato_frontend_2025/l10n/landing_strings.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

void main() {
  final addresses = <String>[];
  late AppState state;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    state = AppState();
    addresses.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      if (call.method == 'routeInformationUpdated') {
        final args = call.arguments as Map;
        // The navigator reports its own routes, without replace.
        if (args['replace'] == true) addresses.add('${args['uri']}');
      }
      return null;
    });
  });

  tearDown(() => state.dispose());

  // The test font is far wider than Inter, so the windows here are tall: every
  // place fits them and is one window high.
  Widget landing([int place = 0]) => AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (_, __) => LandingScreen(initialPlace: place),
      ));

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(1440, 2000), int place = 0}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(theme: nsTheme(Brightness.dark), home: landing(place)));
    await tester.pumpAndSettle();
  }

  double pixels(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

  testWidgets('fits every size', (tester) async {
    await pumpAtSizes(tester, landing);
  });

  testWidgets('fits every size at the other language and text scale 2',
      (tester) async {
    await state.setLanguage('en');
    await pumpAtSizes(tester, landing, textScale: 2);
  });

  testWidgets('keys, Home and End move by places and change the address',
      (tester) async {
    await pump(tester);
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await key(LogicalKeyboardKey.arrowDown);
    expect(pixels(tester), 2000);
    await key(LogicalKeyboardKey.pageDown);
    expect(pixels(tester), 4000);
    await key(LogicalKeyboardKey.arrowUp);
    expect(pixels(tester), 2000);
    await key(LogicalKeyboardKey.end);
    expect(pixels(tester), 8000);
    await key(LogicalKeyboardKey.home);
    expect(pixels(tester), 0);
    expect(addresses.first, '/boira');
    expect(addresses, containsAll(['/parla', '/com', '/equip']));
    expect(addresses.last, '/');
  });

  testWidgets('an address of a place opens it', (tester) async {
    await pump(tester, place: 3);
    expect(pixels(tester), 6000);
    expect(find.text('Torna a l’inici'), findsNothing);
    expect(find.text('L’equip'), findsWidgets);
    expect(addresses, isEmpty, reason: 'the address is already right');
  });

  testWidgets('a jump from the dock focuses the heading of the place',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('La parla'));
    await tester.pumpAndSettle();
    expect(pixels(tester), 4000);
    final heading = find.text(landingText('speechTitle', 'ca'));
    expect(Focus.of(tester.element(heading)).hasPrimaryFocus, isTrue);
    await tester.tap(find.text('NeuroSight'));
    await tester.pumpAndSettle();
    expect(pixels(tester), 0);
  });

  testWidgets('the next button names the next place and returns from the last',
      (tester) async {
    await pump(tester, size: const Size(390, 2000));
    for (final name in ['La boira', 'La parla', 'Com funciona', 'L’equip']) {
      // The next button is built last.
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    expect(pixels(tester), 4 * 2000);
    await tester.tap(find.text('Torna a l’inici'));
    await tester.pumpAndSettle();
    expect(pixels(tester), 0);
  });

  testWidgets('the theme button switches the theme', (tester) async {
    await pump(tester);
    final before = state.isDark;
    await tester.tap(find.bySemanticsLabel(landingText('theme', 'ca')));
    await tester.pumpAndSettle();
    expect(state.isDark, !before);
  });

  testWidgets('the language changes everything and is kept', (tester) async {
    await pump(tester);
    expect(find.byType(LandingDock), findsOneWidget);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text(landingText('fogTitle', 'en')), findsOneWidget);
    expect(find.text('CA'), findsOneWidget);
    expect(find.bySemanticsLabel('CA, canvia al català'), findsOneWidget);
    expect(find.bySemanticsLabel('Switch between light and dark theme'),
        findsOneWidget);
    expect((await AppState.load()).language, 'en');
  });
}
