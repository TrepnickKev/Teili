import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/sync/frame_channel.dart';
import 'package:teili/sync/sync_session.dart';

import 'replica_test.dart' show inviteFrom, joinFromInvite;

/// Syncs two copies the way two phones do over Wi-Fi. A copy that keeps
/// only the first entry of a number also talks like version 0.6.1.
Future<(SyncResult, SyncResult)> sync(GroupReplica a, GroupReplica b) async {
  final (ca, cb) = memoryChannelPair();
  final r = await Future.wait([
    SyncSession(ca, a, asOldVersion: a.keepsFirstOnly).run(),
    SyncSession(cb, b, asOldVersion: b.keepsFirstOnly).run(),
  ]);
  return (r[0], r[1]);
}

/// A relay: holds whatever it is given and hands out all of it.
class Relay {
  final Map<String, GroupEvent> held = {};

  Future<void> sync(GroupReplica r) async {
    await r.merge(held.values.toList());
    for (final e in r.events) {
      held[e.id] = e;
    }
  }

  /// Drops entries, like a relay that keeps them only for a while.
  void drop(Random rnd, double share) =>
      held.removeWhere((_, _) => rnd.nextDouble() < share);
}

Set<String> ids(GroupReplica r) => {for (final e in r.events) e.id};

String summary(GroupReplica r) {
  final s = r.state;
  return jsonEncode({
    'name': s.name,
    'balances':
        (s.balances.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
            .map((e) => '${e.key.substring(0, 6)}=${e.value}')
            .toList(),
    'bills': [for (final e in s.expenses) '${e.id}:${e.title}:${e.amount}']
      ..sort(),
    'members': [for (final m in s.members.values) '${m.name}:${m.left}']
      ..sort(),
    'icon': s.pickedIcon,
    'color': s.pickedColor?.name,
  });
}

void main() {
  late Identity alice, bob, carol, dave;
  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    carol = await Identity.generate();
    dave = await Identity.generate();
  });

  Map<String, Object?> billBody(
    String id,
    String title,
    int amount,
    Identity payer,
    List<Identity> who,
  ) => {
    'expenseId': id,
    'title': title,
    'amount': amount,
    'payer': payer.publicKeyHex,
    'participants': [for (final p in who) p.publicKeyHex],
    'date': 1,
  };

  test('every phone keeps the same entries of a number', () async {
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Twins',
      creatorName: 'Alice',
    );
    // Six different entries of Alice, all with number 2.
    final twins = [
      for (var i = 0; i < 6; i++)
        await GroupEvent.create(
          author: alice,
          groupId: g.groupId,
          seq: 2,
          lamport: 2,
          type: EventType.expenseAdded,
          body: billBody('b$i', 'Bill $i', 100 * (i + 1), alice, [alice]),
        ),
    ];
    final kept = ([...twins]..sort((a, b) => a.id.compareTo(b.id)))
        .take(GroupReplica.maxPerNumber)
        .map((e) => e.id)
        .toSet();
    final rnd = Random(7);
    final copies = <GroupReplica>[];
    for (var round = 0; round < 5; round++) {
      final c = GroupReplica(groupId: g.groupId, groupKey: g.groupKey);
      await c.merge(g.events);
      for (final e in [...twins]..shuffle(rnd)) {
        await c.merge([e]);
      }
      copies.add(c);
    }
    for (final c in copies) {
      expect(ids(c).difference(ids(g)), kept);
      expect(c.state.expenses, hasLength(GroupReplica.maxPerNumber));
      expect(summary(c), summary(copies.first));
    }
    // Stored and read again, it keeps the same.
    final again = GroupReplica.fromJson(
      jsonDecode(jsonEncode(copies.first.toJson())) as Map<String, Object?>,
    );
    expect(ids(again), ids(copies.first));
  });

  test('over Wi-Fi only, a group joined again fills in', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Hut',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await sync(a, b);
    await b.append(
      bob,
      EventType.expenseAdded,
      billBody('wood', 'Wood', 4000, bob, [alice, bob]),
    );
    await sync(a, b);
    // Alice deletes the group and joins again from Bob's invite, while
    // Bob is away: her fresh copy counts from 1 again.
    final again = await joinFromInvite(alice, 'Alice', inviteFrom(b, bob));
    expect(again.state.members, isEmpty);
    await sync(again, b);
    expect(again.state.name, 'Hut');
    expect(again.state.isActiveMember(alice.publicKeyHex), isTrue);
    expect(again.state.expenses.single.title, 'Wood');
    expect(ids(again), ids(b));
    expect(summary(again), summary(b));
    // Nothing left to swap the next time.
    final (r1, r2) = await sync(again, b);
    expect(r1.received + r2.received, 0);
  });

  test('an old version syncs as before and gets nothing twice', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Mixed',
      creatorName: 'Alice',
    );
    final old = await joinFromInvite(dave, 'Dave', inviteFrom(a, alice))
      ..keepsFirstOnly = true;
    await sync(a, old);
    // Alice's second phone, restored from a copy, writes number 2 too.
    final a2 = GroupReplica.fromJson({...a.toBackupJson(), 'heldSince': 0});
    await a.append(
      alice,
      EventType.expenseAdded,
      billBody('x', 'From phone 1', 1000, alice, [alice, dave]),
    );
    await a2.append(
      alice,
      EventType.expenseAdded,
      billBody('y', 'From phone 2', 3000, alice, [alice, dave]),
    );
    await sync(a, old);
    await sync(a2, old);
    await sync(a, a2);
    expect(a.state.expenses, hasLength(2));
    expect(summary(a), summary(a2));
    // The old version keeps the one it got first and misses the other.
    expect(old.state.expenses.single.title, 'From phone 1');
    for (var i = 0; i < 3; i++) {
      final (r1, r2) = await sync(a, old);
      expect(r1.sent + r1.received + r2.sent + r2.received, 0);
    }
  });

  group('random orders', () {
    for (var seed = 1; seed <= 30; seed++) {
      test(
        'seed $seed',
        () => _randomRun(seed, alice, bob, carol, dave, billBody),
      );
    }
  });

  test('a few thousand entries sync quickly', () async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Big',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await sync(a, b);
    for (var i = 0; i < 1500; i++) {
      await a.append(
        alice,
        EventType.expenseAdded,
        billBody('a$i', 'A $i', 100, alice, [alice, bob]),
      );
      await b.append(
        bob,
        EventType.expenseAdded,
        billBody('b$i', 'B $i', 100, bob, [alice, bob]),
      );
    }
    // A copy restored from early on writes 50 entries with used numbers.
    final a2 = GroupReplica.fromJson({...a.toBackupJson(), 'heldSince': 0});
    for (var i = 0; i < 50; i++) {
      await a.append(
        alice,
        EventType.expenseAdded,
        billBody('c$i', 'C $i', 100, alice, [alice, bob]),
      );
      await a2.append(
        alice,
        EventType.expenseAdded,
        billBody('d$i', 'D $i', 100, alice, [alice, bob]),
      );
    }
    final watch = Stopwatch()..start();
    await sync(a, b);
    final first = watch.elapsedMilliseconds;
    watch.reset();
    await sync(a2, b);
    final twins = watch.elapsedMilliseconds;
    watch.reset();
    await sync(a, b);
    final quiet = watch.elapsedMilliseconds;
    watch.reset();
    final state = GroupState.fold(a.groupId, b.events);
    final fold = watch.elapsedMilliseconds;
    // ignore: avoid_print
    print(
      'entries ${b.events.length}: first sync ${first}ms, a restored copy with 50 twins '
      '${twins}ms, nothing new ${quiet}ms, fold ${fold}ms',
    );
    expect(state.expenses, hasLength(3100));
    expect(b.events.length, 3102);
    expect(quiet, lessThan(5000));
  }, timeout: const Timeout(Duration(minutes: 5)));
}

