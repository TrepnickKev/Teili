import 'dart:convert';
import 'dart:io';

import 'package:bip340/bip340.dart' as schnorr;
import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/invite.dart';
import 'package:teili/sync/nostr_sync.dart';

/// Minimal in-process Nostr relay: stores events, answers REQ by kind and
/// #t tag, checks ids and signatures like a real relay would.
class FakeRelay {
  final List<Map<String, Object?>> stored = [];

  /// Most entries the relay returns per request, like real relays do.
  int? cap;

  /// False to never confirm published entries with OK.
  bool sendOk = true;

  /// Entries with more content than this are refused, like a relay with a
  /// lower size limit.
  int? maxContent;

  /// Requests for these tags get no answer at all.
  final Set<String> silentTags = {};
  late final HttpServer _server;

  String get url => 'ws://127.0.0.1:${_server.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.transform(WebSocketTransformer()).listen((ws) {
      ws.listen((raw) async {
        final m = jsonDecode(raw as String) as List;
        if (m[0] == 'EVENT') {
          final ev = Map<String, Object?>.from(m[1] as Map);
          final tags = [
            for (final t in ev['tags'] as List) List<String>.from(t as List),
          ];
          final id = await nostrEventId(
            ev['pubkey'] as String,
            ev['created_at'] as int,
            ev['kind'] as int,
            tags,
            ev['content'] as String,
          );
          final ok =
              id == ev['id'] &&
              schnorr.verify(ev['pubkey'] as String, id, ev['sig'] as String) &&
              (maxContent == null ||
                  (ev['content'] as String).length <= maxContent!);
          if (ok) stored.add(ev);
          if (sendOk) {
            ws.add(jsonEncode(['OK', ev['id'], ok, ok ? '' : 'invalid']));
          }
        } else if (m[0] == 'REQ') {
          final filter = m[2] as Map;
          final topics = (filter['#t'] as List).cast<String>();
          if (topics.any(silentTags.contains)) return;
          final until = filter['until'] as int?;
          var limit = filter['limit'] as int? ?? 1 << 30;
          if (cap != null && cap! < limit) limit = cap!;
          final matching =
              stored.where((ev) {
                final t = (ev['tags'] as List)
                    .map((x) => x as List)
                    .where((x) => x[0] == 't')
                    .map((x) => x[1]);
                return t.any(topics.contains) &&
                    (until == null || (ev['created_at'] as int) <= until);
              }).toList()..sort(
                (a, b) =>
                    (b['created_at'] as int).compareTo(a['created_at'] as int),
              );
          for (final ev in matching.take(limit)) {
            ws.add(jsonEncode(['EVENT', m[1], ev]));
          }
          ws.add(jsonEncode(['EOSE', m[1]]));
        }
      });
    });
  }

  Future<void> stop() => _server.close(force: true);
}

void main() {
  late FakeRelay relay;
  late Identity alice, bob;

  setUp(() async {
    relay = FakeRelay();
    await relay.start();
    alice = await Identity.generate();
    bob = await Identity.generate();
  });
  tearDown(() => relay.stop());

  test(
    'remote members converge through a relay that cannot read anything',
    () async {
      final nostr = NostrSync(timeout: const Duration(seconds: 3));
      final a = await GroupReplica.found(
        creator: alice,
        name: 'Lisbon',
        creatorName: 'Alice',
      );
      await a.append(alice, EventType.groupSettings, {
        'nostrRelays': [relay.url.replaceFirst('ws://', 'wss://')],
      });
      // Alice publishes; Bob joins from an invite while far away.
      final first = await nostr.sync(a, [relay.url]);
      expect(first.sent, 2);

      final b = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
      await b.append(bob, EventType.memberJoined, {
        'name': 'Bob',
        'invitedBy': alice.publicKeyHex,
      }, minLamport: a.maxLamport + 1);
      await b.append(bob, EventType.expenseAdded, {
        'expenseId': 'x',
        'title': 'Dinner',
        'amount': 5000,
        'payer': bob.publicKeyHex,
        'participants': [alice.publicKeyHex, bob.publicKeyHex],
        'date': 1,
      }, minLamport: a.maxLamport + 2);
      final r = await nostr.sync(b, [relay.url]);
      expect(r.received, 2);
      expect(r.sent, 2);
      expect(b.state.name, 'Lisbon');

      await nostr.sync(a, [relay.url]);
      expect(a.state.balances, b.state.balances);
      expect(a.state.balances[alice.publicKeyHex], -2500);

      // Nothing on the relay reveals the group id, names or amounts.
      final dump = jsonEncode(relay.stored);
      expect(dump.contains(a.groupId), isFalse);
      expect(dump.contains('Lisbon'), isFalse);
      expect(dump.contains(alice.publicKeyHex), isFalse);
      // Every stored entry carries an expiry.
      expect(
        relay.stored.every(
          (e) => (e['tags'] as List).any((t) => (t as List)[0] == 'expiration'),
        ),
        isTrue,
      );

      // A second round publishes nothing new.
      expect((await nostr.sync(a, [relay.url])).sent, 0);
    },
  );

  test('unreachable relays fail cleanly', () async {
    final nostr = NostrSync(timeout: const Duration(seconds: 1));
    final a = await GroupReplica.found(
      creator: alice,
      name: 'X',
      creatorName: 'Alice',
    );
    expect(() => nostr.sync(a, ['ws://127.0.0.1:1']), throwsA(anything));
  });

  test('invites carry the relays so remote invitees can fetch history', () {
    final inv = Invite(
      groupId: 'g',
      groupName: 'n',
      groupKey: List.filled(32, 1),
      inviter: 'i',
      lamport: 3,
      relays: const ['wss://nos.lol', 'http://not-a-relay'],
    );
    expect(Invite.tryDecode(inv.encode())!.relays, ['wss://nos.lol']);
  });

  test('fetches every page from a relay that caps its answers', () async {
    final nostr = NostrSync(timeout: const Duration(seconds: 3));
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Big',
      creatorName: 'Alice',
    );
    for (var i = 0; i < 250; i++) {
      await a.append(alice, EventType.groupRenamed, {'name': 'Big $i'});
    }
    await nostr.sync(a, [relay.url]);
    expect(relay.stored.length, 251);
    // Spread the entries over time, oldest first, as real use would.
    for (var i = 0; i < relay.stored.length; i++) {
      relay.stored[i]['created_at'] = 1000000 + i ~/ 2;
    }
    relay.cap = 100;
    final b = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    final r = await nostr.sync(b, [relay.url]);
    expect(r.received, 251);
    expect(r.sent, 0);
    expect(b.state.name, 'Big 249');
  });

  test('a relay that never confirms still delivers what it sent', () async {
    final nostr = NostrSync(timeout: const Duration(milliseconds: 500));
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Quiet',
      creatorName: 'Alice',
    );
    await nostr.sync(a, [relay.url]);
    relay.sendOk = false;
    final b = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    await b.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    });
    final r = await nostr.sync(b, [relay.url]);
    expect(r.received, 1);
    expect(r.sent, 0);
    expect(b.state.name, 'Quiet');
  });
}
