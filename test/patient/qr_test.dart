import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/domain/contrast.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/qr_page.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/qr_view.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

final _code = 'data:image/svg+xml;base64,${base64Encode(utf8.encode(
  '<svg viewBox="0 0 2 2" xmlns="http://www.w3.org/2000/svg">'
  '<rect width="2" height="2" fill="#FFFFFF"/>'
  '<path d="M0 0h1v1h-1z" fill="#000000"/></svg>',
))}';

Future<Map<String, dynamic>> _ok() async =>
    {'success': true, 'qr_code': _code};

Widget _shell(Future<Map<String, dynamic>> Function() generate) => PatientShell(
      currentRoute: '/qr',
      child: QrPage(generate: generate),
    );

Future<void> _show(
    WidgetTester tester, Future<Map<String, dynamic>> Function() generate,
    {Size size = const Size(1440, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark), home: _shell(generate)));
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// What a screen reader was told since the last call.
List<String> _said(WidgetTester tester) =>
    [for (final a in tester.takeAnnouncements()) a.message];

/// The size the text is drawn at, inherited or its own.
double _size(WidgetTester tester, String text) => tester
    .widget<RichText>(find
        .descendant(of: find.text(text), matching: find.byType(RichText))
        .first)
    .text
    .style!
    .fontSize!;

