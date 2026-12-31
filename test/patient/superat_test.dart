import 'package:bitsxlamarato_frontend_2025/features/screens/patient/superat_page.dart';
import 'package:bitsxlamarato_frontend_2025/models/flashcard_models.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/sizes.dart';

Future<Flashcard> load() async => Flashcard(
      recommendation: 'Practica un repte.',
      reason: 'Una raó per fer-lo.',
      cognitiveAreas: [
        CognitiveArea(name: 'memory', percentage: 78),
        CognitiveArea(name: 'Concentració', percentage: 65),
        CognitiveArea(name: 'speed', percentage: 82),
        CognitiveArea(name: 'Multitasca', percentage: 55),
      ],
    );

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('front and back fit all viewports at scale $scale', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAtSizes(tester, () => const PatientShell(
        currentRoute: '/superat',
        child: SuperatPage(loadRecommendation: load),
      ), textScale: scale, act: () async {
        await tester.ensureVisible(find.text('Gira la targeta', skipOffstage: false));
        await tester.pump();
        await tester.tap(find.text('Gira la targeta'));
        await tester.pumpAndSettle();
        // On small screens the card's title has scrolled away, and a node far
        // outside the view has no semantics.
        await tester.ensureVisible(find.text('Per què', skipOffstage: false));
        await tester.pump();
      }, check: (_) {
        // The front stays laid out (it gives the card its height), but no
        // pointer and no screen reader gets to it.
        expect(find.text('El teu repte').hitTestable(), findsNothing);
        expect(find.semantics.byLabel(RegExp('El teu repte|Practica')), findsNothing);
        expect(find.semantics.byLabel(RegExp('Per què')), findsOne);
        expect(find.text('Memòria', skipOffstage: false), findsOneWidget);
        for (final share in ['28%', '23%', '29%', '20%']) {
          expect(find.text(share, skipOffstage: false), findsOneWidget);
        }
      });
      semantics.dispose();
    });
  }

  Future<void> open(WidgetTester tester, {bool reducedMotion = false}) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: child!,
      ),
      home: const Material(child: SuperatPage(loadRecommendation: load)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('the hidden face is out of reach of screen reader and keyboard',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    for (final (shown, hidden) in [
      ('El teu repte', 'Per què'),
      ('Per què', 'El teu repte'),
    ]) {
      expect(find.semantics.byLabel(RegExp(shown)), findsOne);
      expect(find.semantics.byLabel(RegExp(hidden)), findsNothing);
      // No focus stop inside either face: the button is the only control.
      final face = find
          .ancestor(of: find.text(hidden), matching: find.byType(ExcludeFocus))
          .first;
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final focused = FocusManager.instance.primaryFocus!.context!;
        expect(
            find.descendant(
                of: face,
                matching: find.byElementPredicate((e) => e == focused)),
            findsNothing);
      }
      await tester.tap(find.textContaining(RegExp('Gira|Torna al')));
      await tester.pumpAndSettle();
    }
    semantics.dispose();
  });

  for (final reduced in [false, true]) {
    testWidgets('the card turns at once only when motion is reduced ($reduced)',
        (tester) async {
      await open(tester, reducedMotion: reduced);
      await tester.tap(find.text('Gira la targeta'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('Per què').hitTestable(),
          reduced ? findsOneWidget : findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Per què').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('loading retry and empty copy', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: PatientShell(
        currentRoute: '/superat',
        child: SuperatPage(loadRecommendation: () async {
          if (++calls == 1) throw StateError('offline');
          return Flashcard();
        }),
      ),
    ));
    expect(find.text('S’està preparant la recomanació…'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('Comprova la connexió i torna-ho a provar.')).style!.fontSize, 18);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    expect(find.text('Cap recomanació disponible'), findsOneWidget);
  });
}
