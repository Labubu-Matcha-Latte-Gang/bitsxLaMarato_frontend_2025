import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitsxlamarato_frontend_2025/domain/activity_registry.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/card_fan.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/game_pictures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

List<File> _files([String folder = 'assets/cards']) =>
    Directory(folder).listSync().whereType<File>().toList();

const _small = 'assets/cards/small';

Widget _app(Widget child, {bool dark = true, bool calm = true}) => MaterialApp(
      theme: nsTheme(dark ? Brightness.dark : Brightness.light),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: calm),
        child: Center(child: child),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every card name has both files and every file has a name', () {
    final names =
        {...cardNames.keys, ...cardBacks}.map((n) => '$n.webp').toSet();
    for (final folder in ['assets/cards', _small]) {
      expect(_files(folder).map((f) => f.uri.pathSegments.last).toSet(), names,
          reason: folder);
    }
  });

  test('both sets weigh under 2.7 MB together', () {
    final total = [..._files(), ..._files(_small)]
        .fold(0, (sum, f) => sum + f.lengthSync());
    expect(total, lessThan(2700000));
  });

  test('up to 130 device pixels a card takes the small set', () {
    expect(cardAsset('leon', 130), 'assets/cards/small/leon.webp');
    expect(cardAsset('leon', 131), 'assets/cards/leon.webp');
  });

  testWidgets('every card is bundled in both sizes', (tester) async {
    await tester.runAsync(() async {
      for (final name in {...cardNames.keys, ...cardBacks}) {
        for (final (pixels, width, height) in [
          (472.0, 472, 648),
          (100.0, 118, 162),
        ]) {
          final data = await rootBundle.load(cardAsset(name, pixels));
          final codec =
              await ui.instantiateImageCodec(data.buffer.asUint8List());
          final image = (await codec.getNextFrame()).image;
          // Some originals are a little narrower than the others.
          expect(image.width, inInclusiveRange(width - 18, width),
              reason: name);
          expect(image.height, inInclusiveRange(height - 1, height),
              reason: name);
          image.dispose();
        }
      }
    });
  });

  testWidgets('the fan draws the set that fits the pixel ratio',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final (ratio, folder) in [(1.0, _small), (2.0, 'assets/cards')]) {
      tester.view.devicePixelRatio = ratio;
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        home: const Center(
            child: CardFan(cards: ['leon', 'loro', 'vaca'], width: 100)),
      ));
      await tester.pumpAndSettle();
      expect(
          (tester.widget<Image>(find.byType(Image).first).image as AssetImage)
              .assetName,
          '$folder/leon.webp');
    }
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