Finder _swatch(String name, String hex) => find.bySemanticsLabel('$name $hex');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
  });

  tearDown(DemoMode.deactivate);

  for (final scale in [1.0, 2.0]) {
    for (final state in ['new', 'how', 'colours', 'sheet', 'error']) {
      testWidgets('$state fits all viewports at scale $scale', (tester) async {
        await pumpAtSizes(
          tester,
          () => _shell(state == 'error' ? () async => {'success': false} : _ok),
          textScale: scale,
          act: state == 'new'
              ? null
              : () async {
                  await _press(tester, find.text('Genera el QR'));
                  if (state == 'colours' || state == 'sheet') {
                    await _press(tester, find.text('Colors'));
                  }
                  if (state == 'sheet') {
                    await _press(
                        tester, _swatch('Color de farciment', '#0F172A'));
                    expect(find.byType(Slider), findsNWidgets(3));
                  }
                },
        );
      });
    }
  }

  testWidgets('a code is asked for only after the press, and once',
      (tester) async {
    var calls = 0;
    final answer = Completer<Map<String, dynamic>>();
    await _show(tester, () {
      calls++;
      return answer.future;
    });
    expect(calls, 0);
    await tester.tap(find.text('Genera el QR'));
    await tester.pump();
    expect(find.text('S’està generant…'), findsOneWidget);
    await tester.tap(find.text('S’està generant…'));
    expect(calls, 1);
    expect(_said(tester), ['S’està generant…']);
    answer.complete({'success': true, 'qr_code': _code});
    await tester.pumpAndSettle();
    expect(_said(tester), ['El codi QR està a punt.']);
    expect(find.byType(QrView), findsOneWidget);
    expect(_size(tester, 'Com fer-ho'), 18);
    expect(find.text('El codi caduca al cap de 10 minuts.'), findsOneWidget);

    await _press(tester, find.text('Colors'));
    expect(find.text('Contrast 17,9:1. Es llegeix bé.'), findsOneWidget);
    await _press(tester, _swatch('Color de farciment', '#0F172A'));
    expect(_size(tester, 'Tonalitat'), 18);
    expect(_size(tester, 'Aplicar'), 18);
    expect(find.byType(Slider), findsNWidgets(3));
    await tester.enterText(find.byType(TextField), '#A9C4EE');
    await tester.pump();
    await _press(tester, find.text('Aplicar'));

    expect(tester.widget<QrView>(find.byType(QrView)).fill,
        const Color(0xFFA9C4EE));
    expect(
        find.text(
            'Contrast 1,8:1. Cal més contrast perquè el QR es pugui llegir.'),
        findsOneWidget);
    await _press(tester, find.text('Torna als colors originals'));
    expect(tester.widget<QrView>(find.byType(QrView)).fill, qrDefaultFill);
    expect(find.text('Torna als colors originals'), findsNothing);
    expect(calls, 1);
  });

  testWidgets('a slider changes the background; Cancel keeps it',
      (tester) async {
    await _show(tester, _ok);
    await _press(tester, find.text('Genera el QR'));
    await _press(tester, find.text('Colors'));

    Future<void> darken() async {
      await _press(tester, _swatch('Color de fons', '#FFFFFF'));
      // Lightness, the last slider, to its left end.
      await tester.drag(find.byType(Slider).last, const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '#000000');
    }

    await darken();
    await _press(tester, find.text('Cancel·lar'));
    expect(tester.widget<QrView>(find.byType(QrView)).back, qrDefaultBack);
    await darken();
    await _press(tester, find.text('Aplicar'));
    expect(tester.widget<QrView>(find.byType(QrView)).back,
        const Color(0xFF000000));
  });

  testWidgets('a code goes after ten minutes and can be made again',
      (tester) async {
    await _show(tester, _ok);
    await _press(tester, find.text('Genera el QR'));
    await tester.pump(const Duration(minutes: 9, seconds: 50));
    expect(find.byType(QrView), findsOneWidget);
    _said(tester);
    await tester.pump(const Duration(seconds: 11));
    expect(find.byType(QrView), findsNothing);
    expect(_said(tester), ['El codi ha caducat.']);
    await _press(tester, find.text('Genera el QR'));
    expect(find.byType(QrView), findsOneWidget);
  });

  testWidgets('the sample code of the demo stays', (tester) async {
    await DemoMode.activate(role: 'patient');
    await _show(tester, _ok);
    await _press(tester, find.text('Genera el QR'));
    await tester.pump(const Duration(minutes: 11));
    expect(find.byType(QrView), findsOneWidget);
  });

  testWidgets('a code lighter than its background is warned about',
      (tester) async {
    await _show(tester, _ok);
    await _press(tester, find.text('Genera el QR'));
    await _press(tester, find.text('Colors'));
    for (final (name, old, hex) in [
      ('Color de fons', '#FFFFFF', '#000000'),
      ('Color de farciment', '#0F172A', '#FFFFFF'),
    ]) {
      await _press(tester, _swatch(name, old));
      await tester.enterText(find.byType(TextField), hex);
      await _press(tester, find.text('Aplicar'));
    }
    expect(find.textContaining('Es llegeix bé'), findsNothing);
    expect(find.textContaining('més fosc que el de fons'), findsOneWidget);
    await _press(tester, find.text('Torna als colors originals'));
    expect(find.text('Contrast 17,9:1. Es llegeix bé.'), findsOneWidget);
  });

  testWidgets('a failure says so in 18 px and can be tried again',
      (tester) async {
    var calls = 0;
    await _show(tester,
        () async => ++calls == 1 ? {'success': false, 'error': 'x'} : _ok());
    await _press(tester, find.text('Genera el QR'));
    expect(find.text('No s’ha pogut generar el codi QR'), findsOneWidget);
    expect(_size(tester, 'Comprova la connexió i torna-ho a provar.'), 18);
    await _press(tester, find.text('Torna-ho a provar'));
    expect(find.byType(QrView), findsOneWidget);
  });

  testWidgets('an answer that is not a picture is a failure', (tester) async {
    await _show(tester,
        () async => {'success': true, 'qr_code': 'https://example.test/q.png'});
    await _press(tester, find.text('Genera el QR'));
    expect(find.text('No s’ha pogut generar el codi QR'), findsOneWidget);
  });

  testWidgets('the demo shows the sample code from its own store',
      (tester) async {
    await DemoMode.activate(role: 'patient');
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: const PatientShell(currentRoute: '/qr', child: QrPage()),
    ));
    await tester.pumpAndSettle();
    await _press(tester, find.text('Genera el QR'));
    expect(find.byType(QrView), findsOneWidget);
    expect(
        find.text('Codi de mostra. No conté dades reals.'), findsOneWidget);
  });
}
