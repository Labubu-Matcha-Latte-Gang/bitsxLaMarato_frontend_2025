import 'package:bitsxlamarato_frontend_2025/qa/qa.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kQa is false by default so production builds drop the QA seam', () {
    expect(kQa, isFalse);
    expect(qaMarker(), isNull);
    expect(qaState(const RouteSettings(name: '/patient?qa=rec')), isNull);
    expect(qaMemorySeed('mid'), isNull);
    expect(qaSudokuSeed('mid'), isNull);
    expect(qaWordleSeed('mid'), isNull);
    expect(qaSortingSeed('mid'), isNull);
    expect(qaStroopSeed('mid'), isNull);
  });

  test('gameRandom returns a working Random instance', () {
    final rng = gameRandom();
    expect(rng.nextInt(100), inInclusiveRange(0, 99));
  });
}
