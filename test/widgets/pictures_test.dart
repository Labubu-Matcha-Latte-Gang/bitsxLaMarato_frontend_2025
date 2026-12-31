import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitsxlamarato_frontend_2025/domain/activity_registry.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/card_fan.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/game_pictures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

List<File> _files() =>
    Directory('assets/cards').listSync().whereType<File>().toList();

Widget _app(Widget child, {bool dark = true, bool calm = true}) => MaterialApp(
      theme: nsTheme(dark ? Brightness.dark : Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: calm),
        child: Center(child: child),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every card name has a file and every file has a name', () {
    expect(
      _files().map((f) => f.uri.pathSegments.last).toSet(),
      {...cardNames.keys, ...cardBacks}.map((n) => '$n.webp').toSet(),
    );
  });

  test('the cards weigh under 2.5 MB together', () {
    final total = _files().fold(0, (sum, f) => sum + f.lengthSync());
    expect(total, lessThan(2500000));
  });

  testWidgets('every card is bundled and fits 472 x 648', (tester) async {
    await tester.runAsync(() async {
      for (final name in {...cardNames.keys, ...cardBacks}) {
        final data = await rootBundle.load(cardAsset(name));
        final codec =
            await ui.instantiateImageCodec(data.buffer.asUint8List());
        final image = (await codec.getNextFrame()).image;
        expect(image.width, inInclusiveRange(454, 472), reason: name);
        expect(image.height, inInclusiveRange(647, 648), reason: name);
        image.dispose();
      }
    });
  });

  for (final dark in [true, false]) {
    testWidgets('every activity has a picture, dark: $dark', (tester) async {
      final keys = {
        for (final entry in allRegisteredActivities) entry.pictureKey,
        'memory',
        'wordle',
        'sudoku',
      };
      expect(keys.where((k) => !GamePicture.has(k)), isEmpty);
      await tester.pumpWidget(_app(
        Wrap(children: [for (final key in keys) GamePicture(key)]),
        dark: dark,
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an unknown key leaves the space empty', (tester) async {
    await tester.pumpWidget(_app(const GamePicture('escacs')));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(GamePicture)), const Size(64, 64 * .7));
  });

  testWidgets('the fan opens, and stands open at once when calm',
      (tester) async {
    const fan = CardFan(cards: ['aguila', 'leon', 'loro'], width: 132);
    // The first card painted is the left one: its tilt is the second number of
    // its rotation matrix.
    double tilt() => tester
        .widgetList<Transform>(find.descendant(
            of: find.byType(CardFan), matching: find.byType(Transform)))
        .elementAt(1)
        .transform
        .storage[1];

    await tester.pumpWidget(_app(fan, calm: false));
    expect(tilt(), 0);
    await tester.pumpAndSettle();
    expect(tilt(), closeTo(-.1219, .001)); // sin of -7 degrees

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(fan));
    await tester.pump();
    expect(tilt(), closeTo(-.1219, .001));
    expect(tester.getSize(find.byType(CardFan)).width, 3 * (132 - 28));
  });
}
