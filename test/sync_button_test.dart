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
import 'package:teili/sync/lan_sync.dart';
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
    // Wi-Fi only, so it points to the sync codes.
    expect(
      find.text(
        "Couldn't reach anyone in the group. "
        'Check the connection, or use Sync with a code in the menu.',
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

  /// A second phone with the group, where Bob joined and added two bills.
  /// Counts how often a phone connects to it.
  Future<(LanSyncServer, int Function())> secondPhone() async {
    final other = GroupReplica.fromJson(g.toJson());
    final bob = await Identity.generate();
    final me = app.me.publicKeyHex;
    await other.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': me,
    }, minLamport: other.maxLamport + 1);
    for (final title in ['Pizza', 'Taxi']) {
      await other.append(bob, EventType.expenseAdded, {
        'expenseId': title,
        'title': title,
        'amount': 1000,
        'payer': bob.publicKeyHex,
        'participants': [me, bob.publicKeyHex]..sort(),
        'date': 1,
      });
    }
    final tag = await lanTagFor(g.groupKey);
    var connections = 0;
    final server = await LanSyncServer.start(
      lookup: (t) async {
        connections++;
        return t == tag ? other : null;
      },
    );
    g.rememberPeer('127.0.0.1:${server.port}');
    return (server, () => connections);
  }

  testWidgets('a second phone brings three new changes', (t) async {
    final (server, _) = (await t.runAsync(secondPhone))!;
    addTearDown(server.stop);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GroupScreen(app: app, groupId: g.groupId),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Sync now'));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.runAsync(() async {
      for (var i = 0; i < 300; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump();
        if (find.byType(SnackBar).evaluate().isNotEmpty) break;
      }
    });
    await t.pump();
    // Bob's join and his two bills.
    expect(find.text('Synced. 3 new'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.sync), findsOneWidget);
    expect(g.state.expenses, hasLength(2));
  });

  test('phones are asked at once, and the button stops waiting', () async {
    final (server, _) = await secondPhone();
    addTearDown(server.stop);
    // A phone that takes the call and never answers, asked first.
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    silent.listen(held.add);
    g.rememberPeer('127.0.0.1:${silent.port}');
    expect(g.peerAddresses.first, '127.0.0.1:${silent.port}');
    final watch = Stopwatch()..start();
    // The other phone answers while the silent one still holds on.
    expect(await app.syncNow(g, wait: const Duration(seconds: 2)), 3);
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    for (final s in held) {
      s.destroy();
    }
    await silent.close();
  });

  test('without any answer the button gives up after the wait', () async {
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    silent.listen(held.add);
    g.rememberPeer('127.0.0.1:${silent.port}');
    final watch = Stopwatch()..start();
    expect(
      await app.syncNow(g, wait: const Duration(milliseconds: 300)),
      isNull,
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    for (final s in held) {
      s.destroy();
    }
    await silent.close();
  });

  test('the button joins a sync that is already running', () async {
    final (server, connections) = await secondPhone();
    addTearDown(server.stop);
    app.backgroundSync = true;
    final background = app.syncGroupInBackground(g);
    final now = await app.syncNow(g);
    await background;
    // One round, so the other phone was asked once.
    expect(connections(), 1);
    expect(now, 3);
  });
}
