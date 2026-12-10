import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Tabkin must stay buildable for F-Droid: no proprietary Google services
/// (Play Services, Firebase, ML Kit, ads) anywhere in the dependency tree.
/// This guards the resolved Dart packages; the native Android libraries they
/// pull in are listed in README.md.
void main() {
  test('no proprietary Google packages in pubspec.lock', () {
    final lock = File('pubspec.lock').readAsStringSync();
    final packages = RegExp(
      r'^  ([a-z0-9_]+):\r?$',
      multiLine: true,
    ).allMatches(lock).map((m) => m.group(1)!).toList();
    expect(packages, isNotEmpty);
    final banned = RegExp(
      r'firebase|google_mobile_ads|google_mlkit|mlkit|play_services|'
      r'google_sign_in|google_maps|mobile_scanner|in_app_review|in_app_update|'
      r'sentry|crashlytics',
    );
    expect(packages.where(banned.hasMatch), isEmpty);
  });
}
