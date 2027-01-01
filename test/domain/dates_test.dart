import 'package:bitsxlamarato_frontend_2025/domain/dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseBackendDate treats timezone-less timestamps as UTC converted to local', () {
    expect(parseBackendDate(null), isNull);
    expect(parseBackendDate('   '), isNull);

    final naive = parseBackendDate('2025-12-22T08:00:00');
    final explicitUtc = parseBackendDate('2025-12-22T08:00:00Z');
    final expectedUtc = DateTime.utc(2025, 12, 22, 8, 0, 0).toLocal();

    expect(naive, expectedUtc);
    expect(explicitUtc, expectedUtc);
    expect(naive!.isUtc, isFalse);

    final offset = parseBackendDate('2025-12-22T09:00:00+01:00');
    expect(offset, expectedUtc);
  });

  test('formatSessionDate formats Avui, Ahir and day month labels', () {
    final now = DateTime(2025, 12, 22, 12, 0);

    expect(
      formatSessionDate(DateTime(2025, 12, 22, 8, 0), now: now),
      'Avui, 08:00',
    );
    expect(
      formatSessionDate(DateTime(2025, 12, 21, 18, 20), now: now),
      'Ahir, 18:20',
    );
    expect(
      formatSessionDate(DateTime(2025, 12, 10, 17, 40), now: now),
      '10 des, 17:40',
    );
    expect(
      formatSessionDate(DateTime(2025, 11, 3, 9, 5), now: now),
      '3 nov, 09:05',
    );
  });

  test('formatShortDay and formatWeekOf reproduce design labels', () {
    expect(formatShortDay(DateTime(2025, 11, 3)), '3 nov');
    expect(formatWeekOf(DateTime(2025, 12, 22)), 'la setmana del 22 des');
  });

  test('formatDuration and decimalComma format times and Catalan decimals', () {
    expect(formatDuration(0), '0 min 00 s');
    expect(formatDuration(125), '2 min 05 s');
    expect(formatDuration(119.6), '2 min 00 s');
    expect(decimalComma(2.5), '2,5');
    expect(decimalComma(8), '8,0');
  });
}
