import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/group_screen.dart';

void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-syncbutton');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    await app.setDisplayName('Emma');
    g = await app.createGroup('Family', 'EUR');
    // Wi-Fi only, and no phone met yet, so nobody can be reached.
    await app.setNostrRelays(g, const []);
  });
  tearDown(() => dir.delete(recursive: true));

  testWidgets('the sync button syncs right away, codes are in the menu', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupScreen(app: app, groupId: g.groupId),
      ),
    );
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.byTooltip('Sync now'));
      for (var i = 0; i < 300; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump();
        if (find.byType(SnackBar).evaluate().isNotEmpty) break;
      }
    });
    await t.pump();
    // No choice of how to sync, just the result.
    expect(find.text('Show my sync code'), findsNothing);
    expect(
      find.text(
        "Couldn't reach anyone in the group. "
        'Check the connection and try again.',
      ),
      findsOneWidget,
    );

    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Sync with a code'));
    await t.pumpAndSettle();
    expect(find.text('Show my sync code'), findsOneWidget);
    expect(find.text("Scan a member's sync code"), findsOneWidget);
    expect(find.text("Paste a member's sync link"), findsOneWidget);
  });
}
