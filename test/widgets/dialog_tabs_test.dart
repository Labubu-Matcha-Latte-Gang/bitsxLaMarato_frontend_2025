import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/count_up.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_dialog.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_tabs.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/skeleton.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/state_box.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/sizes.dart';

Future<void> pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1440, 900),
  bool calm = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    navigatorKey: NavigationService.navigatorKey,
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: calm),
      child: app!,
    ),
    home: Scaffold(body: Center(child: child)),
  ));
}

/// A button that opens a dialog with two actions, the first one focused.
Widget opener({List<Widget> children = const [Text('Cos')]}) => Builder(
      builder: (context) => NsButton(
        'Obre',
        onPressed: () => showNsDialog<String>(
          context,
          builder: (context) => NsDialog(
            title: 'Vols tancar la sessió?',
            actions: [
              NsButton('Cancel·la',
                  autofocus: true,
                  kind: NsButtonKind.line,
                  onPressed: () => Navigator.pop(context)),
              NsButton('Tanca la sessió',
                  onPressed: () => Navigator.pop(context)),
            ],
            children: children,
          ),
        ),
      ),
    );

/// The text of the control that has the focus.
String? focused() {
  String? text;
  void visit(Element e) {
    final widget = e.widget;
    if (widget is Text) text ??= widget.data;
    e.visitChildren(visit);
  }

  final context = FocusManager.instance.primaryFocus?.context;
  if (context != null && context.widget is! FocusScope) {
    visit(context as Element);
  }
  return text;
}

Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

class Tabs extends StatefulWidget {
  const Tabs({super.key, this.names = const ['Puntuacions', 'Parla', 'QR']});

  final List<String> names;

  @override
  State<Tabs> createState() => _TabsState();
}

class _TabsState extends State<Tabs> {
  int at = 0;

  @override
  Widget build(BuildContext context) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        NsTabs<int>(
          label: 'Dades del pacient',
          tabs: widget.names.asMap(),
          value: at,
          onChanged: (v) => setState(() => at = v),
        ),
        NsTabPanel(
          index: at,
          label: widget.names[at],
          child: Text('Contingut $at'),
        ),
        NsButton('Després', onPressed: () {}),
      ]);
}

