import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the compact sidebar reveals its current entry above sign-out',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: const PatientShell(currentRoute: '/qr', child: SizedBox()),
    ));
    await tester.pumpAndSettle();

    final entry = find.text('Informe');
    final signOut = find.text('Tanca la sessió');
    expect(entry.hitTestable(), findsOneWidget);
    expect(signOut.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(entry).dy, lessThan(tester.getTopLeft(signOut).dy));
  });
}
