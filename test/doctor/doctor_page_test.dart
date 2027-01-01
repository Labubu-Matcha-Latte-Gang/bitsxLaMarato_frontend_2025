import 'dart:async';

import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/doctor_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/widgets/patient_row.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/widgets/sparkline.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/chips.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/state_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

final _now = DateTime(2025, 12, 22, 12);

Map<String, dynamic> _score(int daysAgo, double score) => {
      'activity_title': 'Memory Animals',
      'completed_at':
          _now.subtract(Duration(days: daysAgo)).toUtc().toIso8601String(),
      'score': score,
      'seconds_to_finish': 60,
    };

/// One score in each of the windows [from] days ago and younger.
Map<String, dynamic> _weeks(List<double> scores, {int from = 0}) => {
      'scores': [
        for (final (i, score) in scores.indexed)
          _score(from + 7 * (scores.length - 1 - i), score),
      ],
    };

const _people = {
  'stable': ('Anna', 'Estable'),
  'falling': ('Berta', 'Baixada'),
  'idle': ('Carles', 'Absent'),
  'new': ('Dídac', 'Nou'),
  'other': ('Gal·la', 'Forana'),
};

FakeBackend _backend([List<String>? mine]) => FakeBackend(
      people: Map.of(_people),
      mine: mine ?? ['stable', 'falling', 'idle', 'new'],
      activity: {
        'stable': _weeks([7, 7, 7, 7, 7]),
        'falling': _weeks([9, 9, 9, 8, 8]),
        'idle': _weeks([8, 8], from: 12),
      },
    );

