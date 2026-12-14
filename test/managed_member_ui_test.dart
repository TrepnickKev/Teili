import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/events.dart';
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
    dir = await Directory.systemTemp.createTemp('teili-managed');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
    )..me = await Identity.generate();
    await app.setDisplayName('Emma');
    g = await app.createGroup('Family', 'EUR');
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> openMembers(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupScreen(app: app, groupId: g.groupId),
      ),
    );
    await t.pump();
    if (find.text('Members').evaluate().isNotEmpty) {
      await t.tap(find.text('Members'));
      await t.pumpAndSettle();
    }
  }

  testWidgets('active members can add someone without the app', (t) async {
    await openMembers(t);
    expect(find.text('Add someone without the app'), findsOneWidget);
  });

  testWidgets('someone who left cannot add anyone', (t) async {
    await t.runAsync(() => g.append(app.me, EventType.memberLeft, {}));
    await openMembers(t);
    expect(find.text('Add someone without the app'), findsNothing);
  });
}
