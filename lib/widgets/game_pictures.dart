// One small picture per game, level and test (the design's PIC). Never a letter.
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'card_fan.dart';

// Colours of the artwork itself: the same in both themes.
const _red = Color(0xFFFF6B6B);
const _yellow = Color(0xFFFFD53D);
const _blue = Color(0xFF5C9DFF);
const _green = Color(0xFF46CF78);
const _grey = Color(0xFFAEB6C1);
const _white = Color(0xFFFFFFFF);
const _symbolEdge = Color(0xFF1E2124);
const _symbolColors = [
  Color(0xFFE76F51),
  Color(0xFF2A9D8F),
  Color(0xFF457B9D),
  Color(0xFFF4A261),
];

/// Triangle, square, circle, star on a 24 x 24 grid.
const _shapes = [
  '<path d="M12 3L22 21H2z"/>',
  '<path d="M3 3h18v18H3z"/>',
  '<circle cx="12" cy="12" r="9.500"/>',
  '<path d="M12 1.500l3.200 6.900 7.300.9-5.400 5.100 1.400 7.400L12 18.100l-6.500 '
      '3.700 1.400-7.400L1.500 9.300l7.300-.9z"/>',
];

String _hex(Color c) =>
    '#${[c.r, c.g, c.b].map((v) => (v * 255).round().toRadixString(16).padLeft(2, '0')).join()}';

Widget _svg(String body, double width, double height) => SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height">'
      '$body</svg>',
      width: width,
      height: height,
      excludeFromSemantics: true,
    );

/// A card of the sorting game in small: [color] and [shape] are 0 to 3,
/// [count] is 1 to 4.
class SymbolCard extends StatelessWidget {
  const SymbolCard({
    super.key,
    required this.color,
    required this.shape,
    required this.count,
    this.width = 29,
    this.radius = 6,
  });

  final int color, shape, count;
  final double width, radius;

  @override
  Widget build(BuildContext context) {
    final colors = NsColors.of(context);
    // Inside the 1 px border.
    final w = width - 2, h = width * 4 / 3 - 2;
    final cell = .34 * w, gapX = .06 * w, gapY = .06 * h;
    final rows = count > 2 ? 2 : 1;
    final top = (h - rows * cell - (rows - 1) * gapY) / 2;
    final body = StringBuffer();
    for (var i = 0; i < count; i++) {
      final alone = count == 1 || (count == 3 && i == 2);
      final x = alone ? (w - cell) / 2 : (w - gapX) / 2 - cell + i % 2 * (cell + gapX);
      final y = top + i ~/ 2 * (cell + gapY);
      body.write('<g transform="translate($x $y) scale(${cell / 24})" '
          'fill="${_hex(_symbolColors[color])}" stroke="${_hex(_symbolEdge)}" '
          'stroke-width="1.5" stroke-linejoin="round">${_shapes[shape]}</g>');
    }
    return Container(
      width: width,
      height: width * 4 / 3,
      decoration: BoxDecoration(
        color: colors.cardFace,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: colors.cardEdge),
      ),
      child: _svg('$body', w, h),
    );
  }
}

/// The picture of an activity by its key: `ActivityEntry.pictureKey` of the
/// registry, or `memory`, `wordle`, `sudoku` for a family. An unknown key
/// leaves the space empty. Silent for screen readers.
class GamePicture extends StatelessWidget {
  const GamePicture(this.pictureKey, {super.key, this.width = 64});

  final String pictureKey;

  /// The drawings scale with it; the small cards keep their size, as in the
  /// design. The height is 7/10 of it.
  final double width;

  static bool has(String key) => _pictures.containsKey(key);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: width * .7,
          child: Center(
            child: _pictures[pictureKey]?.call(NsColors.of(context)),
          ),
        ),
      );
}

typedef _Picture = Widget Function(NsColors colors);