void main() {
  late PatientRepository repository;

  setUp(() async {
    await signInDoctor();
    repository = PatientRepository();
  });

  tearDown(() async {
    repository.dispose();
    await signOut();
  });

  Widget page() => DoctorPage(repository: repository, now: () => _now);

  /// Lets requests, the 300 ms of the search and the animations finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester,
      {Size size = const Size(1440, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      onGenerateRoute: (settings) => MaterialPageRoute(
        settings: settings,
        builder: (_) => settings.name == '/'
            ? page()
            : Text('${settings.name} ${settings.arguments}'),
      ),
    ));
    await settle(tester);
  }

  Finder button(String label) => find.byWidgetPredicate((w) =>
      w is NsButton && (w.semanticLabel ?? w.label) == label);

  Finder chip(String label) =>
      find.byWidgetPredicate((w) => w is NsChip && w.label == label);

  List<String> names(WidgetTester tester) => [
        for (final row in tester.widgetList<PatientRow>(find.byType(PatientRow)))
          row.entry.profile.name,
      ];

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('flagged first, then the order of the list, with reasons',
      (tester) async {
    _backend();
    await open(tester);
    expect(names(tester), ['Berta', 'Carles', 'Anna', 'Dídac']);
    expect(chip('Tots (4)'), findsOneWidget);
    expect(chip('Per revisar (2)'), findsOneWidget);
    expect(find.text('Baixa 10 punts en 4 setmanes'), findsOneWidget);
    expect(find.text('Fa 12 dies sense activitat'), findsOneWidget);
    expect(find.text('Res a destacar'), findsOneWidget);
    expect(find.text('Espai del metge, Laia Prova'), findsOneWidget);
    expect(find.textContaining('ha baixat 5 punts o més en 4 setmanes, o que fa 7 dies'),
        findsOneWidget);
    await close(tester);
  });

  testWidgets('a patient without data is not flagged', (tester) async {
    _backend(['new']);
    await open(tester);
    expect(find.text('Encara sense dades'), findsOneWidget);
    expect(find.text('Sense puntuacions'), findsOneWidget);
    expect(find.textContaining('Sense respostes'), findsOneWidget);
    expect(find.textContaining('—'), findsOneWidget);
    expect(find.byType(Sparkline), findsNothing);
    expect(chip('Per revisar (0)'), findsOneWidget);

    await tester.tap(chip('Per revisar (0)'));
    await settle(tester);
    expect(find.byType(PatientRow), findsNothing);
    expect(find.text('Cap pacient per revisar'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the filter keeps only the flagged', (tester) async {
    _backend();
    await open(tester);
    await tester.tap(chip('Per revisar (2)'));
    await settle(tester);
    expect(names(tester), ['Berta', 'Carles']);
    await close(tester);
  });

  testWidgets('a row opens by its name and keyboard, without the email',
      (tester) async {
    _backend(['stable']);
    await open(tester);
    expect(find.textContaining('@'), findsNothing);
    // The link takes the focus after the search field and the two chips.
    final name = tester.element(find.text('Anna Estable'));
    Focus.of(name).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    final email = 'stable@exemple.test';
    expect(find.text('/doctor/patient?p=${patientKey(email)} $email'),
        findsOneWidget);
    await close(tester);
  });

  testWidgets('a tap on the row opens it, one on the checkbox does not',
      (tester) async {
    _backend(['stable']);
    await open(tester);
    await tester.tap(find.byType(Checkbox));
    await settle(tester);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(find.byType(PatientRow), findsOneWidget);
    await tester.tap(find.text('Res a destacar'));
    await settle(tester);
    expect(find.textContaining('/doctor/patient?p='), findsOneWidget);
    await close(tester);
  });

  testWidgets('texts for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    _backend(['falling']);
    await open(tester);
    for (final label in [
      'Selecciona Berta Baixada per comparar',
      'Desvincula Berta Baixada',
      'Puntuació global: 80, −10 punts en 4 setmanes',
      'Darrera sessió: Avui, 12:00',
      'Regularitat: 2 de 14 dies',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    expect(find.bySemanticsLabel('Berta Baixada'), findsOneWidget);
    semantics.dispose();
    await close(tester);
  });

  testWidgets('loading, failure and retry', (tester) async {
    final api = _backend()..statuses['/mine'] = 500;
    final gate = api.gates['/mine'] = Completer<void>();
    await open(tester);
    expect(find.text('S’estan carregant els pacients…'), findsOneWidget);
    gate.complete();
    await settle(tester);
    expect(find.text('No s’han pogut carregar els pacients'), findsOneWidget);
    api.statuses.clear();
    await tester.tap(button('Torna-ho a provar'));
    await settle(tester);
    expect(find.byType(PatientRow), findsNWidgets(4));
    await close(tester);
  });

  testWidgets('one patient without data after an error', (tester) async {
    final api = FakeBackend(people: Map.of(_people), mine: ['stable', 'new'])
      ..statuses['stable@exemple.test'] = 500;
    await open(tester);
    const message = 'No s’han pogut carregar les dades d’aquest pacient.';
    expect(find.text(message), findsOneWidget);
    api.statuses.clear();
    await tester.tap(button('Torna-ho a provar: Anna Estable'));
    await settle(tester);
    expect(find.text(message), findsNothing);
    await close(tester);
  });

  testWidgets('every size, with rows, searching and empty', (tester) async {
    for (final mine in [
      ['stable', 'falling', 'idle', 'new'],
      <String>[],
    ]) {
      _backend(mine);
      await pumpAtSizes(tester, page, act: () => settle(tester));
    }
    _backend();
    await pumpAtSizes(tester, page, act: () async {
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'an');
      await settle(tester);
    });
    await close(tester);
  });

  testWidgets('rows fit narrow phones and the widths between', (tester) async {
    _backend();
    for (final width in [320.0, 374.0, 375.0, 599.0, 600.0, 1079.0, 1080.0]) {
      await open(tester, size: Size(width, 800));
      expect(tester.takeException(), isNull, reason: '$width');
      await tester.pumpWidget(const SizedBox());
    }
    await close(tester);
  });

  testWidgets('search: own list without accents, others with "Afegeix"',
      (tester) async {
    final api = _backend();
    await open(tester);
    await tester.enterText(find.byType(TextField), 'd');
    await settle(tester);
    expect(find.byType(PatientRow), findsNWidgets(4));
    expect(api.requests, hasLength(1));

    await tester.enterText(find.byType(TextField), 'did');
    await tester.pump(const Duration(milliseconds: 250));
    expect(names(tester), ['Dídac']);
    expect(api.requests, hasLength(1), reason: 'not before 300 ms');
    await settle(tester);
    expect(api.requests.last, '/user/doctor/patients/search?q=did&limit=12');
    expect(chip('Tots (4)'), findsNothing);

    tester.takeAnnouncements();
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    // Said once typing has paused.
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['1 resultat']);
    expect(find.byType(PatientRow), findsNothing);
    expect(find.text('Cap dels teus pacients coincideix amb la cerca.'),
        findsOneWidget);
    expect(find.text('Gal·la Forana'), findsOneWidget);
    expect(button('Afegeix Gal·la Forana'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['Cap resultat']);
    expect(find.text('Cap pacient coincideix amb la cerca'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a late answer is dropped', (tester) async {
    final api = _backend();
    await open(tester);
    final gate = api.gates['/search'] = Completer<void>();
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    api.gates.clear();
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(find.text('Cap pacient coincideix amb la cerca'), findsOneWidget);
    gate.complete();
    await settle(tester);
    expect(find.text('Gal·la Forana'), findsNothing);
    expect(find.text('Cap pacient coincideix amb la cerca'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a failed search does not claim that nobody matches',
      (tester) async {
    final api = _backend()..statuses['/search'] = 500;
    await open(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(api.requests, hasLength(2));
    expect(find.byType(StateBox), findsNothing);
    expect(find.text('Error inesperat del servidor.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('adding and unlinking show their toasts', (tester) async {
    _backend();
    await open(tester);
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    await tester.tap(button('Afegeix Gal·la Forana'));
    await settle(tester);
    expect(find.text('Pacient afegit a la teva llista.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
    expect(names(tester), contains('Gal·la'));

    await tester.tap(button('Desvincula Anna Estable'));
    await settle(tester);
    expect(find.text('Pacient eliminat de la teva llista.'), findsOneWidget);
    expect(names(tester), isNot(contains('Anna')));
    expect(chip('Tots (4)'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a refused change keeps the rows and says so', (tester) async {
    final api = _backend();
    await open(tester);
    api.statuses['/unassign'] = 500;
    await tester.tap(button('Desvincula Anna Estable'));
    await settle(tester);
    expect(find.text('No s’ha pogut desvincular el pacient.'), findsOneWidget);
    expect(find.byType(PatientRow), findsNWidgets(4));
    expect(tester.widget<NsButton>(button('Desvincula Anna Estable')).onPressed,
        isNotNull);

    api.statuses['/assign'] = 500;
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    await tester.tap(button('Afegeix Gal·la Forana'));
    await settle(tester);
    expect(find.text('No s’ha pogut afegir el pacient.'), findsOneWidget);
    expect(find.text('Gal·la Forana'), findsOneWidget);
    await close(tester);
  });

  testWidgets('an answer after the page is gone says nothing', (tester) async {
    final api = _backend();
    await open(tester);
    final gate = api.gates['/unassign'] = Completer<void>();
    await tester.tap(button('Desvincula Anna Estable'));
    await settle(tester);
    NavigationService.navigatorKey.currentState!.pushReplacementNamed('/gone');
    await settle(tester);
    gate.complete();
    await settle(tester);
    expect(find.text('Pacient eliminat de la teva llista.'), findsNothing);
    await close(tester);
  });

  testWidgets('a search without connection shows no address and no name',
      (tester) async {
    _backend();
    await open(tester);
    ApiService.configure(
        client: MockClient((request) async =>
            throw http.ClientException('refused', request.url)));
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    expect(find.text('No s’han pogut cercar els pacients.'), findsOneWidget);
    expect(find.textContaining('apibits'), findsNothing);
    expect(find.textContaining('q=gal'), findsNothing);
    await close(tester);
  });

  testWidgets('the name is a link with an address, a control of its own',
      (tester) async {
    final semantics = tester.ensureSemantics();
    _backend(['stable']);
    await open(tester);
    final node = tester.getSemantics(find.text('Anna Estable'));
    expect(
        node,
        matchesSemantics(
            label: 'Anna Estable',
            isLink: true,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: true));
    expect(node.getSemanticsData().linkUrl.toString(),
        '#/doctor/patient?p=${patientKey('stable@exemple.test')}');
    semantics.dispose();
    await close(tester);
  });

  testWidgets('a box ticked by keyboard is not left under the new bar, '
      'a clicked one stays', (tester) async {
    final people = {
      for (var i = 0; i < 9; i++) 'p$i': ('Persona', 'Número $i'),
    };
    FakeBackend(people: people, mine: people.keys.toList(), activity: {});
    await open(tester, size: const Size(390, 844));
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    // The second row's box at the very bottom of the window.
    final box = find.byType(Checkbox).at(1);
    Future<void> toBottom() async {
      position.jumpTo(position.pixels + tester.getRect(box).bottom - 836);
      await settle(tester);
    }

    await toBottom();
    final before = position.pixels;
    await tester.tap(box);
    await settle(tester);
    expect(position.pixels, before);
    await tester.tap(box);
    await settle(tester);

    Focus.of(tester.element(find
            .descendant(of: box, matching: find.byType(CustomPaint))
            .first))
        .requestFocus();
    await settle(tester);
    await toBottom();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(tester);
    expect(tester.widget<Checkbox>(box).value, isTrue);
    expect(
        tester.getRect(box).bottom,
        lessThan(tester
            .getRect(find
                .ancestor(
                    of: find.text('1 pacient seleccionat'),
                    matching: find.byType(Container))
                .first)
            .top));
    await close(tester);
  });

  for (final size in const [Size(390, 844), Size(768, 1024)]) {
    testWidgets(
        'the list runs under the compare bar and focus stays clear of it at '
        '${size.width.toInt()}', (tester) async {
      final people = {
        for (var i = 0; i < 9; i++) 'p$i': ('Persona', 'Número $i'),
      };
      FakeBackend(people: people, mine: people.keys.toList(), activity: {});
      await open(tester, size: size);
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(find.byType(Checkbox).at(i));
        await tester.pump();
        await tester.tap(find.byType(Checkbox).at(i));
        await settle(tester);
      }
      Rect bar() => tester.getRect(find
          .ancestor(
              of: find.text('2 pacients seleccionats'),
              matching: find.byType(Container))
          .first);
      final list = find.byType(SingleChildScrollView).first;
      expect(tester.getRect(list).bottom, greaterThan(bar().bottom));

      var reached = 0;
      for (var i = 0; i < 60; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await settle(tester);
        final context = FocusManager.instance.primaryFocus!.context!;
        if (context.findAncestorWidgetOfExactType<PatientRow>() == null) {
          continue;
        }
        reached++;
        final box = context.findRenderObject()! as RenderBox;
        final bottom = box.localToGlobal(box.size.bottomLeft(Offset.zero)).dy;
        expect(bottom, lessThanOrEqualTo(bar().top), reason: 'stop $i');
      }
      // Checkbox, name and "Desvincula" of every row.
      expect(reached, greaterThanOrEqualTo(27));

      // Scrolled to the end, the last row lies wholly above the bar.
      final position = tester
          .state<ScrollableState>(find
              .descendant(of: list, matching: find.byType(Scrollable))
              .first)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await settle(tester);
      expect(tester.getRect(find.byType(PatientRow).last).bottom,
          lessThanOrEqualTo(bar().top));
      await close(tester);
    });
  }

  testWidgets('a list that cannot be fetched after adding says so',
      (tester) async {
    final api = _backend();
    await open(tester);
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    api.statuses['/mine'] = 500;
    await tester.tap(button('Afegeix Gal·la Forana'));
    await settle(tester);
    expect(find.text('No s’han pogut carregar els pacients'), findsOneWidget);
    expect(find.text('Pacient afegit a la teva llista.'), findsNothing);
    await close(tester);
  });

  testWidgets('the search asks for twelve patients', (tester) async {
    final urls = <Uri>[];
    ApiService.configure(
        client: MockClient((request) async {
      urls.add(request.url);
      return http.Response('{"query":"gal","results":[]}', 200);
    }));
    await open(tester);
    await tester.enterText(find.byType(TextField), 'gal');
    await settle(tester);
    expect(
        urls
            .singleWhere((url) => url.path.endsWith('/search'))
            .queryParameters['limit'],
        '12');
    await close(tester);
  });
}
