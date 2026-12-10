import 'package:material_ui/material_ui.dart' show DateUtils;

/// Formats minor units as e.g. "12.50 EUR".
String formatMoney(int minor, String currency) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')} $currency';
}

/// Parses "12", "12.5", "12,50" into minor units. Null when invalid.
int? parseMoney(String text) {
  final m = RegExp(r'^\s*(\d+)(?:[.,](\d{1,2}))?\s*$').firstMatch(text);
  if (m == null) return null;
  final cents = (m.group(2) ?? '').padRight(2, '0');
  return int.parse(m.group(1)!) * 100 + int.parse(cents);
}

/// Formats hundredths of a percent, e.g. 5000 as "50" and 3333 as "33.33".
String formatPercent(int hundredths) {
  final whole = hundredths ~/ 100;
  final rest = hundredths % 100;
  if (rest == 0) return '$whole';
  final digits = rest.toString().padLeft(2, '0');
  return '$whole.${digits.endsWith('0') ? digits[0] : digits}';
}

/// Parses "50", "33.33" or "12,5" into hundredths of a percent. Null when
/// invalid.
int? parsePercent(String text) => parseMoney(text);

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Today", "Yesterday", "Mon, 7 Dec" this year, "Mon, 7 Dec 2025" before.
String formatDay(DateTime day, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final d = DateUtils.dateOnly(day);
  // Count calendar days in UTC: a local day with a daylight saving switch
  // is 23 or 25 hours long, which would throw a plain difference off.
  final diff = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  final base = '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
  return d.year == today.year ? base : '$base ${d.year}';
}

/// "16:05".
String formatTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';

/// "Thu, 10 Dec 2026".
String formatDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';

/// The span of a group's bills: "10 Dec 2026", "7 – 10 Dec 2026",
/// "28 Nov – 10 Dec 2026" or "28 Dec 2025 – 3 Jan 2026".
String formatDateRange(DateTime first, DateTime last) {
  String dm(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  if (DateUtils.isSameDay(first, last)) return '${dm(last)} ${last.year}';
  if (first.year != last.year) {
    return '${dm(first)} ${first.year} – ${dm(last)} ${last.year}';
  }
  if (first.month == last.month) {
    return '${first.day} – ${dm(last)} ${last.year}';
  }
  return '${dm(first)} – ${dm(last)} ${last.year}';
}