final Map<String, _Picture> _pictures = {
  'memory': _fan(['leon', 'piramides', 'loro']),
  'memory_animals': _fan(['aguila', 'leon', 'panda']),
  'memory_monuments': _fan(['eiffel', 'piramides', 'taj-mahal']),
  'wordle': _wordle(['aapaa', 'capaa', 'ccccc']),
  'wordle_easy': _wordle(['ccaca', 'ccccc', 'ooooo']),
  'wordle_med': _wordle(['capaa', 'apaca', 'ooooo']),
  'wordle_hard': _wordle(['aaaaa', 'aapaa', 'ooooo']),
  'sorting_guided': _duo((0, 0, 1), (0, 1, 1)),
  'sorting_std': _duo((1, 1, 2), (2, 2, 3)),
  'sorting_flex': _duo((3, 3, 1), (0, 2, 4), clock: true),
  'sudoku': _sudoku('690350800'),
  'sudoku_easy': _sudoku('690352801'),
  'sudoku_med': _sudoku('500020070'),
  'sudoku_hard': _sudoku('100000080'),
  'stroop': _ink(
    texts: const [_Text('VERMELL', 51, 22, 800, _blue, tracking: -.5)],
  ),
  'memoritzar_sequencies': _ink(
    under: [_Dashed(_tile(87.5, 30, 21, 6), _grey, 2.5, 4, 4)],
    body: '<rect x="11" y="42" width="21" height="21" rx="6" fill="${_hex(_red)}"/>'
        '<rect x="36.5" y="30" width="21" height="21" rx="6" fill="${_hex(_yellow)}"/>'
        '<rect x="62" y="18" width="21" height="21" rx="6" fill="${_hex(_blue)}"/>',
  ),
  'suma_rapida': _ink(texts: const [_Text('3 + 4', 54, 36, 700, _white)]),
  'fluidesa_alternant': (colors) => _ink(
        body: '<path d="M14 14h42a6 6 0 0 1 6 6v20a6 6 0 0 1-6 6H30l-9 9v-9h-7a6 6 0 0 1-6-6V20a6 6 0 0 1 6-6z" fill="${_hex(_blue)}"/>'
            '<path d="M18 30c6-8 18-8 25 0 2-3 5-5 8-6v12c-3-1-6-3-8-6-7 8-19 8-25 0z" fill="${_hex(colors.stage)}"/>'
            '<path d="M68 32h38a6 6 0 0 1 6 6v18a6 6 0 0 1-6 6h-5v9l-9-9H68a6 6 0 0 1-6-6V38a6 6 0 0 1 6-6z" fill="${_hex(_yellow)}"/>'
            '<path d="M87 42c-9-4-11 3-9 8s5 8 9 6c4 2 7-1 9-6s0-12-9-8zM87 41c0-3 2-5 5-5" fill="${_hex(colors.stage)}" stroke="${_hex(colors.stage)}" stroke-width="2"/>',
      )(colors),
  'troba_intrus': _ink(
    body: [
      for (var i = 0; i < 6; i++)
        i == 4
            ? '<path d="M60 45l12 21H48z" fill="${_hex(_yellow)}"/>'
            : '<circle cx="${28 + i % 3 * 32}" cy="${26 + i ~/ 3 * 31}" r="10" fill="${_hex(_blue)}"/>',
    ].join(),
  ),
  'planifica_ruta': (colors) => _ink(
        under: [
          _Dashed(
            Path()
              ..moveTo(22, 62)
              ..lineTo(96, 62)
              ..lineTo(98, 22),
            _grey,
            2.5,
            1,
            6,
            cap: StrokeCap.round,
          ),
        ],
        body: '<path d="M22 62L46 24L70 52L98 22" fill="none" stroke="${_hex(_green)}" stroke-width="4" stroke-linejoin="round"/>'
            '${[(22, 62), (46, 24), (70, 52), (98, 22), (96, 62)].indexed.map((p) => '<circle cx="${p.$2.$1}" cy="${p.$2.$2}" r="7" fill="${_hex(p.$1 == 4 ? colors.stage : _white)}" stroke="${_hex(_white)}" stroke-width="2.5"/>').join()}',
      )(colors),
};

_Picture _fan(List<String> cards) => (_) => CardSpread(
      cards: cards,
      width: 29,
      overlap: 5,
      angle: 8,
      offsets: const [0, -2, 0],
      radius: 4,
      shadow: const BoxShadow(
        color: Color.fromRGBO(0, 0, 0, .35),
        offset: Offset(0, 1),
        blurRadius: 4,
      ),
    );

_Picture _duo((int, int, int) a, (int, int, int) b, {bool clock = false}) =>
    (colors) => Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SymbolCard(color: a.$1, shape: a.$2, count: a.$3),
                const SizedBox(width: 5),
                SymbolCard(color: b.$1, shape: b.$2, count: b.$3),
              ],
            ),
            if (clock)
              Positioned(
                right: -7,
                bottom: -7,
                child: Container(
                  width: 22,
                  height: 22,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                  ),
                  // Heavier than the icon widget's stroke.
                  child: _svg(
                    '<g fill="none" stroke="${_hex(colors.onAccent)}" stroke-width="2.3" '
                    'stroke-linecap="round" stroke-linejoin="round">'
                    '<circle cx="12" cy="12" r="8.5"/><path d="M12 7v5l3.5 2"/></g>',
                    24,
                    24,
                  ),
                ),
              ),
          ],
        );

Path _tile(double x, double y, double side, double radius) => Path()
  ..addRRect(RRect.fromLTRBR(
      x, y, x + side, y + side, Radius.circular(radius)));

