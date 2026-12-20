import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show DateUtils;

import '../core/split.dart' show oneShare;
import '../l10n/app_localizations.dart';

/// Formats minor units as e.g. "12.50 EUR", or "12,50 EUR" in German. The
/// currency code stays after the number in every language, so all
/// currencies look the same.
String formatMoney(int minor, String currency, AppLocalizations l) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  final point = NumberFormat.decimalPattern(l.localeName).symbols.DECIMAL_SEP;
  return '$sign${abs ~/ 100}$point${(abs % 100).toString().padLeft(2, '0')} '
      '$currency';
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

/// Formats thousandths of a share, e.g. 1000 as "1" and 1500 as "1.5".
String formatShare(int thousandths) {
  final whole = thousandths ~/ oneShare;
  final rest = thousandths % oneShare;
  if (rest == 0) return '$whole';
  final digits = rest
      .toString()
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$whole.$digits';
}

/// Parses "1", "1.5" or "0,25" into thousandths of a share. Null when
/// invalid.
int? parseShare(String text) {
  final m = RegExp(r'^\s*(\d+)(?:[.,](\d{1,3}))?\s*$').firstMatch(text);
  if (m == null) return null;
  final rest = (m.group(2) ?? '').padRight(3, '0');
  return int.parse(m.group(1)!) * oneShare + int.parse(rest);
}

/// "Today", "Yesterday", "Mon, 7 Dec" this year, "Mon, 7 Dec 2025" before.
String formatDay(DateTime day, AppLocalizations l, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final d = DateUtils.dateOnly(day);
  // Count calendar days in UTC: a local day with a daylight saving switch
  // is 23 or 25 hours long, which would throw a plain difference off.
  final diff = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (diff == 0) return l.dateToday;
  if (diff == 1) return l.dateYesterday;
  return _format(
    d.year == today.year
        ? l.datePatternWeekdayDayMonth
        : l.datePatternWeekdayDayMonthYear,
    d,
    l,
  );
}

/// "16:05".
String formatTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';

/// "Thu, 10 Dec 2026".
String formatDate(DateTime d, AppLocalizations l) =>
    _format(l.datePatternWeekdayDayMonthYear, d, l);

/// The span of a group's bills: "10 Dec 2026", "7 – 10 Dec 2026",
/// "28 Nov – 10 Dec 2026" or "28 Dec 2025 – 3 Jan 2026".
String formatDateRange(DateTime first, DateTime last, AppLocalizations l) {
  final full = _format(l.datePatternDayMonthYear, last, l);
  if (DateUtils.isSameDay(first, last)) return full;
  if (first.year != last.year) {
    return l.dateRange(_format(l.datePatternDayMonthYear, first, l), full);
  }
  if (first.month == last.month) {
    return l.dateRange(_format(l.datePatternDay, first, l), full);
  }
  return l.dateRange(_format(l.datePatternDayMonth, first, l), full);
}

String _format(String pattern, DateTime d, AppLocalizations l) =>
    DateFormat(pattern, l.localeName).format(d);
