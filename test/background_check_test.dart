import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/background/background_check.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';
import 'package:tabkin/storage/group_store.dart';
import 'package:tabkin/storage/settings_store.dart';
import 'package:tabkin/sync/nostr_sync.dart';

import 'nostr_sync_test.dart' show FakeRelay;

const testRelay = 'wss://relay.test';

void main() {
  late FakeRelay relay;
  late Identity alice, bob;
  late Directory dir;
  late NostrSync nostr;

  setUp(() async {
    relay = FakeRelay();
    await relay.start();
    alice = await Identity.generate();
    bob = await Identity.generate();
    dir = await Directory.systemTemp.createTemp('tabkin-bg');
    // Groups only accept wss:// relays, so route the test relay's name to
    // the local fake one.
    nostr = NostrSync(
      timeout: const Duration(seconds: 3),
      connect: (_) => WebSocket.connect(relay.url),
    );
  });
  tearDown(() async {
    await relay.stop();
    await dir.delete(recursive: true);
  });

  /// Alice's phone (stored in [dir]) and Bob's, both in a relay group.
  Future<(GroupReplica, GroupReplica)> twoPhones() async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
    await a.append(alice, EventType.groupSettings, {
      'nostrRelays': [testRelay],
    });
    final b = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    await b.merge(a.events);
    await b.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: a.maxLamport + 1);
    await a.merge(b.events);
    await GroupStore(dir).save(a);
    return (a, b);
  }

  test('notifies about bills others added, once, and saves nothing', () async {
    final (a, b) = await twoPhones();
    final settings = SettingsStore(dir);
    await settings.setNotifications(true, alice.publicKeyHex);

    await b.append(bob, EventType.expenseAdded, {
      'expenseId': 'dinner',
      'title': 'Dinner',
      'amount': 4500,
      'payer': bob.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex]..sort(),
      'date': 1,
    });
    await nostr.sync(b, [testRelay]);

    final shown = <String>[];
    Future<void> run() => BackgroundCheck.run(
      groups: GroupStore(dir),
      settings: settings,
      nostr: nostr,
      notify: (id, title, body) async => shown.add('$title: $body'),
    );
    await run();
    expect(shown, ['Lisbon: Bob added Dinner (45.00 EUR)']);

    // The same change is not announced again.
    await run();
    expect(shown.length, 1);

    // The stored group is untouched; the app merges on its next sync.
    final stored = (await GroupStore(dir).loadAll()).single;
    expect(stored.events.length, a.events.length);
  });

  test(
    'stays quiet when notifications are off or the group is WLAN only',
    () async {
      final (a, b) = await twoPhones();
      final settings = SettingsStore(dir);
      await b.append(bob, EventType.expenseAdded, {
        'expenseId': 'taxi',
        'title': 'Taxi',
        'amount': 1200,
        'payer': bob.publicKeyHex,
        'participants': [bob.publicKeyHex],
        'date': 1,
      });
      await nostr.sync(b, [testRelay]);
      final shown = <String>[];
      Future<void> run() => BackgroundCheck.run(
        groups: GroupStore(dir),
        settings: settings,
        nostr: nostr,
        notify: (id, title, body) async => shown.add(body),
      );

      await run(); // Notifications never turned on.
      expect(shown, isEmpty);

      await settings.setNotifications(true, alice.publicKeyHex);
      await a.append(alice, EventType.groupSettings, {'nostrRelays': []});
      await GroupStore(dir).save(a);
      await run(); // Group switched to WLAN Only.
      expect(shown, isEmpty);
    },
  );

  test('own changes are not announced', () async {
    final (a, _) = await twoPhones();
    final settings = SettingsStore(dir);
    await settings.setNotifications(true, alice.publicKeyHex);
    // Alice added a bill on another install of hers that reached the relay
    // but not this phone's storage yet.
    final other = GroupReplica.fromJson(a.toJson());
    await other.append(alice, EventType.expenseAdded, {
      'expenseId': 'museum',
      'title': 'Museum',
      'amount': 2000,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex],
      'date': 1,
    });
    await nostr.sync(other, [testRelay]);
    final shown = <String>[];
    await BackgroundCheck.run(
      groups: GroupStore(dir),
      settings: settings,
      nostr: nostr,
      notify: (id, title, body) async => shown.add(body),
    );
    expect(shown, isEmpty);
  });

  test('a change to an announced bill is announced too', () async {
    final (_, b) = await twoPhones();
    final settings = SettingsStore(dir);
    await settings.setNotifications(true, alice.publicKeyHex);
    final shown = <String>[];
    Future<void> run() => BackgroundCheck.run(
      groups: GroupStore(dir),
      settings: settings,
      nostr: nostr,
      notify: (id, title, body) async => shown.add(body),
    );
    await b.append(bob, EventType.expenseAdded, {
      'expenseId': 'taxi',
      'title': 'Taxi',
      'amount': 1200,
      'payer': bob.publicKeyHex,
      'participants': [bob.publicKeyHex],
      'date': 1,
    });
    await nostr.sync(b, [testRelay]);
    await run();
    // Alice's phone still has not stored the bill, only announced it.
    await b.append(bob, EventType.expenseEdited, {
      'expenseId': 'taxi',
      'amount': 1500,
    });
    await nostr.sync(b, [testRelay]);
    await run();
    expect(shown.last, 'Bob changed a bill');
    await run();
    expect(shown.where((l) => l == 'Bob changed a bill'), hasLength(1));
  });
}
