// Text styles: the bundled Inter and the sizes that follow the window.
import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Base text size of controls in the current area: 18 in the patient shell
/// and its dialogs, 16 elsewhere.
class NsTextSize extends InheritedWidget {
  const NsTextSize({super.key, required this.size, required super.child});

  final double size;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NsTextSize>()?.size ?? 16;

  @override
  bool updateShouldNotify(NsTextSize old) => old.size != size;
}

/// An Inter style. [weight] is the value on the variable font's axis (450, 680
/// and so on) and [tracking] is in em, as in the design.
TextStyle nsText(double size, int weight,
        {double? height, double tracking = 0}) =>
    TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      // Only the nine named weights exist here; the axis carries the real one.
      fontWeight: FontWeight.values[(weight / 100).round().clamp(1, 9) - 1],
      fontVariations: [
        FontVariation('wght', weight.toDouble()),
        FontVariation('opsz', size.clamp(14, 32).toDouble()),
      ],
      height: height,
      letterSpacing: tracking * size,
    );

// Sizes of the design's type table. All take the window size; 1rem is 16.

double _clamp(double min, double preferred, double max) =>
    preferred.clamp(min, max).toDouble();

double _vw(Size s, double v) => s.width * v / 100;
double _vh(Size s, double v) => s.height * v / 100;

bool _shortNarrow(Size s) =>
    s.width < NsWidth.twoColumns && s.height <= NsHeight.shortNarrowMax;
bool _shortWide(Size s) =>
    s.width >= NsWidth.twoColumns && s.height <= NsHeight.shortWideMax;

double landingDisplaySize(Size s) {
  if (_shortNarrow(s)) return _vw(s, 10.4).clamp(0, 38).toDouble();
  if (_shortWide(s)) {
    final byWidth = _vw(s, 6.9), byHeight = _vh(s, 12.5);
    return byWidth < byHeight ? byWidth : byHeight;
  }
  return _clamp(40, _vw(s, 6.9), 100);
}

double landingTitleSize(Size s) {
  if (_shortNarrow(s)) return 26;
  if (_shortWide(s)) return _vh(s, 6.6).clamp(0, 52).toDouble();
  return _clamp(30, 19.2 + _vw(s, 2.5), 52);
}

double spokenSentenceSize(Size s) {
  if (_shortNarrow(s)) return 26;
  if (_shortWide(s)) return _vh(s, 7.6).clamp(0, 58).toDouble();
  return _clamp(28, 16 + _vw(s, 3.1), 58);
}

/// What was said, inside a step of the landing.
double stepTranscriptSize(Size s) =>
    _shortNarrow(s) ? 17 : _clamp(18, 16 + _vw(s, .8), 26);

double authTitleSize(Size s) => _clamp(32, 24 + _vw(s, 2), 44);

/// Patient page title and greeting.
double pageTitleSize(Size s) => _clamp(26, 19.2 + _vw(s, 1.7), 40);

double doctorTitleSize(Size s) => _clamp(28, 22.4 + _vw(s, 1.4), 38);

/// "Com es juga" above a game.
double gameIntroTitleSize(Size s) => _clamp(28, 22.4 + _vw(s, 1.4), 36);

double detailTitleSize(Size s) => _clamp(24, 19.2 + _vw(s, 1.2), 34);

double recorderQuestionSize(Size s) => _clamp(26, 17.6 + _vw(s, 2.2), 44);

double transcriptSize(Size s) => _clamp(22, 17.6 + _vw(s, 1), 30);

double savedHeadingSize(Size s) => _clamp(26, 20.8 + _vw(s, 1.4), 36);

double bigTextSize(Size s) =>
    s.width < NsWidth.tablet && s.height <= NsHeight.shortNarrowMax
        ? 22
        : _clamp(24, 19.2 + _vw(s, 1.3), 32);

double stroopWordSize(Size s) => _clamp(48, 28.8 + _vw(s, 6), 96);
