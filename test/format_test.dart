import 'package:flutter_test/flutter_test.dart';
import 'package:peer_split/ui/format.dart';

void main() {
  test('parses and formats money in minor units', () {
    expect(parseMoney('12'), 1200);
    expect(parseMoney('12.5'), 1250);
    expect(parseMoney('12,05'), 1205);
    expect(parseMoney('abc'), isNull);
    expect(formatMoney(-1205, 'EUR'), '-12.05 EUR');
  });
}