/// Rows of tiles: c in place, p elsewhere, a absent, o empty.
_Picture _wordle(List<String> rows) => (colors) {
      final under = <_Shape>[];
      for (var y = 0; y < rows.length; y++) {
        for (var x = 0; x < rows[y].length; x++) {
          final tile = _tile(3 + x * 23.5, 7 + y * 24.0, 20, 5);
          switch (rows[y][x]) {
            case 'c':
              under.add(_Filled(tile, colors.accent));
            case 'p':
              under
                ..add(_Filled(tile, colors.accentSoft))
                ..add(_Dashed(tile, colors.accent, 2, 4, 3));
            case 'a':
              under.add(_Filled(tile, colors.ink2.withValues(alpha: .34)));
            case 'o':
              under.add(_Dashed(tile, colors.outline, 2, double.infinity, 0));
          }
        }
      }
      return _Drawing(under: under);
    };

_Picture _sudoku(String digits) => (colors) => _Drawing(
      body: '<rect x="21" y="3" width="78" height="78" rx="9" fill="${_hex(colors.bg)}" stroke="${_hex(colors.ink)}" stroke-width="3"/>'
          '<path d="M47 3v78M73 3v78M21 29h78M21 55h78" fill="none" stroke="${_hex(colors.outline)}" stroke-width="1.5"/>',
      texts: [
        for (var i = 0; i < digits.length; i++)
          if (digits[i] != '0')
            _Text(digits[i], 23.5 + i ~/ 3 * 26, 19, 700, colors.ink,
                x: 34.0 + i % 3 * 26),
      ],
    );

/// A picture on the dark ground of the Stroop stage.
_Picture _ink({
  List<_Shape> under = const [],
  String body = '',
  List<_Text> texts = const [],
}) =>
    (colors) => _Drawing(
          under: [
            _Filled(
              Path()
                ..addRRect(RRect.fromLTRBR(
                    0, 0, 120, 84, const Radius.circular(NsRadius.m))),
              colors.stage,
            ),
            ...under,
          ],
          body: body,
          texts: texts,
        );

/// A drawing on the design's 120 x 84 grid: [under] is painted first, then the
/// SVG [body], then the [texts]. flutter_svg draws no dashes and no variable
/// font weights, so both are painted here.
class _Drawing extends StatelessWidget {
  const _Drawing({
    this.under = const [],
    this.body = '',
    this.texts = const [],
  });

  final List<_Shape> under;
  final String body;
  final List<_Text> texts;

  @override
  Widget build(BuildContext context) => FittedBox(
        child: CustomPaint(
          painter: _ShapePainter(under),
          foregroundPainter: _TextPainter(texts),
          child: _svg(body, 120, 84),
        ),
      );
}

sealed class _Shape {
  const _Shape(this.path, this.color);

  final Path path;
  final Color color;
}

class _Filled extends _Shape {
  const _Filled(super.path, super.color);
}

/// A stroke of [on] units with [off] units between.
class _Dashed extends _Shape {
  const _Dashed(super.path, super.color, this.width, this.on, this.off,
      {this.cap = StrokeCap.butt});

  final double width, on, off;
  final StrokeCap cap;
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shapes);

  final List<_Shape> shapes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final shape in shapes) {
      final paint = Paint()..color = shape.color;
      if (shape is! _Dashed) {
        canvas.drawPath(shape.path, paint);
        continue;
      }
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = shape.width
        ..strokeCap = shape.cap;
      if (shape.on.isInfinite) {
        canvas.drawPath(shape.path, paint);
        continue;
      }
      for (final PathMetric metric in shape.path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += shape.on + shape.off) {
          canvas.drawPath(metric.extractPath(d, d + shape.on), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.shapes != shapes;
}

/// A line of text centred on [x] with its baseline at [y].
class _Text {
  const _Text(this.text, this.y, this.size, this.weight, this.color,
      {this.x = 60, this.tracking = 0});

  final String text;
  final double x, y, size, tracking;
  final int weight;
  final Color color;
}

class _TextPainter extends CustomPainter {
  const _TextPainter(this.texts);

  final List<_Text> texts;

  @override
  void paint(Canvas canvas, Size size) {
    for (final t in texts) {
      final painter = TextPainter(
        text: TextSpan(
          text: t.text,
          style: nsText(t.size, t.weight, tracking: t.tracking / t.size)
              .copyWith(color: t.color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final baseline = painter
          .computeDistanceToActualBaseline(TextBaseline.alphabetic);
      painter
        ..paint(canvas, Offset(t.x - painter.width / 2, t.y - baseline))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_TextPainter old) => old.texts != texts;
}
