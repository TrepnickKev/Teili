import 'package:flutter_test/flutter_test.dart';
import 'package:teili/background/news.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/invite.dart';
import 'package:teili/l10n/app_localizations_en.dart';
import 'package:teili/state/app_controller.dart'
    show HandoverOutcome, handoverOutcome;

import 'replica_test.dart' show inviteFrom, joinFromInvite, syncInMemory;

const kid = 'managed-0123456789abcdef0123456789abcdef';

final en = AppLocalizationsEn();

void main() {
  late Identity alice, bob, carol, liam;
  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    carol = await Identity.generate();
    liam = await Identity.generate();
  });

  /// Alice's group with Bob in it and Liam added by Alice as a managed
  /// member. Returns Alice's and Bob's copies, synced.
  Future<(GroupReplica, GroupReplica)> family() async {
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Family',
      creatorName: 'Alice',
    );
    final b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await syncInMemory(a, b);
    await a.append(alice, EventType.memberManaged, {
      'memberId': kid,
      'name': 'Liam',
    });
    await syncInMemory(a, b);
    return (a, b);
  }

  Future<void> bill(
    GroupReplica g,
    Identity by,
    String id,
    int amount,
    String payer,
    List<String> participants, {
    Map<String, int>? percentages,
  }) => g.append(by, EventType.expenseAdded, {
    'expenseId': id,
    'title': id,
    'amount': amount,
    'payer': payer,
    'participants': participants,
    'percentages': ?percentages,
    'date': 0,
  });

  test('a managed member joins splits and balances like anyone', () async {
    final (a, b) = await family();
    final liamMember = a.state.members[kid]!;
    expect(liamMember.managed, isTrue);
    expect(liamMember.guardians, {alice.publicKeyHex});
    expect(isManagedMemberId(kid), isTrue);
    expect(isManagedMemberId(alice.publicKeyHex), isFalse);

    await bill(b, bob, 'ice', 900, kid, [
      alice.publicKeyHex,
      bob.publicKeyHex,
      kid,
    ]);
    await syncInMemory(a, b);
    expect(a.state.balances[kid], 600);
    expect(b.state.balances[kid], 600);
    expect(a.state.balances[alice.publicKeyHex], -300);
  });

  test('ids that are not managed ids or are taken are refused', () async {
    final (a, _) = await family();
    await a.append(alice, EventType.memberManaged, {
      'memberId': 'managed-xyz',
      'name': 'Bad',
    });
    await a.append(alice, EventType.memberManaged, {
      'memberId': kid,
      'name': 'Liam again',
    });
    await a.append(alice, EventType.memberManaged, {
      'memberId': bob.publicKeyHex,
      'name': 'Bob as a kid',
    });
    expect(a.state.ignored, hasLength(3));
    expect(a.state.members[kid]!.name, 'Liam');
    expect(a.state.members[bob.publicKeyHex]!.managed, isFalse);
  });

  test('several guardians, and the last one cannot step down', () async {
    final (a, b) = await family();
    await a.append(alice, EventType.guardianAdded, {
      'memberId': kid,
      'guardian': bob.publicKeyHex,
    });
    await syncInMemory(a, b);
    expect(b.state.members[kid]!.guardians, {
      alice.publicKeyHex,
      bob.publicKeyHex,
    });

    // Bob, now a guardian, renames Liam.
    await b.append(bob, EventType.managedRenamed, {
      'memberId': kid,
      'name': 'Liam M.',
    });
    // Alice steps down, then Bob tries to as well.
    await a.append(alice, EventType.guardianRemoved, {
      'memberId': kid,
      'guardian': alice.publicKeyHex,
    });
    await syncInMemory(a, b);
    await b.append(bob, EventType.guardianRemoved, {
      'memberId': kid,
      'guardian': bob.publicKeyHex,
    });
    await syncInMemory(a, b);
    for (final s in [a.state, b.state]) {
      expect(s.members[kid]!.name, 'Liam M.');
      expect(s.members[kid]!.guardians, {bob.publicKeyHex});
      expect(s.isGuardian(kid, bob.publicKeyHex), isTrue);
      expect(s.isGuardian(kid, alice.publicKeyHex), isFalse);
    }
  });

  test('two guardians stepping down at once leave exactly one', () async {
    final (a, b) = await family();
    await a.append(alice, EventType.guardianAdded, {
      'memberId': kid,
      'guardian': bob.publicKeyHex,
    });
    await syncInMemory(a, b);
    // Both step down before they sync again.
    await a.append(alice, EventType.guardianRemoved, {
      'memberId': kid,
      'guardian': alice.publicKeyHex,
    });
    await b.append(bob, EventType.guardianRemoved, {
      'memberId': kid,
      'guardian': bob.publicKeyHex,
    });
    await syncInMemory(a, b);
    expect(a.state.members[kid]!.guardians, hasLength(1));
    expect(a.state.members[kid]!.guardians, b.state.members[kid]!.guardians);
  });

  group('removing another guardian', () {
    /// Alice and Bob both manage Liam, and Liam has a 30.00 bill paid by
    /// Bob for Bob and Liam.
    Future<(GroupReplica, GroupReplica)> twoGuardians() async {
      final (a, b) = await family();
      await a.append(alice, EventType.guardianAdded, {
        'memberId': kid,
        'guardian': bob.publicKeyHex,
      });
      await syncInMemory(a, b);
      await bill(b, bob, 'zoo', 3000, bob.publicKeyHex, [
        bob.publicKeyHex,
        kid,
      ]);
      await syncInMemory(a, b);
      return (a, b);
    }

    Future<void> remove(GroupReplica g, Identity by, Identity who) => g.append(
      by,
      EventType.guardianRemoved,
      {'memberId': kid, 'guardian': who.publicKeyHex},
    );

    test('takes only the rights, and later changes are ignored', () async {
      final (a, b) = await twoGuardians();
      final before = Map.of(a.state.balances);
      await b.append(bob, EventType.handoverOffered, {
        'memberId': kid,
        'tokenHash': handoverTokenHash('bob-token'),
      });
      await syncInMemory(a, b);
      await remove(a, alice, bob);
      await syncInMemory(a, b);
      await b.append(bob, EventType.managedRenamed, {
        'memberId': kid,
        'name': 'Not Liam',
      });
      // Like any member, Bob can still add a bill with Liam in it.
      await bill(b, bob, 'ice', 600, bob.publicKeyHex, [bob.publicKeyHex, kid]);
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        final liam = s.members[kid]!;
        expect(liam.guardians, {alice.publicKeyHex});
        expect(liam.name, 'Liam');
        expect(liam.handoverHashes, isEmpty, reason: "Bob's code is gone");
        expect(s.isActiveMember(bob.publicKeyHex), isTrue);
        expect(s.expense('zoo'), isNotNull);
        expect(s.balances[kid], before[kid]! - 300);
      }
    });

    test('a member who is no guardian cannot remove one', () async {
      final (a, b) = await family();
      await remove(b, bob, alice);
      await syncInMemory(a, b);
      expect(a.state.members[kid]!.guardians, {alice.publicKeyHex});
      expect(a.state.ignored.last.type, EventType.guardianRemoved);
    });

    test('the last guardian cannot be removed', () async {
      final (a, b) = await twoGuardians();
      await remove(a, alice, bob);
      await syncInMemory(a, b);
      await remove(a, alice, alice);
      expect(a.state.members[kid]!.guardians, {alice.publicKeyHex});
    });

    test('three guardians removing each other in a ring leave one', () async {
      final (a, b) = await twoGuardians();
      final c = await joinFromInvite(carol, 'Carol', inviteFrom(a, alice));
      await syncInMemory(a, c);
      await a.append(alice, EventType.guardianAdded, {
        'memberId': kid,
        'guardian': carol.publicKeyHex,
      });
      await syncInMemory(a, b);
      await syncInMemory(a, c);
      // Alice removes Bob, Bob removes Carol and Carol removes Alice, all
      // before anyone syncs.
      await remove(a, alice, bob);
      await remove(b, bob, carol);
      await remove(c, carol, alice);
      await syncInMemory(a, b);
      await syncInMemory(a, c);
      await syncInMemory(a, b);
      final left = a.state.members[kid]!.guardians;
      expect(left, isNotEmpty);
      expect(left.where(a.state.isActiveMember), isNotEmpty);
      expect(b.state.members[kid]!.guardians, left);
      expect(c.state.members[kid]!.guardians, left);
    });

    test('leaving the group ends managing, also after coming back', () async {
      final (a, b) = await twoGuardians();
      await b.append(bob, EventType.memberLeft, {});
      await syncInMemory(a, b);
      expect(a.state.members[kid]!.guardians, {alice.publicKeyHex});
      await b.append(bob, EventType.memberJoined, {
        'name': 'Bob',
        'invitedBy': alice.publicKeyHex,
      });
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        expect(s.isActiveMember(bob.publicKeyHex), isTrue);
        expect(s.isGuardian(kid, bob.publicKeyHex), isFalse);
      }
    });

    test('a last guardian who leaves keeps the right', () async {
      final (a, _) = await family();
      await a.append(alice, EventType.memberLeft, {});
      expect(a.state.members[kid]!.guardians, {alice.publicKeyHex});
    });

    test('only the guardian added or removed is notified', () async {
      final (a, b) = await family();
      final before = GroupReplica.fromJson(b.toJson());
      await a.append(alice, EventType.guardianAdded, {
        'memberId': kid,
        'guardian': bob.publicKeyHex,
      });
      final added = await newsFor(
        before,
        a.events.toList(),
        bob.publicKeyHex,
        {},
        en,
      );
      expect(added!.lines, ['Alice lets you manage Liam too']);
      final other = await newsFor(
        before,
        a.events.toList(),
        carol.publicKeyHex,
        {},
        en,
      );
      expect(other!.lines, isEmpty);
      await syncInMemory(a, b);
      final later = GroupReplica.fromJson(b.toJson());
      await remove(a, alice, bob);
      final removed = await newsFor(
        later,
        a.events.toList(),
        bob.publicKeyHex,
        {},
        en,
      );
      expect(removed!.lines, ['Alice no longer lets you manage Liam']);
      final own = await newsFor(
        later,
        a.events.toList(),
        alice.publicKeyHex,
        {},
        en,
      );
      expect(own, isNull);
    });

    test('two guardians removing each other at once leave one', () async {
      final (a, b) = await twoGuardians();
      await remove(a, alice, bob);
      await remove(b, bob, alice);
      await syncInMemory(a, b);
      final left = a.state.members[kid]!.guardians;
      expect(left, hasLength(1));
      expect(b.state.members[kid]!.guardians, left);
    });
  });

  test('only guardians can change a managed member', () async {
    final (a, b) = await family();
    await b.append(bob, EventType.managedRenamed, {
      'memberId': kid,
      'name': 'Not Liam',
    });
    await b.append(bob, EventType.guardianAdded, {
      'memberId': kid,
      'guardian': bob.publicKeyHex,
    });
    await b.append(bob, EventType.guardianRemoved, {
      'memberId': kid,
      'guardian': alice.publicKeyHex,
    });
    await b.append(bob, EventType.handoverOffered, {
      'memberId': kid,
      'tokenHash': handoverTokenHash('bobs own token'),
    });
    await syncInMemory(a, b);
    for (final s in [a.state, b.state]) {
      expect(s.members[kid]!.name, 'Liam');
      expect(s.members[kid]!.guardians, {alice.publicKeyHex});
      expect(s.members[kid]!.handoverHashes, isEmpty);
      expect(s.ignored, hasLength(4));
    }
  });

  test('a hand-over code round-trips through its QR text', () {
    final inv = Invite(
      groupId: 'g1',
      groupName: 'Family',
      groupKey: List.filled(32, 7),
      inviter: alice.publicKeyHex,
      lamport: 12,
      managedId: kid,
      managedName: 'Liam',
      token: 'secret',
    );
    final text = inv.encode();
    expect(text, startsWith('${Invite.webBase}#handover?d='));
    final back = Invite.tryDecode(text)!;
    expect(back.isHandover, isTrue);
    expect(back.managedId, kid);
    expect(back.managedName, 'Liam');
    expect(back.token, 'secret');
    expect(back.lamport, 12);
    expect(Invite.tryDecode(inviteFrom_(alice).encode())!.isHandover, isFalse);
  });

  /// Alice shows a hand-over code for Liam. Returns its token and the
  /// lamport time the claim has to come after.
  Future<(String, int)> offer(GroupReplica a) async {
    const token = 'one-time-token';
    await a.append(alice, EventType.handoverOffered, {
      'memberId': kid,
      'tokenHash': handoverTokenHash(token),
    });
    return (token, a.maxLamport);
  }

  Future<GroupReplica> claim(
    GroupReplica from,
    Identity who,
    String token,
    int lamport, {
    String name = '',
  }) async {
    final c = GroupReplica(groupId: from.groupId, groupKey: from.groupKey);
    await syncInMemory(from, c);
    await c.append(who, EventType.memberClaimed, {
      'memberId': kid,
      'token': token,
      'name': name,
    }, minLamport: lamport + 1);
    await syncInMemory(from, c);
    return c;
  }

  test('a takeover moves bills and balance to the new key', () async {
    final (a, b) = await family();
    await bill(a, alice, 'ice', 900, kid, [
      alice.publicKeyHex,
      bob.publicKeyHex,
      kid,
    ]);
    await bill(
      a,
      alice,
      'zoo',
      1000,
      alice.publicKeyHex,
      [alice.publicKeyHex, kid],
      percentages: {alice.publicKeyHex: 6000, kid: 4000},
    );
    // An edit, so an older version of the bill sits in the history.
    await a.append(alice, EventType.expenseEdited, {
      'expenseId': 'ice',
      'amount': 1200,
    });
    final (token, lamport) = await offer(a);
    final l = await claim(a, liam, token, lamport);
    await syncInMemory(a, b);

    final me = liam.publicKeyHex;
    for (final s in [a.state, b.state, l.state]) {
      expect(s.members.containsKey(kid), isFalse);
      final m = s.members[me]!;
      expect(m.name, 'Liam');
      expect(m.managed, isFalse);
      expect(m.guardians, isEmpty);
      expect(m.claimedFrom, kid);
      expect(s.resolve(kid), me);
      expect(s.member(kid), same(m));
      // 1200 paid, 400 his share, and 40% of the zoo.
      expect(s.balances[me], 1200 - 400 - 400);
      expect(s.balances.length, 3);
      expect(s.expense('ice')!.payer, me);
      expect(s.expense('zoo')!.percentages, {
        alice.publicKeyHex: 6000,
        me: 4000,
      });
      // The edit only changed the amount, also after the takeover.
      final edit = s.historyOf('ice').last;
      expect(edit.before!.payer, me);
      expect(edit.after!.payer, me);
    }
  });

  test('a takeover can take a new name', () async {
    final (a, _) = await family();
    final (token, lamport) = await offer(a);
    final l = await claim(a, liam, token, lamport, name: 'Liam Jr');
    final m = l.state.members[liam.publicKeyHex]!;
    expect(m.name, 'Liam Jr');
  });

  test('a claim needs the token and works only once', () async {
    final (a, _) = await family();
    // Without any offer, and with a wrong token.
    var c = await claim(a, carol, 'guessed', a.maxLamport);
    expect(c.state.members.containsKey(carol.publicKeyHex), isFalse);
    expect(c.state.members[kid]!.managed, isTrue);
    final (token, lamport) = await offer(a);
    c = await claim(a, carol, 'guessed', lamport);
    expect(c.state.members.containsKey(carol.publicKeyHex), isFalse);

    // The right token works for Liam, and Carol cannot use it after him.
    await claim(a, liam, token, lamport);
    c = await claim(a, carol, token, a.maxLamport);
    expect(c.state.members.containsKey(carol.publicKeyHex), isFalse);
    expect(c.state.members[liam.publicKeyHex]!.claimedFrom, kid);
  });

  test('a member cannot take over a second place', () async {
    final (a, b) = await family();
    final (token, lamport) = await offer(a);
    await syncInMemory(a, b);
    await b.append(bob, EventType.memberClaimed, {
      'memberId': kid,
      'token': token,
    }, minLamport: lamport + 1);
    await syncInMemory(a, b);
    expect(a.state.members[kid]!.managed, isTrue);
    expect(a.state.ignored.single.type, EventType.memberClaimed);
  });

  test('a bill for the managed member written offline after the takeover '
      'lands on the new member', () async {
    final (a, b) = await family();
    final (token, lamport) = await offer(a);
    await syncInMemory(a, b);
    // Bob records a bill for Liam before he hears of the takeover.
    await bill(b, bob, 'late', 600, bob.publicKeyHex, [bob.publicKeyHex, kid]);
    await claim(a, liam, token, lamport);
    await syncInMemory(a, b);
    for (final s in [a.state, b.state]) {
      expect(s.expense('late')!.participants, contains(liam.publicKeyHex));
      expect(s.balances[liam.publicKeyHex], -300);
      expect(s.balances.containsKey(kid), isFalse);
    }
  });

  Invite handoverCode(GroupReplica g) => Invite(
    groupId: g.groupId,
    groupName: 'Family',
    groupKey: g.groupKey,
    inviter: alice.publicKeyHex,
    lamport: g.maxLamport,
    managedId: kid,
    managedName: 'Liam',
    token: 'x',
  );

  test('a newer hand-over code replaces the older one', () async {
    final (a, _) = await family();
    for (final token in ['first', 'second']) {
      await a.append(alice, EventType.handoverOffered, {
        'memberId': kid,
        'tokenHash': handoverTokenHash(token),
      });
    }
    var c = await claim(a, carol, 'first', a.maxLamport);
    expect(c.state.isActiveMember(carol.publicKeyHex), isFalse);
    expect(c.state.refusedTakeover(carol.publicKeyHex), isNotNull);
    expect(
      handoverOutcome(
        c.state,
        handoverCode(a),
        carol.publicKeyHex,
        synced: true,
      ),
      HandoverOutcome.invalid,
    );
    c = await claim(a, liam, 'second', a.maxLamport);
    expect(c.state.isActiveMember(liam.publicKeyHex), isTrue);
  });

  test('a guardian who steps down takes their code along', () async {
    final (a, b) = await family();
    await a.append(alice, EventType.guardianAdded, {
      'memberId': kid,
      'guardian': bob.publicKeyHex,
    });
    final (token, _) = await offer(a);
    await a.append(alice, EventType.guardianRemoved, {
      'memberId': kid,
      'guardian': alice.publicKeyHex,
    });
    var c = await claim(a, liam, token, a.maxLamport);
    expect(c.state.isActiveMember(liam.publicKeyHex), isFalse);

    // Bob's own code still works.
    await syncInMemory(a, b);
    await b.append(bob, EventType.handoverOffered, {
      'memberId': kid,
      'tokenHash': handoverTokenHash('bobs'),
    });
    c = await claim(b, carol, 'bobs', b.maxLamport);
    expect(c.state.isActiveMember(carol.publicKeyHex), isTrue);
  });

  test('someone who was ever a member cannot take over a place', () async {
    final (a, _) = await family();
    final c = await joinFromInvite(carol, 'Carol', inviteFrom(a, alice));
    await syncInMemory(a, c);
    await c.append(carol, EventType.memberLeft, {});
    await syncInMemory(a, c);
    final (token, lamport) = await offer(a);
    await syncInMemory(a, c);
    await c.append(carol, EventType.memberClaimed, {
      'memberId': kid,
      'token': token,
    }, minLamport: lamport + 1);
    await syncInMemory(a, c);
    for (final s in [a.state, c.state]) {
      expect(s.members[kid]!.managed, isTrue);
      expect(s.isActiveMember(carol.publicKeyHex), isFalse);
      expect(s.refusedTakeover(carol.publicKeyHex), isNotNull);
    }
  });

  test(
    'two phones scanning the same code end with one winner everywhere',
    () async {
      final (a, b) = await family();
      final (token, lamport) = await offer(a);
      final l = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
      final c = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
      for (final (r, who) in [(l, liam), (c, carol)]) {
        await syncInMemory(a, r);
        await r.append(who, EventType.memberClaimed, {
          'memberId': kid,
          'token': token,
        }, minLamport: lamport + 1);
        // Before hearing of the other, each one thinks it worked.
        expect(r.state.isActiveMember(who.publicKeyHex), isTrue);
      }
      await syncInMemory(a, l);
      await syncInMemory(a, c);
      await syncInMemory(a, l);
      await syncInMemory(a, b);
      final states = [a.state, b.state, l.state, c.state];
      final winner = a.state.resolve(kid);
      expect({liam.publicKeyHex, carol.publicKeyHex}, contains(winner));
      final loser = winner == liam.publicKeyHex
          ? carol.publicKeyHex
          : liam.publicKeyHex;
      for (final s in states) {
        expect(s.resolve(kid), winner);
        expect(s.isActiveMember(loser), isFalse);
        expect(s.refusedTakeover(loser), isNotNull);
        expect(s.refusedTakeover(winner), isNull);
      }
      final code = handoverCode(a);
      expect(
        handoverOutcome(a.state, code, loser, synced: true),
        HandoverOutcome.taken,
      );
      expect(
        handoverOutcome(a.state, code, winner, synced: false),
        HandoverOutcome.done,
      );
    },
  );

  test('without the history a takeover is only pending', () async {
    final (a, _) = await family();
    final empty = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    await empty.append(liam, EventType.memberClaimed, {
      'memberId': kid,
      'token': 'whatever',
    });
    expect(empty.state.refusedTakeover(liam.publicKeyHex), isNull);
    expect(
      handoverOutcome(
        empty.state,
        handoverCode(a),
        liam.publicKeyHex,
        synced: false,
      ),
      HandoverOutcome.pending,
    );
  });
}

Invite inviteFrom_(Identity inviter) => Invite(
  groupId: 'g1',
  groupName: 'Family',
  groupKey: List.filled(32, 7),
  inviter: inviter.publicKeyHex,
  lamport: 1,
);
