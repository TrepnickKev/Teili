import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/main.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';

void main() {
  late Directory dir;
  late SettingsStore settings;
  late AppController app;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-theme');
    settings = SettingsStore(dir);
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: settings,
      backgroundSync: false,
    );
  });
  tearDown(() => dir.delete(recursive: true));

  test('the theme setting round-trips and keeps the other settings', () async {
    expect(await settings.theme(), isNull);
    await settings.setLanguage('de');
    await settings.setTheme('dark');
    expect(await settings.theme(), 'dark');
    await settings.setTheme(null);
    expect(await settings.theme(), isNull);
    expect(await settings.language(), 'de');
  });

  test('the app saves the chosen theme, and System removes it', () async {
    expect(app.themeMode, ThemeMode.system);
    await app.setThemeMode(ThemeMode.light);
    expect(await settings.theme(), 'light');
    await app.setThemeMode(ThemeMode.dark);
    expect(await settings.theme(), 'dark');
    await app.setThemeMode(ThemeMode.system);
    expect(await settings.theme(), isNull);
  });

  testWidgets('a change applies right away', (t) async {
    await t.pumpWidget(TeiliApp(app: app));
    final context = t.element(find.byType(Scaffold));
    expect(Theme.of(context).brightness, Brightness.light);
    await t.runAsync(() => app.setThemeMode(ThemeMode.dark));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(
      Theme.of(t.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
  });

  test('values of the wrong type fall back to the defaults', () async {
    await File('${dir.path}/settings.json')
        .writeAsString('{"theme": 1, "language": true}');
    expect(await settings.theme(), isNull);
    expect(await settings.language(), isNull);
    await app.loadAppearance();
    expect(app.themeMode, ThemeMode.system);
    expect(app.locale, isNull);
  });

  test('an unknown theme name falls back to System default', () async {
    await settings.setTheme('sepia');
    await app.loadAppearance();
    expect(app.themeMode, ThemeMode.system);
  });

  test('settings changed at the same time all survive', () async {
    final other = SettingsStore(dir);
    await Future.wait([
      settings.setTheme('dark'),
      other.setLanguage('de'),
      settings.setNotifications(true, 'me'),
      for (var i = 0; i < 10; i++) other.setTheme(i.isEven ? 'light' : 'dark'),
    ]);
    expect(await settings.theme(), 'dark');
    expect(await settings.language(), 'de');
    expect(await settings.notificationsEnabled(), isTrue);
    expect(await settings.me(), 'me');
  });
}
