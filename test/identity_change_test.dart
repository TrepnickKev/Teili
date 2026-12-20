import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/identity_move.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/qr_show_screen.dart';

const relay = 'wss://relay.test';

void main() {
  late Directory dir;
  late SettingsStore settings;
  late AppController app;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-identity');
    settings = SettingsStore(dir);
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: settings,
      backgroundSync: false,
    )..me = await Identity.generate();
  });
  tearDown(() => dir.delete(recursive: true));

  test('another avatar keeps notifications on the new member id', () async {
    await settings.setNotifications(true, app.me.publicKeyHex);
    await app.rerollIdentity();
    expect(await settings.me(), app.me.publicKeyHex);
    expect(
      (await const IdentityStore().loadOrCreate()).publicKeyHex,
      app.me.publicKeyHex,
    );
  });

  test('a roll still saving cannot overwrite a restored identity', () async {
    final old = await Identity.generate();
    final move = IdentityMove(
      seed: old.seed,
      name: 'Bob',
      groups: [MovedGroup(groupId: 'a' * 64, groupKey: List.filled(32, 7))],
    );
    final roll = app.rerollIdentity();
    final restore = app.restoreIdentity(move);
    await expectLater(roll, completes);
    await restore;
    // A roll after the restore is refused: the phone has a group now.
    await expectLater(app.rerollIdentity(), throwsStateError);
    expect(app.me.publicKeyHex, old.publicKeyHex);
    expect(
      (await const IdentityStore().loadOrCreate()).publicKeyHex,
      old.publicKeyHex,
    );
  });

  test('a move code leaves join prompts out and fits a QR code', () async {
    for (var i = 0; i < 8; i++) {
      final g = await app.createGroup('Group $i', 'EUR');
      for (var j = 0; j < 12; j++) {
        g.handledJoinPrompts.add('${'b' * 64}@$j');
      }
      g.rememberPeer('192.168.1.${20 + i}:47321');
    }
    final move = app.identityMove();
    expect(move.groups, hasLength(8));
    expect(move.groups.every((g) => g.handledJoinPrompts.isEmpty), isTrue);
    final code = await sealMove(move, '');
    expect(fitsQrCode(code), isTrue, reason: '${code.length} characters');
    expect(fitsQrCode('x' * 5000), isFalse);
  });

  testWidgets('a code too long for a QR code points to copying', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: QrShowScreen(
          title: 'Move',
          data: 'x' * 5000,
          explanation: '',
          copyLabel: 'Copy code',
        ),
      ),
    );
    expect(find.textContaining('Use "Copy code"'), findsOneWidget);
  });

  test('moved and invited groups keep their relays until known', () async {
    final alice = await Identity.generate();
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
    final b = GroupReplica(
      groupId: a.groupId,
      groupKey: a.groupKey,
      bootstrapRelays: [relay],
    );
    expect(b.relays, [relay]);
    // The group's creation arrived, its relay setting not yet.
    await b.merge(a.events);
    expect(b.state.creator, alice.publicKeyHex);
    expect(b.relays, [relay]);

    await a.append(alice, EventType.groupSettings, {
      'nostrRelays': ['wss://nos.lol'],
    });
    await b.merge(a.events);
    expect(b.relays, ['wss://nos.lol']);

    // Turned off by the group: no fallback to the old relays.
    await a.append(alice, EventType.groupSettings, {'nostrRelays': []});
    await b.merge(a.events);
    expect(b.relays, isEmpty);

    // Without bootstrap relays a group just follows its settings.
    expect(a.relays, isEmpty);
  });
}
