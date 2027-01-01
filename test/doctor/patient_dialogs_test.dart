// The report and the QR code, opened from the patient page. All people and
// figures are invented.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/dialogs/patient_qr_dialog.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/patient_page.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/colour_choice.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_dialog.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/qr_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

final _now = DateTime(2025, 12, 22, 12);
const _email = 'real@exemple.test';
final _key = patientKey(_email);
final _pdf = Uint8List.fromList('%PDF-sample'.codeUnits);
final _code = 'data:image/svg+xml;base64,${base64Encode(utf8.encode('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2 2"><path d="M0 0h1v1H0z"/></svg>'))}';
const _busy = 'S’està preparant l’informe…';
const _done = 'L’informe s’ha descarregat.';
const _failed = 'No s’ha pogut descarregar l’informe.';

void main() {
  late PatientRepository repository;
  late FakeBackend api;
  final downloads = <String>[];
  final saved = <(String, Uint8List, String)>[];
  final asked = <String>[];
  Completer<Uint8List>? report;
  Completer<Map<String, dynamic>>? qr;
  Object? saveError;

  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });

  setUp(() async {
    await signInDoctor();
    repository = PatientRepository();
    api = FakeBackend(
        people: {'real': ('Nom', 'Autèntic')}, mine: ['real'], activity: {});
    api.records['real'] = {
      ...recordJson('real', 'Nom', 'Autèntic'),
      'scores': [
        {
          'activity_title': 'Memory Animals',
          'completed_at': _now.toUtc().toIso8601String(),
          'score': 8,
          'seconds_to_finish': 60,
        }
      ],
    };
    downloads.clear();
    saved.clear();
    asked.clear();
    report = null;
    qr = null;
    saveError = null;
  });

  tearDown(() async {
    repository.dispose();
    await signOut();
  });

  Widget page([String? id]) => PatientPage(
        id: id ?? _key,
        repository: repository,
        now: () => _now,
        download: (email) {
          downloads.add(email);
          return report?.future ?? Future.value(_pdf);
        },
        save: (name, bytes, mime) async {
          if (saveError != null) throw saveError!;
          saved.add((name, bytes, mime));
        },
        generateQr: (email) {
          asked.add(email);
          return qr?.future ??
              Future.value({'success': true, 'qr_code': _code});
        },
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester,
      {String? id, Size size = const Size(1440, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: page(id),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 11));
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is NsButton && w.label == label);

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(button(label));
    await settle(tester);
  }

  NavigatorState navigator() => NavigationService.navigatorKey.currentState!;

  /// Nothing of the patient, no dialog, nothing saved, no word about it.
  void expectNothing() {
    for (final text in ['Nom', _email, _done, _failed]) {
      expect(find.textContaining(text, findRichText: true), findsNothing,
          reason: text);
    }
    expect(find.byType(NsDialog), findsNothing);
    expect(find.byType(QrView), findsNothing);
    expect(saved, isEmpty);
  }

  Future<void> anotherDoctor(WidgetTester tester) async {
    await SessionManager.saveUserData({
      'email': 'altre@exemple.test',
      'name': 'Altre',
      'surname': 'Metge',
      'user_type': 'doctor',
    });
    await settle(tester);
  }

  testWidgets('signed in: one download however often pressed, one saved PDF',
      (tester) async {
    report = Completer();
    await open(tester);
    await press(tester, 'Descarrega l’informe');
    expect(button('Descarrega l’informe'), findsNothing);
    expect(tester.widget<NsButton>(button(_busy)).onPressed, isNull);
    await tester.tap(button(_busy), warnIfMissed: false);
    await settle(tester);
    expect(downloads, [_email]);
    report!.complete(_pdf);
    await settle(tester);
    expect(saved, [('informe_Nom_Autèntic.pdf', _pdf, 'application/pdf')]);
    expect(find.text(_done), findsOneWidget);
    expect(button('Descarrega l’informe'), findsOneWidget);
    expect(find.byType(NsDialog), findsNothing);
    await close(tester);
  });

  testWidgets('a second press before the next frame asks once', (tester) async {
    report = Completer();
    await open(tester);
    final pressed =
        tester.widget<NsButton>(button('Descarrega l’informe')).onPressed!;
    pressed();
    pressed();
    expect(downloads, [_email]);
    report!.complete(_pdf);
    await settle(tester);
    await close(tester);
  });

  for (final from in ['the download', 'the saving']) {
    testWidgets('a failure of $from says so, without address or reason',
        (tester) async {
      final error = Exception('https://apibits.kire.ovh/report/$_email');
      if (from == 'the saving') {
        saveError = error;
      } else {
        report = Completer();
      }
      await open(tester);
      await press(tester, 'Descarrega l’informe');
      report?.completeError(error);
      await settle(tester);
      expect(find.text(_failed), findsOneWidget);
      expect(find.textContaining('apibits'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(saved, isEmpty);
      expect(button('Descarrega l’informe'), findsOneWidget);
      await close(tester);
    });
  }

  for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
    ('the session ends', (tester) async {
      await DemoMode.activate(role: 'doctor');
      await settle(tester);
    }),
    ('another doctor signs in', anotherDoctor),
    ('the page is replaced', (tester) async {
      navigator().pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const Text('fora')));
      // Before the old page's way out has ended: it is still mounted.
      await tester.pump();
    }),
    ('another page lies over it', (tester) async {
      navigator()
          .push(MaterialPageRoute<void>(builder: (_) => const Text('fora')));
      await settle(tester);
    }),
  ]) {
    testWidgets('a report that arrives after $name is dropped', (tester) async {
      report = Completer();
      await open(tester);
      await press(tester, 'Descarrega l’informe');
      await leave(tester);
      report!.complete(_pdf);
      await settle(tester);
      expect(saved, isEmpty);
      expect(find.text(_done), findsNothing);
      await close(tester);
    });
  }

  testWidgets('QR: asked for with the email, coloured, warned, then expires',
      (tester) async {
    qr = Completer();
    await open(tester);
    expect(asked, isEmpty);
    await press(tester, 'Codi QR');
    expect(find.text('Codi QR de l’informe'), findsOneWidget);
    expect(find.text('S’està generant…'), findsOneWidget);
    expect(asked, [_email]);
    tester.takeAnnouncements();
    qr!.complete({'success': true, 'qr_code': _code});
    await settle(tester);
    expect(find.byType(QrView), findsOneWidget);
    expect(find.text('El codi caduca al cap de 10 minuts.'), findsOneWidget);
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['El codi QR està a punt.']);
    expect(find.textContaining('mostra'), findsNothing);

    tester
        .widget<ColourChoice>(find.byType(ColourChoice))
        .onChanged(Colors.white, Colors.black);
    await settle(tester);
    expect(
        find.textContaining('El color de farciment ha de ser més fosc'),
        findsOneWidget);
    expect(tester.widget<QrView>(find.byType(QrView)).fill, Colors.white);
    expect(asked, hasLength(1));

    await tester.pump(const Duration(minutes: 9));
    expect(find.byType(QrView), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(find.byType(QrView), findsNothing);
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['El codi ha caducat.']);
    qr = null;
    await press(tester, 'Genera el QR');
    expect(find.byType(QrView), findsOneWidget);
    expect(asked, hasLength(2));
    await press(tester, 'Tanca');
    expect(find.byType(NsDialog), findsNothing);
    await close(tester);
  });

  for (final thrown in [false, true]) {
    testWidgets(
        'QR: a failure shows no reason, then retries '
        '(${thrown ? 'thrown' : 'answered'})', (tester) async {
      qr = Completer();
      await open(tester);
      await press(tester, 'Codi QR');
      final reason = 'Exception: https://apibits.kire.ovh/qr $_email';
      thrown
          ? qr!.completeError(Exception(reason))
          : qr!.complete({'success': false, 'error': reason});
      await settle(tester);
      expect(find.text('No s’ha pogut generar el codi QR'), findsOneWidget);
      expect(find.textContaining('apibits'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      // Once, in the page's header behind the dialog.
      expect(find.textContaining(_email), findsOneWidget);
      qr = null;
      await press(tester, 'Torna-ho a provar');
      expect(find.byType(QrView), findsOneWidget);
      await close(tester);
    });
  }

  for (final (name, label) in [
    ('the QR dialog', 'Codi QR'),
    ('the report dialog', 'Descarrega l’informe'),
  ]) {
    testWidgets('$name closes when the session ends', (tester) async {
      // The report has a dialog in the demo only, so the demo it is.
      final demo = label != 'Codi QR';
      if (demo) await DemoMode.activate(role: 'doctor');
      await open(tester, id: demo ? patientKey('demo@exemple.test') : null);
      await press(tester, label);
      expect(find.byType(NsDialog), findsOneWidget);
      demo ? await DemoMode.deactivate() : await anotherDoctor(tester);
      await settle(tester);
      expect(find.textContaining('Demo Pacient', findRichText: true),
          findsNothing);
      expectNothing();
      await close(tester);
    });
  }

  testWidgets('the QR dialog closes with a colour sheet open over it',
      (tester) async {
    await open(tester);
    await press(tester, 'Codi QR');
    await tester.tap(find.byType(NsPressable).hitTestable().first);
    await settle(tester);
    expect(find.byType(NsDialog), findsNWidgets(2));
    await anotherDoctor(tester);
    expect(find.byType(QrView), findsNothing);
    expect(find.text('Codi QR de l’informe'), findsNothing);
    await close(tester);
  });

  for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
    ('the session ends', anotherDoctor),
    ('the dialog is closed', (tester) async {
      navigator().pop();
      await settle(tester);
    }),
    ('a page lies over it', (tester) async {
      navigator()
          .push(MaterialPageRoute<void>(builder: (_) => const Text('fora')));
      await settle(tester);
    }),
  ]) {
    testWidgets('a QR code that arrives after $name is not shown',
        (tester) async {
      qr = Completer();
      await open(tester);
      await press(tester, 'Codi QR');
      await leave(tester);
      qr!.complete({'success': true, 'qr_code': _code});
      await settle(tester);
      expect(find.byType(QrView), findsNothing);
      expect(find.byType(NsDialog), findsNothing);
      // A dialog under another page is not built: back to it before trusting
      // that it went.
      if (name == 'a page lies over it') {
        navigator().pop();
        await settle(tester);
        expect(find.byType(QrView), findsNothing);
        expect(find.byType(NsDialog), findsNothing);
      }
      await close(tester);
    });
  }

  testWidgets('the demo shows its report and code and asks nobody',
      (tester) async {
    await DemoMode.activate(role: 'doctor');
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Without generateQr: the real way, which the demo answers itself.
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: PatientPage(
          id: patientKey('demo@exemple.test'),
          repository: repository,
          // The real clock, as the demo's records are built.
          download: (email) async {
            downloads.add(email);
            return _pdf;
          },
          save: (name, bytes, mime) async => saved.add((name, bytes, mime))),
    ));
    await settle(tester);
    await press(tester, 'Descarrega l’informe');
    expect(find.text('Informe de Demo Pacient'), findsOneWidget);
    for (final text in [
      'A la demo, l’informe es mostra aquí i no es descarrega cap PDF.',
      'Dades del pacient',
      'Demo Pacient, 45 anys. Deteriorament cognitiu lleu. '
          'Rehabilitació cognitiva.',
      'Interpretació generada per IA',
      'Text de mostra, igual per a tots els pacients de la demo.',
      'Resultats',
      'Memory Animals',
      'Wordle Fàcil',
      'Stroop Test',
    ]) {
      // "Resultats" is a tab too.
      expect(find.text(text), findsNWidgets(text == 'Resultats' ? 2 : 1),
          reason: text);
    }
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
        find.bySemanticsLabel(
            RegExp(r'^Activitat: Memory Animals, Puntuació: \d+, Temps: ')),
        findsOneWidget);
    semantics.dispose();
    await press(tester, 'Tanca');
    await press(tester, 'Codi QR');
    expect(find.byType(QrView), findsOneWidget);
    expect(find.text('Codi de mostra. No conté dades reals.'), findsOneWidget);
    expect(find.byType(ColourChoice), findsNothing);
    // The sample does not expire.
    await tester.pump(const Duration(minutes: 11));
    expect(find.byType(QrView), findsOneWidget);
    expect(downloads, isEmpty);
    expect(saved, isEmpty);
    expect(api.requests, isEmpty);
    await close(tester);
  });

  testWidgets('a QA build may show the demo the colour choice', (tester) async {
    await DemoMode.activate(role: 'doctor');
    await open(tester, id: patientKey('demo@exemple.test'));
    showPatientQrDialog(tester.element(find.byType(PatientPage)),
        repository: repository, email: 'demo@exemple.test', colours: true);
    await settle(tester);
    expect(find.byType(ColourChoice), findsOneWidget);
    expect(find.textContaining('Cal més contrast'), findsOneWidget);
    await close(tester);
  });

  testWidgets('every size: both dialogs and the busy button', (tester) async {
    for (final scale in [1.0, 1.3]) {
      report = Completer();
      await pumpAtSizes(tester, page, textScale: scale, act: () async {
        await settle(tester);
        await tester.ensureVisible(button('Codi QR'));
        await press(tester, 'Codi QR');
        expect(find.byType(QrView), findsOneWidget);
      });
      await pumpAtSizes(tester, page, textScale: scale, act: () async {
        await settle(tester);
        await press(tester, 'Descarrega l’informe');
        expect(button(_busy), findsOneWidget);
      });
    }
    await DemoMode.activate(role: 'doctor');
    for (final scale in [1.0, 1.3]) {
      await pumpAtSizes(tester, () => page(patientKey('demo@exemple.test')),
          textScale: scale, act: () async {
        await settle(tester);
        await press(tester, 'Descarrega l’informe');
        expect(find.text('Informe de Demo Pacient'), findsOneWidget);
      });
    }
    await tester.pump(const Duration(minutes: 11));
  });
}
