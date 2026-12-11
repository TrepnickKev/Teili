import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:tabkin/l10n/app_localizations.dart';
import 'package:tabkin/ui/format.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  setUpAll(() => initializeDateFormatting('en'));

  test('parses and formats money in minor units', () {
    expect(parseMoney('12'), 1200);
    expect(parseMoney('12.5'), 1250);
    expect(parseMoney('12,05'), 1205);
    expect(parseMoney('abc'), isNull);
    expect(formatMoney(-1205, 'EUR', en), '-12.05 EUR');
  });

  test('parses and formats percentages in hundredths', () {
    expect(parsePercent('50'), 5000);
    expect(parsePercent('33,33'), 3333);
    expect(parsePercent('12.5'), 1250);
    expect(formatPercent(5000), '50');
    expect(formatPercent(3333), '33.33');
    expect(formatPercent(1250), '12.5');
    expect(formatPercent(5), '0.05');
  });

  test('day names stay right across a daylight saving switch', () {
    // Europe switches on the last Sunday of March and October.
    expect(
      formatDay(DateTime(2026, 3, 29), en, now: DateTime(2026, 3, 30)),
      'Yesterday',
    );
    expect(
      formatDay(DateTime(2026, 3, 29, 23), en, now: DateTime(2026, 3, 29, 1)),
      'Today',
    );
    expect(
      formatDay(DateTime(2026, 10, 25), en, now: DateTime(2026, 10, 26)),
      'Yesterday',
    );
    expect(
      formatDay(
        DateTime(2026, 10, 25, 0, 30),
        en,
        now: DateTime(2026, 10, 25, 23, 30),
      ),
      'Today',
    );
  });
}
