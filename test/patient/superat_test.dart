import 'package:bitsxlamarato_frontend_2025/features/screens/patient/superat_page.dart';
import 'package:bitsxlamarato_frontend_2025/models/flashcard_models.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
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
      await pumpAtSizes(tester, () => const PatientShell(
        currentRoute: '/superat',
        child: SuperatPage(loadRecommendation: load),
      ), textScale: scale, act: () async {
        await tester.ensureVisible(find.text('Gira la targeta', skipOffstage: false));
        await tester.pump();
        await tester.tap(find.text('Gira la targeta'));
        await tester.pump();
      }, check: (_) {
        expect(find.text('El teu repte'), findsNothing);
        expect(find.text('Memòria', skipOffstage: false), findsOneWidget);
        for (final share in ['28%', '23%', '29%', '20%']) {
          expect(find.text(share, skipOffstage: false), findsOneWidget);
        }
      });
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
