import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/chips.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/fields.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/focus_ring.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_tabs.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/panel.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/segmented.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/state_box.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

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
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: calm),
      child: app!,
    ),
    home: Scaffold(body: Center(child: SizedBox(width: 360, child: child))),
  ));
}

bool ringShown(WidgetTester tester, Finder control) => tester
    .widget<FocusRing>(
        find.descendant(of: control, matching: find.byType(FocusRing)))
    .show;

void main() {
  testWidgets('controls have names, roles, states and sizes', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      Column(children: [
        NsButton('Continua', onPressed: () {}),
        const NsButton('Crea', onPressed: null, big: true),
        NsButton('Desvincula', onPressed: () {}, kind: NsButtonKind.danger),
        NsIconButton(icon: NsIcon.close, label: 'Tanca', onPressed: () {}),
        NsChip('Memòria', pressed: true, onPressed: () {}),
        NsChip('Global', pressed: false, onPressed: () {}),
        NsSegmented(
            label: 'Accés',
            options: const {1: 'Sessió', 2: 'Compte'},
            value: 2,
            onChanged: (_) {}),
      ]),
    );

    void node(String label, Finder finder,
        {bool enabled = true, bool? toggled}) {
      expect(
        tester.getSemantics(finder),
        containsSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: enabled,
          isFocusable: true,
          hasToggledState: toggled != null,
          isToggled: toggled ?? false,
        ),
        reason: label,
      );
    }

    node('Continua', find.text('Continua'));
    node('Crea', find.text('Crea'), enabled: false);
    node('Tanca', find.byType(NsIconButton));
    node('Memòria', find.text('Memòria'), toggled: true);
    node('Global', find.text('Global'), toggled: false);
    node('Sessió', find.text('Sessió'), toggled: false);
    node('Compte', find.text('Compte'), toggled: true);
    expect(find.bySemanticsLabel('Accés'), findsOneWidget);

    double height(Type type, int i) =>
        tester.getSize(find.byType(type).at(i)).height;
    expect(height(NsButton, 0), 48);
    expect(height(NsButton, 1), 60);
    // 44 at least; its text and padding give 46, as in the design.
    expect(height(NsButton, 2), 46);
    expect(tester.getSize(find.byType(NsIconButton)), const Size(48, 48));
    expect(height(NsChip, 0), 44);
    expect(height(NsSegmented<int>, 0), 50);
    handle.dispose();
  });

  testWidgets('segmented control caps width at 440 with its border',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 600,
            child: NsSegmented<int>(
              label: 'Accés',
              options: const {1: 'Inicia sessió', 2: 'Crea un compte'},
              value: 1,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    ));
    expect(
        tester
            .getSize(find
                .descendant(
                    of: find.byType(NsSegmented<int>),
                    matching: find.byType(Container))
                .first)
            .width,
        440);
  });

  testWidgets('a given name replaces the text; a bare icon is ink',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      Column(children: [
        NsButton('Desvincula',
            semanticLabel: 'Desvincula Demo', onPressed: () {}),
        const NsIconView(NsIcon.mic),
      ]),
    );
    expect(
        tester.getSemantics(find.text('Desvincula')).label, 'Desvincula Demo');
    expect(tester.widget<SvgPicture>(find.byType(SvgPicture)).colorFilter,
        ColorFilter.mode(NsColors.dark.ink, BlendMode.srcIn));
    handle.dispose();
  });

  testWidgets('Enter and Space press; a disabled button keeps the focus',
      (tester) async {
    var pressed = 0, other = 0;
    final off = FocusNode();
    addTearDown(off.dispose);
    await pump(
      tester,
      Column(children: [
        NsButton('Sí', onPressed: () => pressed++),
        NsButton('No', onPressed: null, focusNode: off),
        NsChip('Xip', pressed: false, onPressed: () => other++),
      ]),
    );
    final first = find.byType(NsButton).first;
    final before = tester.getSize(first);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(ringShown(tester, first), isTrue);
    expect(tester.getSize(first), before);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(pressed, 2);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(off.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(find.text('No'));
    expect((pressed, other), (2, 0));

    // A browser sends another intent for Enter.
    Actions.invoke(
        tester.element(find.text('Xip')), const ButtonActivateIntent());
    expect(other, 1);

    // A finger shows no ring.
    await tester.tap(find.text('Sí'));
    await tester.pump();
    expect(ringShown(tester, find.byType(NsButton).at(1)), isFalse);
  });

  testWidgets('a press shrinks the button, but not when calm', (tester) async {
    for (final calm in [false, true]) {
      await pump(tester, NsButton('Sí', onPressed: () {}), calm: calm);
      await tester.pumpAndSettle();
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Sí')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
          calm ? 1 : .96);
      await gesture.up();
      await tester.pump();
      if (calm) expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a field is named by its label and its error', (tester) async {
    final handle = tester.ensureSemantics();
    String? sex;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(children: [
          const NsTextField(label: 'Email', error: 'Escriu un email vàlid.'),
          const NsTextField(label: 'Contrasenya', password: true),
          NsSelect<String>(
              label: 'Sexe',
              placeholder: 'Selecciona',
              options: const {'female': 'Dona', 'male': 'Home'},
              value: sex,
              error: 'Selecciona el sexe.',
              onChanged: (v) => setState(() => sex = v)),
        ]),
      ),
    );

    expect(
      tester.getSemantics(find.byType(EditableText).first),
      containsSemantics(
          label: 'Email\nEscriu un email vàlid.', isTextField: true),
    );
    expect(find.text('Escriu un email vàlid.'), findsOneWidget);
    final select = tester.getSemantics(find.byType(DropdownButton<String>));
    expect(select.label, contains('Sexe\nSelecciona el sexe.'));
    expect(select, containsSemantics(isButton: true));

    bool hidden() =>
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText;
    expect(hidden(), isTrue);
    await tester.tap(find.bySemanticsLabel('Mostra la contrasenya'));
    await tester.pump();
    expect(hidden(), isFalse);
    expect(find.bySemanticsLabel('Amaga la contrasenya'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dona').last);
    await tester.pumpAndSettle();
    expect(sex, 'female');
    handle.dispose();
  });

  testWidgets('fields are lower in short windows', (tester) async {
    for (final (size, height) in [
      (const Size(1440, 900), 52.0),
      (const Size(1366, 650), 44.0),
      (const Size(360, 740), 46.0),
      (const Size(390, 844), 52.0),
      (const Size(844, 390), 52.0),
    ]) {
      await pump(
        tester,
        Column(children: [
          const NsTextField(label: 'Email'),
          NsSelect<int>(
              label: 'Sexe',
              placeholder: 'Selecciona',
              options: {1: 'Dona'},
              value: null,
              onChanged: (_) {}),
        ]),
        size: size,
      );
      final textBox = find.descendant(
        of: find.byType(NsTextField),
        matching: find.byWidgetPredicate(
            (w) => w is Container && w.decoration is BoxDecoration),
      );
      expect(tester.getSize(textBox).height, height, reason: '$size');
      expect(
          tester.getSize(find.byType(DropdownButton<int>)).height + 2, height,
          reason: '$size');
    }
  });

  testWidgets('text field border box keeps target height and centres icon and text',
      (tester) async {
    for (final textScale in [1.0, 2.0]) {
      for (final password in [false, true]) {
        for (final errorText in [null, 'Escriu un email vàlid.']) {
          for (final filled in [false, true]) {
            final controller =
                TextEditingController(text: filled ? 'prova@exemple.cat' : '');
            addTearDown(controller.dispose);
            tester.view.physicalSize = const Size(1440, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(MaterialApp(
              theme: nsTheme(Brightness.dark),
              builder: (context, app) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: app!,
              ),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 360,
                    child: NsTextField(
                      label: 'Camp',
                      controller: controller,
                      password: password,
                      error: errorText,
                    ),
                  ),
                ),
              ),
            ));

            final field = find.byType(NsTextField);
            final ring = find
                .descendant(of: field, matching: find.byType(FocusRing))
                .first;
            final borderBox = find.descendant(
              of: ring,
              matching: find.byWidgetPredicate((w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).border != null),
            );
            expect(borderBox, findsOneWidget,
                reason:
                    'scale=$textScale pw=$password err=$errorText filled=$filled');
            final boxRect = tester.getRect(borderBox);
            if (textScale == 1.0) {
              expect(boxRect.height, 52.0,
                  reason:
                      'scale=$textScale pw=$password err=$errorText filled=$filled');
            } else {
              expect(boxRect.height, greaterThanOrEqualTo(52.0));
            }
            expect(boxRect.height, tester.getSize(ring).height);

            final editableRect =
                tester.getRect(find.descendant(of: field, matching: find.byType(EditableText)));
            expect(editableRect.center.dy, closeTo(boxRect.center.dy, 1.0),
                reason: 'editable vertical centre');

            if (password) {
              final iconRect = tester.getRect(
                  find.descendant(of: field, matching: find.byType(NsIconButton)));
              expect(iconRect.center.dy, closeTo(boxRect.center.dy, 0.5),
                  reason: 'icon vertical centre');
            }
          }
        }
      }
    }
  });

  testWidgets('every icon parses, and the mark and panel draw', (tester) async {
    await pump(
      tester,
      NsPanel(
        child: Wrap(children: [
          for (final icon in NsIcon.values) NsIconView(icon),
          const NsMark(),
        ]),
      ),
    );
    await tester.runAsync(() async {
      for (final icon in NsIcon.values) {
        await vg.loadPicture(SvgStringLoader(icon.svg), null);
      }
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(NsColors.of(tester.element(find.byType(NsPanel))), NsColors.dark);
  });

  testWidgets('text and big button uses 32 px side padding; text alone uses 14',
      (tester) async {
    await pump(
      tester,
      Column(children: [
        NsButton('Veure les nou mètriques',
            kind: NsButtonKind.text, big: true, onPressed: () {}),
        NsButton('Veure les nou mètriques',
            kind: NsButtonKind.text, onPressed: () {}),
      ]),
    );
    final bigBtn = find.byType(NsButton).at(0);
    final smallBtn = find.byType(NsButton).at(1);
    final bigRect = tester.getRect(bigBtn);
    final bigTextRect = tester.getRect(find.text('Veure les nou mètriques').at(0));
    final smallRect = tester.getRect(smallBtn);
    final smallTextRect = tester.getRect(find.text('Veure les nou mètriques').at(1));
    // 1 px border + sidePadding on each side.
    expect(bigTextRect.left - bigRect.left, 33);
    expect(smallTextRect.left - smallRect.left, 15);
  });

  testWidgets('button overrides minHeight, textSize, sidePadding and iconGap',
      (tester) async {
    await pump(
      tester,
      Column(children: [
        NsButton(
          'Exporta',
          icon: NsIcon.doc,
          minHeight: 44,
          textSize: 15,
          sidePadding: 10,
          iconGap: 6,
          onPressed: () {},
        ),
        NsButton(
          'Continua',
          big: true,
          minHeight: 50,
          onPressed: () {},
        ),
      ]),
    );
    final compact = find.byType(NsButton).at(0);
    final box = tester.widget<AnimatedContainer>(
        find.descendant(of: compact, matching: find.byType(AnimatedContainer)));
    expect(box.constraints!.minHeight, 44);
    expect(tester.getSize(compact).height, greaterThanOrEqualTo(44));
    expect(tester.widget<Text>(find.text('Exporta')).style!.fontSize, 15);
    expect(box.padding, const EdgeInsets.symmetric(vertical: 10, horizontal: 10));
    final iconRect = tester.getRect(find.byType(NsIconView));
    final textRect = tester.getRect(find.text('Exporta'));
    expect(textRect.left - iconRect.right, 6);

    expect(tester.getSize(find.byType(NsButton).at(1)).height, 50);
  });

  testWidgets('controls inherit NsTextSize across a Scaffold and keep fixed ones',
      (tester) async {
    for (final scoped in [false, true]) {
      final expected = scoped ? 18.0 : 16.0;
      Widget body = Column(children: [
        NsButton('Normal', onPressed: () {}),
        NsButton('Desvincula',
            kind: NsButtonKind.danger, onPressed: () {}),
        NsButton('Gran', big: true, onPressed: () {}),
        NsChip('Xip', pressed: false, onPressed: () {}),
        NsChip('Dens', dense: true, pressed: false, onPressed: () {}),
        NsSegmented<int>(
          label: 'Accés',
          options: const {0: 'Un', 1: 'Dos'},
          value: 0,
          onChanged: (_) {},
        ),
        NsTabs<int>(
          label: 'Pestanyes',
          tabs: const {0: 'TabA', 1: 'TabB'},
          value: 0,
          onChanged: (_) {},
        ),
        const StateBox(title: 'Cap dada', text: 'Sense text'),
      ]);
      if (scoped) {
        body = NsTextSize(
          size: 18,
          child: Scaffold(body: Center(child: SizedBox(width: 360, child: body))),
        );
      } else {
        body = Scaffold(body: Center(child: SizedBox(width: 360, child: body)));
      }
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        home: body,
      ));

      double fontSize(String label) =>
          tester.widget<Text>(find.text(label)).style!.fontSize!;

      expect(fontSize('Normal'), expected, reason: 'button scoped=$scoped');
      expect(fontSize('Desvincula'), expected, reason: 'danger scoped=$scoped');
      expect(fontSize('Gran'), 18, reason: 'big scoped=$scoped');
      expect(fontSize('Xip'), expected, reason: 'chip scoped=$scoped');
      expect(fontSize('Dens'), 15, reason: 'dense chip scoped=$scoped');
      expect(fontSize('Un'), expected, reason: 'segmented scoped=$scoped');
      expect(fontSize('TabA'), expected, reason: 'tabs scoped=$scoped');
      expect(fontSize('Sense text'), expected, reason: 'statebox scoped=$scoped');

      expect(tester.getSize(find.byType(NsButton).at(0)).height,
          scoped ? 49 : 48);
      expect(tester.getSize(find.byType(NsButton).at(2)).height, 60);
      expect(tester.getSize(find.byType(NsChip).at(0)).height,
          scoped ? 45 : 44);
      expect(tester.getSize(find.byType(NsSegmented<int>)).height, 50);
    }
  });

  testWidgets('entry buttons match every viewport rule and ground',
      (tester) async {
    const cases = [
      // (size, place, height, textSize, padding, icons)
      (Size(1440, 900), NsEntryPlace.start, 60.0, 18.0, 20.0, 2),
      (Size(1440, 900), NsEntryPlace.team, 60.0, 18.0, 20.0, 2),
      (Size(1440, 900), NsEntryPlace.signIn, 60.0, 18.0, 20.0, 2),
      (Size(1366, 650), NsEntryPlace.start, 52.0, 18.0, 20.0, 2),
      (Size(1366, 650), NsEntryPlace.team, 52.0, 18.0, 20.0, 2),
      (Size(1366, 650), NsEntryPlace.signIn, 52.0, 18.0, 20.0, 2),
      (Size(768, 1024), NsEntryPlace.start, 60.0, 18.0, 20.0, 2),
      (Size(768, 1024), NsEntryPlace.team, 60.0, 18.0, 20.0, 2),
      (Size(768, 1024), NsEntryPlace.signIn, 52.0, 16.0, 8.0, 0),
      (Size(390, 844), NsEntryPlace.start, 54.0, 18.0, 20.0, 2),
      (Size(390, 844), NsEntryPlace.team, 54.0, 18.0, 20.0, 2),
      (Size(390, 844), NsEntryPlace.signIn, 52.0, 16.0, 8.0, 0),
      (Size(360, 740), NsEntryPlace.start, 50.0, 16.0, 8.0, 1),
      (Size(360, 740), NsEntryPlace.team, 50.0, 16.0, 8.0, 1),
      (Size(360, 740), NsEntryPlace.signIn, 52.0, 16.0, 8.0, 0),
      (Size(844, 390), NsEntryPlace.start, 50.0, 16.0, 8.0, 1),
      (Size(844, 390), NsEntryPlace.team, 50.0, 16.0, 8.0, 1),
      (Size(844, 390), NsEntryPlace.signIn, 52.0, 16.0, 8.0, 0),
      (Size(340, 844), NsEntryPlace.start, 54.0, 18.0, 20.0, 0),
      (Size(340, 844), NsEntryPlace.team, 54.0, 18.0, 20.0, 0),
      (Size(340, 844), NsEntryPlace.signIn, 52.0, 16.0, 8.0, 0),
    ];

    for (final (size, place, height, textSize, padding, icons) in cases) {
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        NsEntryButton(
          'Demo doctor',
          place: place,
          icon: NsIcon.steth,
          kind: NsButtonKind.tonal,
          onPressed: () {},
        ),
        size: size,
      );
      final btn = find.byType(NsEntryButton);
      final box = tester.widget<AnimatedContainer>(
          find.descendant(of: btn, matching: find.byType(AnimatedContainer)));
      final deco = box.decoration! as BoxDecoration;
      final expectedGround = switch (place) {
        NsEntryPlace.start => NsColors.dark.accentSoft,
        NsEntryPlace.team => NsColors.dark.surface,
        NsEntryPlace.signIn => NsColors.dark.royalTonal,
      };
      expect(tester.getSize(btn).height, height, reason: '$size $place');
      expect(tester.widget<Text>(find.text('Demo doctor')).style!.fontSize,
          textSize,
          reason: '$size $place');
      expect(box.padding,
          EdgeInsets.symmetric(vertical: 10, horizontal: padding),
          reason: '$size $place');
      expect(
          find.descendant(of: btn, matching: find.byType(NsIconView)),
          findsNWidgets(icons),
          reason: '$size $place');
      expect(deco.color, expectedGround, reason: '$size $place');
      expect(deco.border, Border.all(color: NsColors.dark.outline),
          reason: '$size $place');

      final btnRect = tester.getRect(btn);
      final textRect = tester.getRect(find.text('Demo doctor'));
      if (icons == 2) {
        final iconRect = tester.getRect(find.byType(NsIconView).first);
        final chevRect = tester.getRect(find.byType(NsIconView).last);
        expect(textRect.left - iconRect.right, 10, reason: 'gap $size $place');
        expect(btnRect.right - chevRect.right, padding + 1,
            reason: 'chevron end $size $place');
      } else if (icons == 1) {
        final iconRect = tester.getRect(find.byType(NsIconView));
        expect(textRect.left - iconRect.right, 6, reason: 'gap $size $place');
        // Centred group leaves matching space on left and right.
        expect((iconRect.left - btnRect.left) - (btnRect.right - textRect.right),
            closeTo(0, 1),
            reason: 'centred $size $place');
      } else if (place != NsEntryPlace.signIn) {
        // 340x844 landing keeps start alignment (left padding 20 + 1 border).
        expect(textRect.left - btnRect.left, 21, reason: 'start $size $place');
      }
    }

    // Hover grounds for tonal across places, and fill.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (final (place, hoverGround) in [
      (NsEntryPlace.start, NsColors.dark.surface2),
      (NsEntryPlace.team, NsColors.dark.surface),
      (NsEntryPlace.signIn, NsColors.dark.royalTonal),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        NsEntryButton('Demo',
            place: place,
            icon: NsIcon.mic,
            kind: NsButtonKind.tonal,
            onPressed: () {}),
      );
      await mouse.moveTo(Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(NsEntryButton)));
      await tester.pumpAndSettle();
      final box = tester.widget<AnimatedContainer>(find.descendant(
          of: find.byType(NsEntryButton),
          matching: find.byType(AnimatedContainer)));
      expect((box.decoration! as BoxDecoration).color, hoverGround,
          reason: 'hover $place');
    }

    await mouse.moveTo(Offset.zero);
    await pump(
      tester,
      NsEntryButton('Demo pacient',
          place: NsEntryPlace.start,
          icon: NsIcon.mic,
          onPressed: () {}),
    );
    final fillBox = tester.widget<AnimatedContainer>(find.descendant(
        of: find.byType(NsEntryButton),
        matching: find.byType(AnimatedContainer)));
    expect((fillBox.decoration! as BoxDecoration).color, NsColors.dark.accent);
  });

  testWidgets('royal chips work in a dark band inside a light app',
      (tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    for (final (size, fontSize, hPad) in [
      (const Size(390, 844), 15.0, 12.0),
      (const Size(1440, 900), 16.0, 18.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.light),
        home: Theme(
          data: nsTheme(Brightness.dark),
          child: Scaffold(
            body: Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                NsChip('Ràtio',
                    pressed: false, onRoyal: true, onPressed: () {}),
                NsChip('Densitat',
                    pressed: true, onRoyal: true, onPressed: () {}),
              ]),
            ),
          ),
        ),
      ));

      final idleChip = find.byType(NsChip).at(0);
      final pressedChip = find.byType(NsChip).at(1);
      Container boxOf(Finder f) => tester.widget<Container>(
          find.descendant(of: f, matching: find.byType(Container)));

      expect(tester.getSize(idleChip).height, 44);
      expect(tester.widget<Text>(find.text('Ràtio')).style!.fontSize, fontSize);
      expect(boxOf(idleChip).padding,
          EdgeInsets.symmetric(horizontal: hPad, vertical: 8));
      expect((boxOf(idleChip).decoration! as BoxDecoration).color, isNull);
      expect((boxOf(idleChip).decoration! as BoxDecoration).border,
          Border.all(color: NsColors.dark.outline));
      expect(tester.widget<Text>(find.text('Ràtio')).style!.color,
          NsColors.dark.ink);

      expect((boxOf(pressedChip).decoration! as BoxDecoration).color,
          NsColors.dark.accent);
      expect((boxOf(pressedChip).decoration! as BoxDecoration).border,
          Border.all(color: NsColors.dark.accent));
      expect(tester.widget<Text>(find.text('Densitat')).style!.color,
          NsColors.dark.onAccent);

      await mouse.moveTo(tester.getCenter(idleChip));
      await tester.pumpAndSettle();
      expect((boxOf(idleChip).decoration! as BoxDecoration).color,
          const Color.fromRGBO(255, 255, 255, .1));
      await mouse.moveTo(Offset.zero);
    }
  });

  testWidgets('"Desvincula" turns red on keyboard focus, and only it',
      (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic);
    await pump(
      tester,
      Column(children: [
        NsButton('Desvincula', kind: NsButtonKind.danger, onPressed: () {}),
        NsButton('Text', kind: NsButtonKind.text, onPressed: () {}),
        const NsButton('Ocupat', kind: NsButtonKind.danger, onPressed: null),
      ]),
    );
    Color ink(String label) =>
        tester.widget<Text>(find.text(label)).style!.color!;
    Color? ground(String label) => (tester
            .widget<AnimatedContainer>(find.ancestor(
                of: find.text(label),
                matching: find.byType(AnimatedContainer)))
            .decoration! as BoxDecoration)
        .color;

    expect(ink('Desvincula'), NsColors.dark.ink2);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(ink('Desvincula'), NsColors.dark.error);
    final idle = ground('Text');

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(ink('Desvincula'), NsColors.dark.ink2);
    // Other kinds keep their look; the ring alone shows their focus.
    expect(ground('Text'), idle);

    // A disabled one keeps its place in the order and stays grey.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(ink('Ocupat'), NsColors.dark.ink2);
  });
}
