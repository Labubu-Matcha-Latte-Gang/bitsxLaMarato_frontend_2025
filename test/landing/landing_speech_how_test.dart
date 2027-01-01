// The speech place and the four steps of how it works.
import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_screen.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/places/how_place.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/places/speech_place.dart';
import 'package:bitsxlamarato_frontend_2025/l10n/landing_strings.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/chips.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/transcript.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/week_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

void main() {
  late AppState state;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    state = AppState();
  });

  tearDown(() => state.dispose());

  Widget landing(int place) => AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (_, __) => LandingScreen(initialPlace: place),
      ));

  Future<void> pump(WidgetTester tester, int place) async {
    tester.view.physicalSize = const Size(1440, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(theme: nsTheme(Brightness.light), home: landing(place)));
    await tester.pumpAndSettle();
  }

  double pixels(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  for (final lang in ['ca', 'en']) {
    for (final place in [2, 3]) {
      testWidgets('place $place fits every size in $lang', (tester) async {
        await state.setLanguage(lang);
        await pumpAtSizes(tester, () => landing(place));
      });
    }
  }

  testWidgets('the chips change the explanation; the sentence stays Catalan',
      (tester) async {
    await state.setLanguage('en');
    await pump(tester, 2);
    expect(find.text(landingText('ratioText', 'en')), findsOneWidget);
    await tester.tap(find.text(landingText('ideaName', 'en')));
    await tester.pumpAndSettle();
    expect(find.text(landingText('ideaText', 'en')), findsOneWidget);
    expect(find.text(landingText('ratioText', 'en')), findsNothing);
    Color? ink(String word) => tester
        .widget<RichText>(find.descendant(
            of: find.descendant(
                of: find.byType(SpeechPlace), matching: find.text(word)),
            matching: find.byType(RichText)))
        .text
        .style!
        .color;
    // Royal is dark in the light theme too.
    final dark = nsTheme(Brightness.dark).colorScheme;
    expect(ink('cafè.'), dark.onPrimary);
    expect(ink('allò'), isNot(dark.onPrimary));
    await tester.tap(find.text(landingText('synName', 'en')));
    await tester.pumpAndSettle();
    expect(ink('cafè.'), Colors.white);
    expect(ink('allò'), Colors.white);
    expect(tester.widget<NsChip>(find.byType(NsChip).last).pressed, isTrue);
  });

  testWidgets('each step shows its text and figure, the others are hidden',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, 3);
    FinderBase<SemanticsNode> panel(int step) =>
        find.semantics.byLabel(landingText('step${step}Text', 'ca'));
    expect(panel(1), findsOneWidget);
    expect(panel(2), findsNothing);
    expect(find.byType(WeekChart), findsNothing);
    final height = tester.getSize(find.byType(HowPlace)).height;
    for (var step = 2; step <= 4; step++) {
      await tester.tap(find.text(landingText('step${step}Name', 'ca')));
      await tester.pumpAndSettle();
      expect(panel(step), findsOneWidget);
      expect(panel(step - 1), findsNothing);
      // The place does not change its height with the step.
      expect(tester.getSize(find.byType(HowPlace)).height, height);
    }
    final chart = tester.widget<WeekChart>(find.byType(WeekChart));
    expect(chart.values, [95, 94, 95, 93, 91, 89, 87, 85]);
    expect(find.text('Puntuació global per setmana, dades de mostra'),
        findsOneWidget);
    expect(chart.tip(7), '22 des: 85 punts');
    // The two examples carry no pauses.
    expect(
        tester
            .widgetList<Transcript>(find.byType(Transcript))
            .map((t) => t.text)
            .join(),
        isNot(contains('[')));
    semantics.dispose();
  });

  testWidgets('arrows move between the steps, not the landing', (tester) async {
    await pump(tester, 3);
    await tester.tap(find.text(landingText('step1Name', 'ca')));
    Focus.of(tester.element(find.text(landingText('step1Name', 'ca'))))
        .requestFocus();
    await tester.pumpAndSettle();
    final at = pixels(tester);
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await key(LogicalKeyboardKey.arrowUp);
    expect(find.byType(WeekChart), findsOneWidget);
    await key(LogicalKeyboardKey.arrowDown);
    expect(find.byType(WeekChart), findsNothing);
    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.arrowRight);
    await key(LogicalKeyboardKey.arrowRight);
    expect(find.byType(WeekChart), findsOneWidget);
    await key(LogicalKeyboardKey.arrowLeft);
    expect(find.byType(WeekChart), findsNothing);
    expect(pixels(tester), at);
  });

  test('the size of the transcript in a step', () {
    for (final (size, expected) in const [
      (Size(1440, 900), 26.0),
      (Size(768, 1024), 22.144),
      (Size(390, 844), 19.12),
      (Size(360, 740), 17.0),
      (Size(844, 390), 17.0),
    ]) {
      expect(stepTranscriptSize(size), closeTo(expected, .001),
          reason: '$size');
    }
  });
}