void main() {
  testWidgets('a dialog takes the focus, keeps it and gives it back',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, opener());
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.enter);
    expect(focused(), 'Cancel·la');
    expect(find.bySemanticsLabel('Vols tancar la sessió?'), findsWidgets);

    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'Tanca la sessió');
    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'Cancel·la');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(focused(), 'Tanca la sessió');

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(NsDialog), findsOneWidget, reason: 'backdrop');

    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(NsDialog), findsNothing);
    expect(focused(), 'Obre');
    handle.dispose();
  });

  testWidgets('Escape works with nothing focused inside', (tester) async {
    await pump(
      tester,
      Builder(
        builder: (context) => NsButton('Obre',
            onPressed: () => showNsDialog<void>(context,
                builder: (_) => const NsDialog(title: 'Sense botons'))),
      ),
    );
    await tester.tap(find.text('Obre'));
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(NsDialog), findsNothing);
  });

  testWidgets('centred when wide, a sheet on phones, instant when calm',
      (tester) async {
    for (final (size, calm, ms) in [
      (const Size(1440, 900), false, 300),
      (const Size(390, 844), false, 380),
      (const Size(1440, 900), true, 0),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, opener(), size: size, calm: calm);
      await tester.tap(find.text('Obre'));
      await tester.pump();
      final route = ModalRoute.of(tester.element(find.byType(NsDialog)))!
          as TransitionRoute<dynamic>;
      expect(route.transitionDuration, Duration(milliseconds: ms));
      expect(route.reverseTransitionDuration,
          Duration(milliseconds: calm ? 0 : 160));
      await tester.pumpAndSettle();
      final box = tester.getRect(find
          .ancestor(of: find.byType(NsDialog), matching: find.byType(Material))
          .first);
      if (size.width < 600) {
        expect((box.width, box.bottom), (size.width, size.height));
      } else {
        expect((box.width, box.center),
            (560.0, Offset(size.width / 2, size.height / 2)));
      }
    }
  });

  testWidgets('a patient dialog is narrower, its text larger', (tester) async {
    await pump(
      tester,
      NsTextSize(
        size: 18,
        child: Builder(
          builder: (context) => NsButton('Obre',
              onPressed: () => showNsDialog<void>(context,
                  width: 440,
                  builder: (_) => NsDialog(title: 'Títol', children: [
                        const Text('Cos'),
                        NsButton('Dins', onPressed: () {}),
                      ]))),
        ),
      ),
    );
    await tester.tap(find.text('Obre'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(SingleChildScrollView)).width, 440);
    expect(DefaultTextStyle.of(tester.element(find.text('Cos'))).style.fontSize,
        18);
    expect(tester.widget<Text>(find.text('Dins')).style!.fontSize, 18);

    await press(tester, LogicalKeyboardKey.escape);
    await pump(
      tester,
      NsTextSize(
        size: 18,
        child: Builder(
          builder: (context) => NsButton('Obre16',
              onPressed: () => showNsDialog<void>(context,
                  textSize: 16,
                  builder: (_) => NsDialog(title: 'Títol', children: [
                        const Text('Cos16'),
                        NsButton('Dins16', onPressed: () {}),
                      ]))),
        ),
      ),
    );
    await tester.tap(find.text('Obre16'));
    await tester.pumpAndSettle();
    expect(
        DefaultTextStyle.of(tester.element(find.text('Cos16'))).style.fontSize,
        16);
    expect(tester.widget<Text>(find.text('Dins16')).style!.fontSize, 16);
  });

  testWidgets('a tall dialog scrolls inside, at every size', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await pumpAtSizes(
        tester,
        () => Center(
          child: opener(children: [
            for (var i = 0; i < 40; i++) Text('Una línia prou llarga $i'),
          ]),
        ),
        textScale: scale,
        act: () async {
          await tester.tap(find.text('Obre'));
          await tester.pump(const Duration(milliseconds: 500));
        },
        check: (size) {
          final box = tester.getRect(find.byType(SingleChildScrollView));
          expect(box.top, greaterThanOrEqualTo(16));
          expect(box.height, lessThanOrEqualTo(860));
          final buttons = tester.getCenter(find.text('Cancel·la'));
          expect(buttons.dy, greaterThan(size.height),
              reason: 'below the fold');
        },
      );
    }
  });

  testWidgets('arrows move through the tabs and select', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const Tabs());
    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'Puntuacions');
    for (final (key, name) in [
      (LogicalKeyboardKey.arrowRight, 'Parla'),
      (LogicalKeyboardKey.arrowDown, 'QR'),
      (LogicalKeyboardKey.arrowRight, 'Puntuacions'),
      (LogicalKeyboardKey.arrowLeft, 'QR'),
      (LogicalKeyboardKey.arrowUp, 'Parla'),
    ]) {
      await press(tester, key);
      expect(focused(), name);
      expect(tester.getSemantics(find.text(name)),
          containsSemantics(label: name, isButton: true, isSelected: true));
    }
    expect(find.text('Contingut 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Dades del pacient'), findsOneWidget);
    // The other tabs are not in the Tab order.
    await press(tester, LogicalKeyboardKey.tab);
    expect(focused(), 'Després');
    handle.dispose();
  });

  testWidgets('where selected is not read, the chosen tab says so in its name',
      (tester) async {
    nsStateInName = true;
    addTearDown(() => nsStateInName = false);
    final handle = tester.ensureSemantics();
    await pump(tester, const Tabs());
    expect(find.bySemanticsLabel('Puntuacions, pestanya seleccionada'),
        findsOneWidget);
    expect(find.bySemanticsLabel('Parla'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('patient tabs have larger text', (tester) async {
    await pump(
      tester,
      NsTextSize(
        size: 18,
        child: NsTabs<int>(
          label: 'Informe',
          tabs: const {0: 'QR'},
          value: 0,
          onChanged: (_) {},
        ),
      ),
    );
    expect(tester.widget<Text>(find.text('QR')).style!.fontSize, 18);
  });

  testWidgets('the indicator slides, the content comes from the side',
      (tester) async {
    await pump(tester, const Tabs());
    await tester.pumpAndSettle();
    final paint = find.descendant(
        of: find.byType(NsTabs<int>), matching: find.byType(CustomPaint));
    Rect under(String name) {
      final tab = tester.getRect(find.ancestor(
          of: find.text(name), matching: find.byType(NsPressable)));
      final rail = tester.getRect(paint.first);
      return Rect.fromLTWH(tab.left - rail.left, rail.height - 3, tab.width, 3);
    }

    expect(paint.first, paints..rect(rect: under('Puntuacions')));
    double left() => tester.getTopLeft(find.textContaining('Contingut')).dx;
    final rest = left();
    await tester.tap(find.text('Parla'));
    await tester.pump();
    expect(left(), closeTo(rest + 20, 1), reason: 'from the right');
    expect(paint.first, paints..rect(rect: under('Puntuacions')));
    await tester.pumpAndSettle();
    expect(paint.first, paints..rect(rect: under('Parla')));
    await tester.tap(find.text('Puntuacions'));
    await tester.pump();
    expect(left(), closeTo(rest - 20, 1), reason: 'from the left');
    await tester.pumpAndSettle();
  });

  testWidgets('tabs scroll to the selected one at every size', (tester) async {
    const names = [
      'Puntuacions',
      'Velocitat',
      'Parla',
      'Respostes',
      'Resultats'
    ];
    for (final scale in [1.0, 2.0]) {
      await pumpAtSizes(
        tester,
        () => const Tabs(names: names),
        textScale: scale,
        act: () async {
          await press(tester, LogicalKeyboardKey.tab);
          await press(tester, LogicalKeyboardKey.arrowLeft);
        },
        check: (size) {
          final last = tester.getRect(find.text('Resultats'));
          expect(last.left, greaterThanOrEqualTo(0));
          expect(last.right, lessThanOrEqualTo(size.width));
        },
      );
    }
  });

  testWidgets('the same toast twice is a new live node each time',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, opener());
    const text = 'Aquesta paraula no és al diccionari.';
    int node() => tester.getSemantics(find.text(text)).id;
    showNsToast(text);
    await tester.pumpAndSettle();
    final first = node();
    showNsToast(text);
    await tester.pumpAndSettle();
    expect(node(), isNot(first));
    expect(tester.getSemantics(find.text(text)),
        containsSemantics(label: text, isLiveRegion: true));
    await tester.pump(const Duration(seconds: 6));
    handle.dispose();
  });

  testWidgets('one toast, announced, through a page change, for five seconds',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, opener());
    showNsToast('Pacient afegit a la teva llista.');
    await tester.pump(const Duration(seconds: 3));
    showNsToast('Pacient eliminat de la teva llista.');
    await tester.pumpAndSettle();
    expect(find.text('Pacient afegit a la teva llista.'), findsNothing);
    expect(
        tester.getSemantics(find.text('Pacient eliminat de la teva llista.')),
        containsSemantics(
            label: 'Pacient eliminat de la teva llista.', isLiveRegion: true));

    NavigationService.navigatorKey.currentState!.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    // Five seconds from the second message, not from the first.
    await tester.pump(const Duration(seconds: 3));
    final toast = find.text('Pacient eliminat de la teva llista.');
    expect(toast, findsOneWidget);
    expect(tester.getBottomLeft(toast).dy, 900 - 104 - 14);
    await tester.pump(const Duration(seconds: 3));
    expect(toast, findsNothing);
    handle.dispose();
  });

  testWidgets('a toast stays above a dialog opened before or after it',
      (tester) async {
    final handle = tester.ensureSemantics();
    for (final first in ['toast', 'dialog']) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, opener(), size: const Size(390, 844));
      if (first == 'toast') showNsToast('A sobre');
      await tester.pump();
      await tester.tap(find.text('Obre'));
      await tester.pumpAndSettle();
      if (first == 'dialog') showNsToast('A sobre');
      await tester.pumpAndSettle();
      expect(find.text('A sobre').hitTestable(), findsOneWidget, reason: first);
      expect(find.bySemanticsLabel('A sobre'), findsOneWidget, reason: first);
    }
    await tester.pumpWidget(const SizedBox());
    handle.dispose();
  });

  testWidgets('a toast leaves no timer behind and works again', (tester) async {
    for (var i = 0; i < 2; i++) {
      await pump(tester, const SizedBox());
      showNsToast('Un');
      await tester.pumpAndSettle();
      expect(find.text('Un'), findsOneWidget);
      // The test itself fails if the timer outlives the tree.
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a long toast fits every size', (tester) async {
    await pumpAtSizes(
      tester,
      () => const SizedBox(),
      textScale: 2,
      act: () async => showNsToast(
          'No s’ha pogut connectar. Comprova la connexió i torna-ho a provar.'),
    );
  });

  testWidgets('an error box is announced; empty ones are not', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      StateBox(
        title: 'No s’han pogut carregar les activitats',
        text: 'Comprova la connexió i torna-ho a provar.',
        error: true,
        actions: [NsButton('Torna-ho a provar', onPressed: () {})],
      ),
    );
    expect(
      tester.getSemantics(
          find.text('Comprova la connexió i torna-ho a provar.')),
      containsSemantics(
        label: 'No s’han pogut carregar les activitats\n'
            'Comprova la connexió i torna-ho a provar.',
        isLiveRegion: true,
        isHeader: true,
      ),
    );

    await pump(
      tester,
      StateBox(
        title: 'Cap activitat',
        text: 'Prova una altra cerca.',
        actions: [NsButton('Mostra-les totes', onPressed: () {})],
      ),
    );
    expect(
      tester.getSemantics(find.text('Cap activitat')),
      containsSemantics(
          label: 'Cap activitat', isHeader: true, isLiveRegion: false),
    );
    expect(
      tester.getSemantics(find.text('Prova una altra cerca.')),
      containsSemantics(
          label: 'Prova una altra cerca.',
          isHeader: false,
          isLiveRegion: false),
    );
    handle.dispose();
  });

  testWidgets('a state box and a skeleton fit every size', (tester) async {
    await pumpAtSizes(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          StateBox(
            title: 'No hi ha activitats recomanades en aquest moment',
            text: 'Mentrestant, en pots triar una del catàleg.',
            actions: [
              NsButton('Totes les activitats', big: true, onPressed: () {})
            ],
          ),
          const NsSkeleton(),
        ]),
      ),
      textScale: 2,
    );
  });

  testWidgets('the skeleton pulses, but not when calm', (tester) async {
    for (final calm in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const NsSkeleton(), calm: calm);
      await tester.pump(const Duration(milliseconds: 1400));
      final opacity = tester
          .widget<FadeTransition>(find.descendant(
              of: find.byType(NsSkeleton),
              matching: find.byType(FadeTransition)))
          .opacity
          .value;
      expect(opacity, closeTo(calm ? 1 : .45, .01));
      expect(tester.hasRunningAnimations, !calm);
    }
  });

  testWidgets('a score counts up; calm and screen readers get it at once',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const NsCountUp(80));
    expect(find.text('0'), findsOneWidget);
    expect(find.bySemanticsLabel('80'), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 325));
    expect(find.text('70'), findsOneWidget); // 80 * (1 - .5 cubed)
    await tester.pumpAndSettle();
    expect(find.text('80'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, const NsCountUp(80), calm: true);
    expect(find.text('80'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the size helper fails on an overflow', (tester) async {
    Object? failure;
    try {
      await pumpAtSizes(tester,
          () => const Row(children: [SizedBox(width: 2000, height: 10)]));
    } on TestFailure catch (e) {
      failure = e;
    }
    expect('$failure', contains('1440x900'));
  });

  testWidgets('tabs in a start-aligned Column of 600 px are 600 wide',
      (tester) async {
    await pump(
      tester,
      SizedBox(
        width: 600,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NsTabs<int>(
              label: 'Dades',
              tabs: const {0: 'Un', 1: 'Dos'},
              value: 0,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(NsTabs<int>)).width, 600);
  });
}