/// Phones of Alice (two of them, the second from an old backup that never
/// waits), Bob and Carol on this version and Dave on an old one write,
/// edit, delete and sync in a random order, over Wi-Fi and a relay that
/// drops entries. In the end every phone on this version shows the same.
Future<void> _randomRun(
  int seed,
  Identity alice,
  Identity bob,
  Identity carol,
  Identity dave,
  Map<String, Object?> Function(String, String, int, Identity, List<Identity>)
  billBody,
) async {
  final rnd = Random(seed);
  final relay = Relay();
  final a = await GroupReplica.found(
    creator: alice,
    name: 'Trip',
    creatorName: 'Alice',
  );
  final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
  final c = await joinFromInvite(carol, 'Carol', inviteFrom(a, alice));
  final d = await joinFromInvite(dave, 'Dave', inviteFrom(a, alice))
    ..keepsFirstOnly = true;
  for (final x in [b, c, d]) {
    await sync(a, x);
  }
  await sync(a, b);
  await sync(a, c);
  final people = {a: alice, b: bob, c: carol, d: dave};
  final everyone = [alice, bob, carol, dave];
  GroupReplica? a2;
  var bills = 0;

  for (var step = 0; step < 60; step++) {
    // Somewhere along the way Alice restores an old copy on a second phone
    // and writes with it right away, as after Change anyway.
    if (a2 == null && step == 10 + rnd.nextInt(20)) {
      a2 = GroupReplica.fromJson({
        ...(jsonDecode(jsonEncode(a.toBackupJson())) as Map<String, Object?>),
        'heldSince': 0,
      });
      people[a2] = alice;
    }
    final phones = people.keys.toList();
    final p = phones[rnd.nextInt(phones.length)];
    final who = people[p]!;
    final roll = rnd.nextInt(10);
    final existing = p.state.expenses.toList();
    if (roll < 3) {
      bills++;
      await p.append(
        who,
        EventType.expenseAdded,
        billBody(
          's$seed-$bills',
          'Bill $bills',
          100 + rnd.nextInt(900),
          who,
          everyone,
        ),
      );
    } else if (roll == 3 && existing.isNotEmpty) {
      final e = existing[rnd.nextInt(existing.length)];
      await p.append(who, EventType.expenseEdited, {
        ...billBody(e.id, '${e.title}*', 100 + rnd.nextInt(900), who, everyone),
      });
    } else if (roll == 4 && existing.isNotEmpty) {
      final e = existing[rnd.nextInt(existing.length)];
      await p.append(who, EventType.expenseDeleted, {'expenseId': e.id});
    } else if (roll == 5) {
      await p.append(who, EventType.memberRenamed, {'name': 'Name $step'});
    } else if (roll == 6) {
      await p.append(who, EventType.groupStyled, {
        'icon': ['hiking', 'sailing', 'pets'][rnd.nextInt(3)],
        'changed': ['icon'],
      });
    } else if (roll == 7) {
      await relay.sync(p);
    } else if (roll == 8) {
      relay.drop(rnd, 0.3);
    } else {
      final q = phones[rnd.nextInt(phones.length)];
      if (q != p) await sync(p, q);
    }
  }

  // Everyone meets: each phone on this version syncs with each other, also
  // through the relay, twice over.
  final current = people.keys.where((x) => !x.keepsFirstOnly).toList();
  for (var round = 0; round < 2; round++) {
    await relay.sync(d);
    for (final x in current) {
      await relay.sync(x);
      for (final y in current) {
        if (x != y) await sync(x, y);
      }
      await sync(x, d);
    }
  }
  for (final x in current) {
    expect(ids(x), ids(a), reason: 'seed $seed');
    expect(summary(x), summary(a), reason: 'seed $seed');
  }
  // The old version syncs without trouble and gets nothing again and again.
  final (r1, r2) = await sync(a, d);
  expect(r1.received + r2.received, 0, reason: 'seed $seed');
  expect(r1.sent + r2.sent, 0, reason: 'seed $seed');
}
