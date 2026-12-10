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
