import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/home_screen.dart';
import 'package:teili/ui/settings_screen.dart';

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

  testWidgets('settings keep only general app settings', (t) async {
    await pump(t, SettingsScreen(app: app, store: SettingsStore(dir)));
    expect(find.text('Lightning address'), findsNothing);
    expect(find.text('Your identity'), findsNothing);
    expect(find.text('Language'), findsOneWidget);
  });
}
