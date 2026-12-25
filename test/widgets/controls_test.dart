import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/chips.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/fields.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/focus_ring.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/panel.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/segmented.dart';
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
    expect(height(NsSegmented<int>, 0), 48);
    handle.dispose();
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
      expect(tester.getSize(find.byType(TextField)).height, height,
          reason: '$size');
      expect(
          tester.getSize(find.byType(DropdownButton<int>)).height + 2, height,
          reason: '$size');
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
}
