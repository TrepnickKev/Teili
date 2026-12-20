import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/invite.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/group_screen.dart';
import 'package:teili/ui/home_screen.dart';
import 'package:teili/ui/incoming_links.dart';
import 'package:teili/ui/join_progress.dart';

const channel = MethodChannel('teili/links');

/// A link arriving from Android while Teili runs.
Future<void> tapLink(String link) => TestDefaultBinaryMessengerBinding
    .instance
    .defaultBinaryMessenger
    .handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall('link', link)),
      (_) {},
    );

Invite inviteTo(GroupReplica r, Identity inviter, {String? address}) => Invite(
  groupId: r.groupId,
  groupName: r.state.name,
  groupKey: r.groupKey,
  inviter: inviter.publicKeyHex,
  lamport: r.maxLamport,
  address: address,
);

void main() {
  late Directory dir;
  late AppController app;
  late Identity alice;
  late GroupReplica lisbon;

  setUpAll(() async {
    alice = await Identity.generate();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    startIncomingLinks();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
    dir = await Directory.systemTemp.createTemp('teili-links');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    await app.setDisplayName('Mia');
    lisbon = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> pumpHome(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(app: app),
      ),
    );
    await t.pumpAndSettle();
  }

  /// Waits for the join started from the dialog to finish.
  Future<void> settleJoin(WidgetTester t) async {
    for (var i = 0; i < 300 && joinRunning; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump(const Duration(milliseconds: 10));
    }
    expect(joinRunning, isFalse);
    await t.pump(const Duration(seconds: 1));
  }

  int ownJoins(GroupReplica g) => g.events
      .where(
        (e) =>
            e.type == EventType.memberJoined && e.author == app.me.publicKeyHex,
      )
      .length;

  testWidgets('a tapped link asks before joining', (t) async {
    await pumpHome(t);
    await tapLink(inviteTo(lisbon, alice).webLink());
    await t.pumpAndSettle();
    expect(find.text('Join Lisbon?'), findsOneWidget);
    expect(app.group(lisbon.groupId), isNull);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(app.group(lisbon.groupId), isNull);

    await tapLink(inviteTo(lisbon, alice).webLink());
    await t.pumpAndSettle();
    await t.tap(find.text('Join'));
    await settleJoin(t);
    expect(ownJoins(app.group(lisbon.groupId)!), 1);
  });

  testWidgets('a link tapped twice joins once', (t) async {
    await pumpHome(t);
    final link = inviteTo(lisbon, alice).webLink();
    await tapLink(link);
    await t.pump();
    await tapLink(link);
    await t.pumpAndSettle();
    expect(find.text('Join Lisbon?'), findsOneWidget);
    expect(
      find.text(
        'Teili is still joining a group. Tap the link again once it is done.',
      ),
      findsOneWidget,
    );
    await t.tap(find.text('Join'));
    await settleJoin(t);
    expect(ownJoins(app.group(lisbon.groupId)!), 1);
    expect(find.text('Join Lisbon?'), findsNothing);
  });

  testWidgets('a link tapped on the welcome screen waits for home', (t) async {
    await tapLink(inviteTo(lisbon, alice).encode());
    await pumpHome(t);
    expect(find.text('Join Lisbon?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(joinRunning, isFalse);
  });

  testWidgets('a link of a group you are in opens it', (t) async {
    final g = (await t.runAsync(() => app.createGroup('Family', 'EUR')))!;
    await pumpHome(t);
    await tapLink(inviteTo(g, app.me).webLink());
    await t.pumpAndSettle();
    expect(find.text('Join Family?'), findsNothing);
    expect(find.byType(GroupScreen), findsOneWidget);
    expect(ownJoins(g), 0);
  });

  test('a new group is saved before syncing starts', () async {
    var savedFirst = false;
    await app.joinFromInvite(
      // Nothing listens there, so the sync fails.
      inviteTo(lisbon, alice, address: '127.0.0.1:9'),
      onStep: (step) async {
        savedFirst =
            app.group(lisbon.groupId) != null &&
            ownJoins(app.group(lisbon.groupId)!) == 1;
      },
    );
    expect(savedFirst, isTrue);
    final stored = await GroupStore(dir).loadAll();
    expect(stored.map((g) => g.groupId), contains(lisbon.groupId));
    expect(ownJoins(app.group(lisbon.groupId)!), 1);
    app.dispose();
  });

  testWidgets('the progress dialog closes only itself', (t) async {
    await pumpHome(t);
    final ctx = t.element(find.byType(HomeScreen));
    final done = Future<int>.delayed(const Duration(seconds: 1), () => 1);
    final run = runWithJoinProgress(ctx, 'Lisbon', (_) => done, slowText: '');
    await t.pump();
    Navigator.of(ctx)
        .push(MaterialPageRoute<void>(builder: (_) => const Text('On top')));
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect((await run).$2, isTrue);
    expect(find.text('On top'), findsOneWidget);
    expect(find.text('Joining Lisbon'), findsNothing);
  });
}
