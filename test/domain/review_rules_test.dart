import 'package:bitsxlamarato_frontend_2025/domain/review_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('review rule thresholds match the clinician placeholders', () {
    expect(dropPoints, 5);
    expect(dropWeeks, 4);
    expect(idleDays, 7);
  });
}
