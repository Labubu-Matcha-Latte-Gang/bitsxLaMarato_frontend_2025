// The demo shows only its own people and asks the backend nothing.
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/doctor_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/widgets/patient_row.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';

void main() {
  setUp(signInDoctor);
  tearDown(signOut);

  testWidgets('after a signed-in list, the demo asks nothing and names nobody',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeBackend(
      people: {'real': ('Nom', 'Autèntic'), 'found': ('Nom', 'Trobat')},
      mine: ['real'],
      activity: {},
    );

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Widget app() => MaterialApp(
          theme: nsTheme(Brightness.dark),
          navigatorKey: NavigationService.navigatorKey,
          home: const DoctorPage(),
        );

    await tester.pumpWidget(app());
    await settle();
    await tester.enterText(find.byType(TextField), 'trobat');
    await settle();
    expect(find.text('Nom Autèntic'), findsNothing);
    expect(find.text('Nom Trobat'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await settle();
    expect(find.text('Nom Autèntic'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'trobat');
    await settle();
    final signedIn = api.requests.length;

    // The same page is on the screen when the session changes.
    await DemoMode.activate(role: 'doctor');
    await tester.pump();
    expect(find.text('Nom Autèntic'), findsNothing);
    expect(find.text('Nom Trobat'), findsNothing);
    expect(PatientRepository.instance.patients, isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await settle();
    expect(find.byType(PatientRow), findsNWidgets(4));
    expect(find.text('Nom Autèntic'), findsNothing);

    Finder button(String label) => find.byWidgetPredicate(
        (w) => w is NsButton && (w.semanticLabel ?? w.label) == label);

    await tester.enterText(find.byType(TextField), 'anna');
    await settle();
    await tester.tap(button('Afegeix Anna Prova'));
    await settle();
    expect(find.byType(PatientRow), findsNWidgets(5));
    await tester.ensureVisible(button('Desvincula Anna Prova'));
    await tester.pump();
    await tester.tap(button('Desvincula Anna Prova'));
    await settle();
    expect(find.byType(PatientRow), findsNWidgets(4));
    expect(api.requests, hasLength(signedIn));

    await DemoMode.deactivate();
    await tester.pump();
    expect(find.text('Demo Pacient'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
