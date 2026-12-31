import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/doctor_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is NsIconButton && w.label == label);

void main() {
  setUp(signInDoctor);
  tearDown(signOut);

  testWidgets('bar with logo, theme and sign-out at every size',
      (tester) async {
    await pumpAtSizes(
      tester,
      () => const DoctorShell(child: Text('contingut')),
      check: (size) {
        expect(find.text('NeuroSight'), findsOneWidget);
        expect(_button('Canvia entre tema clar i fosc'), findsOneWidget);
        expect(_button('Tanca la sessió'), findsOneWidget);
      },
    );
  });

  testWidgets('on the patient page the bar gives way on phones',
      (tester) async {
    await pumpAtSizes(
      tester,
      () => const DoctorShell(detail: true, child: Text('contingut')),
      check: (size) {
        final hidden = size.width < 600 || size == const Size(844, 390);
        expect(find.text('NeuroSight'), hidden ? findsNothing : findsOneWidget,
            reason: '$size');
      },
    );
  });

  testWidgets('sign-out asks first and empties the session', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      onGenerateRoute: (settings) => MaterialPageRoute(
        builder: (_) => const DoctorShell(child: Text('contingut')),
      ),
    ));
    await tester.tap(_button('Tanca la sessió'));
    await tester.pumpAndSettle();
    expect(find.text('Tornaràs a la pàgina d’inici.'), findsOneWidget);
    await tester.tap(find.widgetWithText(NsButton, 'Tanca la sessió'));
    await tester.pumpAndSettle();
    expect(SessionManager.kind.value, SessionKind.none);
  });
}
