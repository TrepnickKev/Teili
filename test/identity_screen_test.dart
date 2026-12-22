import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/about_screen.dart';
import 'package:teili/ui/home_screen.dart';
import 'package:teili/ui/settings_screen.dart';
import 'package:teili/ui/teili_logo.dart';

void main() {
  late Directory dir;
  late AppController app;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-identity');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    await app.setDisplayName('Emma');
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> pump(WidgetTester t, Widget home) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pump();
  }

  testWidgets('the avatar opens the identity with name and Lightning', (
    t,
  ) async {
    await pump(t, HomeScreen(app: app));
    expect(find.byTooltip('Your identity'), findsOneWidget);
    await t.tap(find.byTooltip('Your identity'));
    await t.pumpAndSettle();
    expect(find.text('Your identity'), findsOneWidget);
    expect(find.text('Your name'), findsOneWidget);
    expect(find.text('Emma'), findsWidgets);
    expect(find.text('Lightning address'), findsOneWidget);
  });

  testWidgets('the logo at the top left opens About', (t) async {
    PackageInfo.setMockInitialValues(
      appName: 'Teili',
      packageName: 'com.teili.split',
      version: '0.5.0',
      buildNumber: '6',
      buildSignature: '',
    );
    await pump(t, HomeScreen(app: app));
    final logo = find.byTooltip('About Teili');
    expect(logo, findsOneWidget);
    // Left of the title, where the back button would be.
    expect(t.getCenter(logo).dx, lessThan(t.getCenter(find.text('Teili')).dx));
    expect(find.byType(TeiliLogo), findsOneWidget);
    await t.tap(logo);
    await t.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
    // The logo again, large, above the name.
    expect(find.byType(TeiliLogo), findsWidgets);
    expect(find.text('Version 0.5.0'), findsOneWidget);
  });

  testWidgets('settings keep only general app settings', (t) async {
    await pump(t, SettingsScreen(app: app, store: SettingsStore(dir)));
    expect(find.text('Lightning address'), findsNothing);
    expect(find.text('Your identity'), findsNothing);
    expect(find.text('Language'), findsOneWidget);
  });
}
