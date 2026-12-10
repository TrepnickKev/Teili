import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/background/background_check.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';
import 'package:tabkin/core/identity_move.dart';
import 'package:tabkin/storage/group_store.dart';
import 'package:tabkin/storage/settings_store.dart';
import 'package:tabkin/sync/nostr_sync.dart';

import 'nostr_sync_test.dart' show FakeRelay;

const testRelay = 'wss://relay.test';

/// Few rounds, so the tests stay fast. Real codes use [defaultMoveRounds].
const rounds = 1000;

void main() {
  late FakeRelay relay;
  late NostrSync nostr;
  late Identity alice, bob;

  setUp(() async {
    relay = FakeRelay();
    await relay.start();
    nostr = NostrSync(
      timeout: const Duration(seconds: 3),
      connect: (_) => WebSocket.connect(relay.url),
    );
    alice = await Identity.generate();
    bob = await Identity.generate();
  });
  tearDown(() => relay.stop());

  test('a move code carries identity, name and groups', () async {
    final move = IdentityMove(
      seed: bob.seed,
      name: 'Bob',
      groups: [
        MovedGroup(
          groupId: 'g1',
          groupKey: List.generate(32, (i) => i),
          relays: [testRelay],
          peerAddresses: ['192.168.1.20:47321'],
          handledJoinPrompts: ['carol'],
        ),
      ],
    );
    final code = await sealMove(move, 'correct horse', rounds: rounds);
    expect(looksLikeMoveCode(code), isTrue);
    expect(code, isNot(contains('Bob')));

    final back = await openMove(code, 'correct horse');
    expect(back.name, 'Bob');
    expect((await Identity.fromSeed(back.seed)).publicKeyHex, bob.publicKeyHex);
    final g = back.groups.single;
    expect(g.groupId, 'g1');
    expect(g.groupKey, List.generate(32, (i) => i));
    expect(g.relays, [testRelay]);
    expect(g.peerAddresses, ['192.168.1.20:47321']);
    expect(g.handledJoinPrompts, ['carol']);
  });

  test('a code without passphrase opens without asking for one', () async {
    final move = IdentityMove(
      seed: bob.seed,
      name: 'Bob',
      groups: [
        MovedGroup(
          groupId: 'g1',
          groupKey: List.generate(32, (i) => i),
          relays: [testRelay],
        ),
      ],
    );
    final code = await sealMove(move, '');
    expect(looksLikeMoveCode(code), isTrue);
    expect(moveNeedsPassphrase(code), isFalse);
    expect(code, isNot(contains('Bob')));

    final back = await openMove(code);
    expect(back.name, 'Bob');
    expect((await Identity.fromSeed(back.seed)).publicKeyHex, bob.publicKeyHex);
    expect(back.groups.single.groupKey, List.generate(32, (i) => i));
    // Whatever is typed does not matter for such a code.
    expect((await openMove(code, 'anything')).name, 'Bob');

    final sealed = await sealMove(move, 'correct horse', rounds: rounds);
    expect(moveNeedsPassphrase(sealed), isTrue);
    await expectLater(openMove(sealed), throwsA(isA<MoveCodeException>()));

    final damaged =
        code.substring(0, code.length - 5) +
        (code.endsWith('A') ? 'BBBBB' : 'AAAAA');
    await expectLater(openMove(damaged), throwsA(isA<MoveCodeException>()));
  });

  test('a wrong passphrase or a damaged code fails cleanly', () async {
    final code = await sealMove(
      IdentityMove(seed: bob.seed, name: 'Bob', groups: []),
      'correct horse',
      rounds: rounds,
    );
    await expectLater(
      openMove(code, 'wrong horse'),
      throwsA(isA<MoveCodeException>()),
    );
    final damaged =
        code.substring(0, code.length - 5) +
        (code.endsWith('A') ? 'BBBBB' : 'AAAAA');
    await expectLater(
      openMove(damaged, 'correct horse'),
      throwsA(isA<MoveCodeException>()),
    );
    await expectLater(
      openMove('tabkin://invite?d=x', 'correct horse'),
      throwsA(isA<MoveCodeException>()),
    );
  });

  test('a moved member fills in from the relays and carries on', () async {
    // Old phones: Alice's group, Bob joined and added a bill.
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
    await a.append(alice, EventType.groupSettings, {
      'nostrRelays': [testRelay],
    });
    final oldB = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    await oldB.merge(a.events);
    await oldB.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: a.maxLamport + 1);
    await oldB.append(bob, EventType.expenseAdded, {
      'expenseId': 'taxi',
      'title': 'Taxi',
      'amount': 2000,
      'payer': bob.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex]..sort(),
      'date': 1,
    });
    await nostr.sync(oldB, [testRelay]);
    await nostr.sync(a, [testRelay]);

    // Bob moves: the code goes through, the new phone starts empty.
    final code = await sealMove(
      IdentityMove(
        seed: bob.seed,
        name: 'Bob',
        groups: [
          MovedGroup(
            groupId: oldB.groupId,
            groupKey: oldB.groupKey,
            relays: oldB.relays,
          ),
        ],
      ),
      'correct horse',
      rounds: rounds,
    );
    final move = await openMove(code, 'correct horse');
    final newBob = await Identity.fromSeed(move.seed);
    expect(newBob.publicKeyHex, bob.publicKeyHex);
    final m = move.groups.single;
    final b = GroupReplica.fromJson(
      GroupReplica(
        groupId: m.groupId,
        groupKey: m.groupKey,
        bootstrapRelays: m.relays,
      ).toJson(),
    );
    expect(b.events, isEmpty);
    // Without history the copy syncs with the relays it was moved with.
    expect(b.relays, [testRelay]);

    final r = await nostr.sync(b, b.relays);
    expect(r.received, a.events.length);
    expect(b.state.isActiveMember(newBob.publicKeyHex), isTrue);
    expect(b.state.balances[bob.publicKeyHex], 1000);

    // The next bill continues Bob's numbering, without a second join.
    final next = await b.append(newBob, EventType.expenseAdded, {
      'expenseId': 'lunch',
      'title': 'Lunch',
      'amount': 3000,
      'payer': bob.publicKeyHex,
      'participants': [alice.publicKeyHex, bob.publicKeyHex]..sort(),
      'date': 2,
    });
    expect(next.seq, 3);
    await nostr.sync(b, b.relays);
    await nostr.sync(a, a.relays);
    expect(
      a.events.where(
        (e) => e.author == bob.publicKeyHex && e.type == EventType.memberJoined,
      ),
      hasLength(1),
    );
    expect(a.state.balances, b.state.balances);
    expect(a.state.balances[bob.publicKeyHex], 2500);
  });

  test(
    'the background check leaves a moved, still empty group alone',
    () async {
      final dir = await Directory.systemTemp.createTemp('tabkin-move');
      addTearDown(() => dir.delete(recursive: true));
      final a = await GroupReplica.found(
        creator: alice,
        name: 'Lisbon',
        creatorName: 'Alice',
      );
      await a.append(alice, EventType.groupSettings, {
        'nostrRelays': [testRelay],
      });
      await nostr.sync(a, [testRelay]);
      await GroupStore(dir).save(
        GroupReplica(
          groupId: a.groupId,
          groupKey: a.groupKey,
          bootstrapRelays: [testRelay],
        ),
      );
      final settings = SettingsStore(dir);
      await settings.setNotifications(true, bob.publicKeyHex);
      final shown = <String>[];
      await BackgroundCheck.run(
        groups: GroupStore(dir),
        settings: settings,
        nostr: nostr,
        notify: (id, title, body) async => shown.add(body),
      );
      expect(shown, isEmpty);
    },
  );
}
