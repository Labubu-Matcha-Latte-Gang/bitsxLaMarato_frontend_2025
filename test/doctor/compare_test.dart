// The compare bar and dialog, reached through the doctor's list.
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/doctor_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/widgets/doctor_table.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

void main() {
  late PatientRepository repository;

  setUp(() async {
    await signInDoctor();
    await DemoMode.activate(role: 'doctor');
    repository = PatientRepository();
  });

  tearDown(() async {
    repository.dispose();
    await signOut();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder button(String label) => find.byWidgetPredicate(
      (w) => w is NsButton && (w.semanticLabel ?? w.label) == label);

  Future<void> tick(WidgetTester tester, String name) async {
    final box = find.byWidgetPredicate((w) =>
        w is Checkbox && w.semanticLabel == 'Selecciona $name per comparar');
    await tester.ensureVisible(box);
    await tester.pump();
    await tester.tap(box);
    await tester.pump();
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: DoctorPage(repository: repository),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  /// The row of the open dialog's table that starts with [name].
  List<String> row(WidgetTester tester, String name) => tester
      .widget<DoctorTable>(find.byType(DoctorTable))
      .rows
      .firstWhere((r) => r.first == name)
      .sublist(1);

  testWidgets('two ticked patients compare, one does not', (tester) async {
    await open(tester);
    expect(button('Compara'), findsNothing);
    await tick(tester, 'Demo Pacient');
    expect(find.text('1 pacient seleccionat'), findsOneWidget);
    expect(tester.widget<NsButton>(button('Compara')).onPressed, isNull);
    await tester.tap(button('Compara'));
    await settle(tester);
    expect(find.byType(DoctorTable), findsNothing);

    await tick(tester, 'Maria Exemple');
    expect(find.text('2 pacients seleccionats'), findsOneWidget);
    await tester.tap(button('Compara'));
    await settle(tester);
    expect(find.text('Comparativa de pacients'), findsOneWidget);
    expect(tester.widget<DoctorTable>(find.byType(DoctorTable)).header,
        ['Dada', 'Demo Pacient', 'Maria Exemple']);
    expect(row(tester, 'Edat'), ['45', '68']);
    // A screen reader gets a row at a time, each value with its column.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
        find.bySemanticsLabel(
            'Dada: Edat, Demo Pacient: 45, Maria Exemple: 68'),
        findsOneWidget);
    expect(find.bySemanticsLabel('68'), findsNothing);
    semantics.dispose();
    expect(row(tester, 'Pes (kg)'), ['62,0', '55,0']);
    expect(row(tester, 'Alçada (cm)'), ['165', '158']);
    expect(row(tester, 'Darrera sessió').last, 'Ahir, 18:20');
    expect(row(tester, 'Puntuació global'), ['85', '74']);
    expect(row(tester, 'Canvi en 4 setmanes'), ['−8', '+8']);
    expect(row(tester, 'Dies amb activitat, de 14'), ['12', '10']);
    expect(row(tester, 'Darrera puntuació'), ['85', '75']);
    // A daily and a diary answer each; the design prints 1.
    expect(row(tester, 'Preguntes contestades'), ['2', '2']);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(DoctorTable), findsNothing);
    await close(tester);
  });

  testWidgets('columns follow the list, and end with the session',
      (tester) async {
    await open(tester);
    for (final name in [
      'Joan Mostra',
      'Pere Fictici',
      'Demo Pacient',
      'Maria Exemple',
    ]) {
      await tick(tester, name);
    }
    await tester.tap(button('Compara'));
    await settle(tester);
    expect(tester.widget<DoctorTable>(find.byType(DoctorTable)).header.skip(1),
        ['Demo Pacient', 'Maria Exemple', 'Joan Mostra', 'Pere Fictici']);
    expect(row(tester, 'Darrera puntuació'), ['85', '75', '72', '83']);

    await DemoMode.deactivate();
    await tester.pump();
    expect(find.byType(DoctorTable), findsNothing);
    expect(find.text('Demo Pacient'), findsNothing);
    expect(button('Compara'), findsNothing);
    await close(tester);
  });

  testWidgets('bar and dialog fit every size', (tester) async {
    await pumpAtSizes(
      tester,
      () => DoctorPage(repository: repository),
      act: () async {
        await settle(tester);
        await tick(tester, 'Demo Pacient');
        await tick(tester, 'Maria Exemple');
        await tester.tap(button('Compara'));
        await settle(tester);
      },
      check: (_) => expect(find.byType(DoctorTable), findsOneWidget),
    );
    await tester.pump(const Duration(seconds: 6));
  });
}
