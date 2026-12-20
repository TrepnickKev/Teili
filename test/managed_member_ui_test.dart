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
      backgroundSync: false,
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

  testWidgets('a guardian picks whom of several to stop managing', (t) async {
    const kid = 'managed-0123456789abcdef0123456789abcdef';
    final others = <Identity>[];
    await t.runAsync(() async {
      for (final name in ['Bob', 'Carol']) {
        final who = await Identity.generate();
        others.add(who);
        await g.append(who, EventType.memberJoined, {
          'name': name,
          'invitedBy': app.me.publicKeyHex,
        });
      }
      await g.append(app.me, EventType.memberManaged, {
        'memberId': kid,
        'name': 'Oma',
      });
      for (final who in others) {
        await g.append(app.me, EventType.guardianAdded, {
          'memberId': kid,
          'guardian': who.publicKeyHex,
        });
      }
    });
    await openMembers(t);
    await t.tap(find.text('Oma'));
    await t.pumpAndSettle();
    await t.tap(find.text('Stop someone managing Oma'));
    await t.pumpAndSettle();
    expect(find.text('Who should no longer manage Oma?'), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byType(SimpleDialog),
        matching: find.text('Carol'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Stop Carol managing Oma?'), findsOneWidget);
    await t.tap(find.text('Remove'));
    await t.pump();
    await t.runAsync(() async {
      for (var i = 0; i < 200; i++) {
        if (!g.state.members[kid]!.guardians.contains(others[1].publicKeyHex)) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await t.pumpAndSettle();
    expect(g.state.members[kid]!.guardians, {
      app.me.publicKeyHex,
      others[0].publicKeyHex,
    });
  });
}
