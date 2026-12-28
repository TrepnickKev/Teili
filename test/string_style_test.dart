import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Kevin's house style for the app's texts: no comma before "and" or
/// "und". Where German needs one to close a clause, the sentence is split.
void main() {
  for (final lang in ['en', 'de']) {
    test('no comma before and or und in $lang', () {
      final arb = jsonDecode(
        File('lib/l10n/app_$lang.arb').readAsStringSync(),
      ) as Map<String, Object?>;
      final bad = [
        for (final MapEntry(:key, :value) in arb.entries)
          if (!key.startsWith('@') &&
              value is String &&
              RegExp(r',\s+(and|und)\b').hasMatch(value))
            key,
      ];
      expect(bad, isEmpty);
    });
  }
}
