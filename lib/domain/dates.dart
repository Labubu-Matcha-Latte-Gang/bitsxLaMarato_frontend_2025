/// Date parsing, relative session labels and numeric formatting for Catalan UI.
library;

const List<String> _monthsCa = [
  'gen',
  'feb',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ag',
  'set',
  'oct',
  'nov',
  'des',
];

final RegExp _hasTime = RegExp(r'[T ]\d{2}:\d{2}');
final RegExp _hasTz = RegExp(r'(?:Z|[+-]\d{2}:?\d{2})$', caseSensitive: false);

/// Parses a backend timestamp. ISO strings with a time part and no timezone
/// offset are treated as UTC (as returned by SQLAlchemy naive datetimes) and
/// converted to local time.
DateTime? parseBackendDate(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  var normalized = trimmed;
  if (_hasTime.hasMatch(normalized) && !_hasTz.hasMatch(normalized)) {
    normalized = '${normalized}Z';
  }
  return DateTime.tryParse(normalized)?.toLocal();
}

/// Local calendar day in UTC coordinates so differences ignore DST hour shifts.
DateTime _calendarUtc(DateTime dt) {
  final local = dt.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Formats a session timestamp as `Avui, 08:00`, `Ahir, 18:20` or `10 des, 17:40`.
String formatSessionDate(DateTime date, {DateTime? now}) {
  final local = date.toLocal();
  final ref = (now ?? DateTime.now()).toLocal();
  final diffDays = _calendarUtc(ref).difference(_calendarUtc(local)).inDays;
  final hhmm = '${_two(local.hour)}:${_two(local.minute)}';

  if (diffDays == 0) return 'Avui, $hhmm';
  if (diffDays == 1) return 'Ahir, $hhmm';
  return '${local.day} ${_monthsCa[local.month - 1]}, $hhmm';
}

/// Short week-end label such as `22 des` or `3 nov`.
String formatShortDay(DateTime date) {
  final local = date.toLocal();
  return '${local.day} ${_monthsCa[local.month - 1]}';
}

/// Formats a weekly label as `la setmana del 22 des`.
String formatWeekOf(DateTime windowEnd) =>
    'la setmana del ${formatShortDay(windowEnd)}';

/// Formats elapsed or reaction seconds as `2 min 05 s`.
String formatDuration(num seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.round() : 0;
  final minutes = total ~/ 60;
  final rem = total % 60;
  return '$minutes min ${_two(rem)} s';
}

/// Formats a decimal number using a Catalan comma, e.g. `2,5`.
String decimalComma(num value, {int decimals = 1}) =>
    value.toStringAsFixed(decimals).replaceAll('.', ',');
