import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/invite.dart';
import 'package:teili/sync/frame_channel.dart';
import 'package:teili/sync/lan_sync.dart';
import 'package:teili/sync/sync_session.dart';

Future<GroupReplica> joinFromInvite(
  Identity me,
  String name,
  Invite inv,
) async {
  final r = GroupReplica(groupId: inv.groupId, groupKey: inv.groupKey);
  await r.append(me, EventType.memberJoined, {
    'name': name,
    'invitedBy': inv.inviter,
  }, minLamport: inv.lamport + 1);
  return r;
}

Invite inviteFrom(GroupReplica r, Identity inviter) => Invite(
  groupId: r.groupId,
  groupName: r.state.name,
  groupKey: r.groupKey,
  inviter: inviter.publicKeyHex,
  lamport: r.maxLamport,
);

Future<SyncResult> syncInMemory(GroupReplica a, GroupReplica b) async {
  final (ca, cb) = memoryChannelPair();
  final results = await Future.wait([
    SyncSession(ca, a).run(),
    SyncSession(cb, b).run(),
  ]);
  return results.first;
}

void main() {
  late Identity alice, bob, carol;
  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    carol = await Identity.generate();
  });

  test('invite round-trips through its QR text', () async {
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
    final inv = inviteFrom(g, alice);
    final decoded = Invite.tryDecode(
      Invite(
        groupId: inv.groupId,
        groupName: inv.groupName,
        groupKey: inv.groupKey,
        inviter: inv.inviter,
        lamport: inv.lamport,
        address: '192.168.1.5:4040',
      ).encode(),
    )!;
    expect(decoded.groupId, g.groupId);
    expect(decoded.groupKey, g.groupKey);
    expect(decoded.address, '192.168.1.5:4040');
    expect(Invite.tryDecode('https://example.com'), isNull);
  });

  test('join, add bills offline on both phones, sync, and converge', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));

    // Bob's join is not valid on his phone until he has the history.
    expect(b.state.members, isEmpty);
    await syncInMemory(a, b);
    expect(
      a.state.members.keys,
      unorderedEquals([alice.publicKeyHex, bob.publicKeyHex]),
    );
    expect(b.state.name, 'Lisbon');

    // Both add a bill while apart.
    await a.append(alice, EventType.expenseAdded, {
      'expenseId': 'x1',
      'title': 'Dinner',
      'amount': 6000,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex],
      'date': 1,
    });
    await b.append(bob, EventType.expenseAdded, {
      'expenseId': 'x2',
      'title': 'Taxi',
      'amount': 2000,
      'payer': bob.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex],
      'date': 2,
    });

    final r = await syncInMemory(a, b);
    expect(r.sent, 1);
    expect(r.received, 1);
    expect(a.state.balances, b.state.balances);
    expect(a.state.balances[alice.publicKeyHex], 2000);
    expect(a.state.balances[bob.publicKeyHex], -2000);

    // A second sync has nothing to do.
    final again = await syncInMemory(a, b);
    expect((again.sent, again.received), (0, 0));
  });

  test('history reaches a third member through any other member', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Flat',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await syncInMemory(a, b);
    await b.append(bob, EventType.expenseAdded, {
      'expenseId': 'x',
      'title': 'Groceries',
      'amount': 3000,
      'payer': bob.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex],
      'date': 1,
    });
    // Bob invites Carol; Carol only ever meets Bob.
    final c = await joinFromInvite(carol, 'Carol', inviteFrom(b, bob));
    await syncInMemory(b, c);
    await syncInMemory(a, b);
    expect(a.state.members.length, 3);
    expect(c.state.expenses.single.title, 'Groceries');
    expect(a.state.balances, c.state.balances);
  });

  test('concurrent edits resolve the same way on every phone', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await syncInMemory(a, b);
    await a.append(alice, EventType.expenseAdded, {
      'expenseId': 'x',
      'title': 'Hotel',
      'amount': 10000,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex],
      'date': 1,
    });
    await syncInMemory(a, b);
    await a.append(alice, EventType.expenseEdited, {
      'expenseId': 'x',
      'amount': 12000,
    });
    await b.append(bob, EventType.expenseEdited, {
      'expenseId': 'x',
      'title': 'Hotel (2 nights)',
    });
    await syncInMemory(a, b);
    final ea = a.state.expenses.single;
    final eb = b.state.expenses.single;
    expect((ea.title, ea.amount), (eb.title, eb.amount));
  });

  test('forged or tampered events are rejected', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    final e = a.events.single;
    final forged = GroupEvent(
      id: e.id,
      groupId: e.groupId,
      author: e.author,
      seq: 2,
      lamport: 5,
      timestamp: e.timestamp,
      type: e.type,
      body: {...e.body, 'name': 'Hacked'},
      signature: e.signature,
    );
    final other = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    expect(await other.merge([forged]), 0);
    expect(await other.merge([e]), 1);
  });

  test('outsiders cannot add bills even with a valid signature', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    final outsider = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    await outsider.merge(a.events);
    await outsider.append(carol, EventType.expenseAdded, {
      'expenseId': 'x',
      'title': 'Sneaky',
      'amount': 100,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex],
      'date': 1,
    });
    await a.merge(outsider.events);
    expect(a.state.expenses, isEmpty);
  });

  test('a peer with the wrong key learns nothing and gets nothing', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    final wrong = GroupReplica(
      groupId: a.groupId,
      groupKey: List.filled(32, 7),
    );
    final (ca, cb) = memoryChannelPair();
    final results = await Future.wait([
      SyncSession(ca, a).run().then<Object>((r) => r, onError: (Object e) => e),
      SyncSession(
        cb,
        wrong,
      ).run().then<Object>((r) => r, onError: (Object e) => e),
    ]);
    expect(results, everyElement(isA<SyncException>()));
    expect(wrong.events, isEmpty);
  });

  test('two replicas sync over a real TCP socket', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'LAN',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    final aTag = await lanTagFor(a.groupKey);
    expect(aTag, isNot(contains(a.groupId)));
    SyncResult? serverResult;
    final server = await LanSyncServer.start(
      lookup: (tag) async => tag == aTag ? a : null,
      onSynced: (_, r, _) => serverResult = r,
    );
    addTearDown(server.stop);
    final r = await lanSync('127.0.0.1', server.port, b);
    expect(r.received, 1);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(serverResult?.received, 1);
    expect(a.state.members.length, 2);
    expect(b.state.members.length, 2);
  });

  test('the listener learns where a connecting peer listens', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'LAN',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    String? learned;
    final server = await LanSyncServer.start(
      lookup: (id) async => a,
      onSynced: (_, _, peer) => learned = peer,
    );
    addTearDown(server.stop);
    await lanSync('127.0.0.1', server.port, b, listenPort: 47999);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(learned, '127.0.0.1:47999');
  });

  test('peer address book keeps the most recent addresses first', () {
    final r = GroupReplica(groupId: 'g', groupKey: List.filled(32, 0));
    expect(r.rememberPeer('a:1'), isTrue);
    expect(r.rememberPeer('a:1'), isFalse);
    r.rememberPeer('b:2');
    r.rememberPeer('a:1');
    expect(r.peerAddresses, ['a:1', 'b:2']);
    for (var i = 0; i < 20; i++) {
      r.rememberPeer('h$i:1');
    }
    expect(r.peerAddresses.length, GroupReplica.maxPeerAddresses);
    expect(GroupReplica.fromJson(r.toJson()).peerAddresses, r.peerAddresses);
  });

  test('quick appends in a row get their own sequence numbers', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Fast',
      creatorName: 'Alice',
    );
    await Future.wait([
      for (var i = 0; i < 5; i++)
        a.append(alice, EventType.groupRenamed, {'name': 'Fast $i'}),
    ]);
    expect(a.events.length, 6);
    expect(a.versionVector[alice.publicKeyHex], 6);
  });

  test(
    'rejoining after deleting the group keeps both entries of a number',
    () async {
      final a = await GroupReplica.found(
        creator: alice,
        name: 'Again',
        creatorName: 'Alice',
      );
      final oldB = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
      await oldB.merge(a.events);
      await oldB.append(bob, EventType.expenseAdded, {
        'expenseId': 'old',
        'title': 'Taxi',
        'amount': 1000,
        'payer': bob.publicKeyHex,
        'participants': [alice.publicKeyHex, bob.publicKeyHex],
        'date': 1,
      });
      await a.merge(oldB.events);

      // Bob deletes the group, joins again while Alice is away and adds a
      // bill: his fresh copy counts from 1 again.
      final newB = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
      await newB.merge(a.events.where((e) => e.author == alice.publicKeyHex));
      await newB.append(bob, EventType.expenseAdded, {
        'expenseId': 'new',
        'title': 'Lunch',
        'amount': 3000,
        'payer': bob.publicKeyHex,
        'participants': [alice.publicKeyHex, bob.publicKeyHex],
        'date': 2,
      });

      // Fetching everything (as from a relay) brings the old entries with
      // the same numbers. Both are kept on every phone.
      await newB.merge(a.events);
      await syncInMemory(a, newB);
      expect(a.events.length, newB.events.length);
      expect(a.state.expenses.map((e) => e.title).toSet(), {'Taxi', 'Lunch'});
      expect(a.state.balances, newB.state.balances);
      expect(a.state.balances[bob.publicKeyHex], 2000);
    },
  );

  test('the Wi-Fi address wins over mobile data', () {
    expect(
      addressScore('wlan0', '192.168.1.20'),
      greaterThan(addressScore('rmnet_data0', '100.64.3.7')),
    );
    expect(
      addressScore('eth0', '10.0.2.15'),
      greaterThan(addressScore('ccmni1', '10.150.2.3')),
    );
  });
}
