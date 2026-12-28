import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/state/app_controller.dart';

import 'replica_test.dart' show syncInMemory, inviteFrom, joinFromInvite;

void main() {
  var clock = 1000;
  setUp(() {
    clock = 1000;
    GroupReplica.now = () => clock;
  });
  tearDown(() {
    GroupReplica.now = () => DateTime.now().millisecondsSinceEpoch;
  });

  late Identity alice;
  late Identity bob;
  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
  });

  Future<GroupReplica> newGroup(String name) =>
      GroupReplica.found(creator: alice, name: name, creatorName: 'Alice');

  var bills = 0;
  Future<void> bill(GroupReplica g, Identity who) =>
      g.append(who, EventType.expenseAdded, {
        'expenseId': 'x${bills++}',
        'title': 'Dinner',
        'amount': 6000,
        'payer': who.publicKeyHex,
        'participants': [who.publicKeyHex],
        'date': 1,
      });

  List<String> names(Iterable<GroupReplica> gs) => [
    for (final g in sortGroups(gs)) g.state.name,
  ];

  test('the group changed last comes first', () async {
    final trip = await newGroup('Trip');
    clock = 2000;
    final flat = await newGroup('Flat');
    expect(names([trip, flat]), ['Flat', 'Trip']);
    clock = 3000;
    await bill(trip, alice);
    expect(names([trip, flat]), ['Trip', 'Flat']);
  });

  test('a sync that brings news moves the group up', () async {
    final trip = await newGroup('Trip');
    clock = 2000;
    final flat = await newGroup('Flat');
    clock = 3000;
    final bobsTrip = await joinFromInvite(bob, 'Bob', inviteFrom(trip, alice));
    await syncInMemory(trip, bobsTrip);
    expect(names([trip, flat]), ['Trip', 'Flat']);
    // Nothing new, nothing moves.
    clock = 4000;
    await bill(flat, alice);
    clock = 5000;
    await syncInMemory(trip, bobsTrip);
    expect(names([trip, flat]), ['Flat', 'Trip']);
  });

  test('a member with a wrong clock does not move it to the top', () async {
    final trip = await newGroup('Trip');
    final bobsTrip = await joinFromInvite(bob, 'Bob', inviteFrom(trip, alice));
    await syncInMemory(trip, bobsTrip);
    clock = 2000;
    final flat = await newGroup('Flat');
    // Bob's phone thinks it is next year. Alice's phone counts when it got
    // his entry, which is before Flat was made.
    clock = 1500;
    await bill(bobsTrip, bob);
    clock = 1800;
    await syncInMemory(trip, bobsTrip);
    expect(trip.lastActivity, 1800);
    expect(names([trip, flat]), ['Flat', 'Trip']);
  });

  test('the same time goes by name', () async {
    final b = await newGroup('beta');
    final a = await newGroup('Alpha');
    final c = await newGroup('Gamma');
    expect(names([c, b, a]), ['Alpha', 'beta', 'Gamma']);
  });

  test('it is kept when saved and loaded', () async {
    final trip = await newGroup('Trip');
    clock = 9000;
    final loaded = GroupReplica.fromJson(trip.toJson());
    expect(loaded.lastActivity, 1000);
  });

  test('a copy saved before uses its newest entry, never the future', () async {
    final trip = await newGroup('Trip');
    final json = trip.toJson()..remove('lastActivity');
    final newest = trip.events
        .map((e) => e.timestamp)
        .reduce((a, b) => a > b ? a : b);
    clock = newest + 100000;
    expect(GroupReplica.fromJson(json).lastActivity, newest);
    clock = 5;
    expect(GroupReplica.fromJson(json).lastActivity, 5);
  });

  test(
    'a moved group counts from its history, a joined one from now',
    () async {
      final trip = await newGroup('Trip');
      final newest = trip.events
          .map((e) => e.timestamp)
          .reduce((a, b) => a > b ? a : b);
      clock = newest + 100000;
      final moved = GroupReplica(
        groupId: trip.groupId,
        groupKey: trip.groupKey,
        lastActivity: 0,
      );
      await moved.merge(trip.events);
      expect(moved.lastActivity, newest);
      final joined = GroupReplica(
        groupId: trip.groupId,
        groupKey: trip.groupKey,
      );
      expect(joined.lastActivity, newest + 100000);
      await joined.merge(trip.events);
      expect(joined.lastActivity, newest + 100000);
    },
  );

  group('only relevant changes move a group', () {
    // Each change made on Alice's phone, at 3000, after Flat at 2000.
    final changes = <String, (bool, Future<void> Function(GroupReplica))>{
      'a bill added': (true, (g) => bill(g, alice)),
      'a bill edited': (
        true,
        (g) async {
          await bill(g, alice);
          clock = 3000;
          await g.append(alice, EventType.expenseEdited, {
            'expenseId': 'x${bills - 1}',
            'amount': 100,
          });
        },
      ),
      'a bill deleted': (
        true,
        (g) => g.append(alice, EventType.expenseDeleted, {'expenseId': 'x0'}),
      ),
      'a person added': (
        true,
        (g) => g.append(alice, EventType.memberManaged, {
          'memberId': 'kid',
          'name': 'Kid',
        }),
      ),
      'a member leaving': (
        true,
        (g) => g.append(alice, EventType.memberLeft, {
          'memberId': alice.publicKeyHex,
        }),
      ),
      'the kind and colour': (
        false,
        (g) => g.append(alice, EventType.groupStyled, {'type': 'travel'}),
      ),
      'a picture set': (
        false,
        (g) => g.append(alice, EventType.groupPictureSet, {
          'hash': 'ab',
          'mime': 'image/jpeg',
          'size': 1,
        }),
      ),
      'a picture removed': (
        false,
        (g) => g.append(alice, EventType.groupPictureRemoved, {}),
      ),
      'a rename': (
        false,
        // The same name, so the order shows only the time.
        (g) => g.append(alice, EventType.groupRenamed, {'name': 'Trip'}),
      ),
      'a category': (
        false,
        (g) => g.append(alice, EventType.categoryCreated, {
          'categoryId': 'c',
          'name': 'Food',
        }),
      ),
      'a member renamed': (
        false,
        (g) => g.append(alice, EventType.memberRenamed, {'name': 'Ali'}),
      ),
      'the relays': (
        false,
        (g) => g.append(alice, EventType.groupSettings, {
          'nostrRelays': ['wss://x'],
        }),
      ),
    };

    for (final MapEntry(key: what, value: (moves, change)) in changes.entries) {
      test('$what ${moves ? 'moves' : 'does not move'} it, own', () async {
        final trip = await newGroup('Trip');
        clock = 2000;
        final flat = await newGroup('Flat');
        clock = 3000;
        await change(trip);
        expect(
          names([trip, flat]),
          moves ? ['Trip', 'Flat'] : ['Flat', 'Trip'],
        );
      });

      test('$what ${moves ? 'moves' : 'does not move'} it, synced', () async {
        final trip = await newGroup('Trip');
        final bobsTrip = await joinFromInvite(
          bob,
          'Bob',
          inviteFrom(trip, alice),
        );
        await syncInMemory(trip, bobsTrip);
        clock = 2000;
        final flat = await newGroup('Flat');
        // Alice changes Trip on her phone, Bob's phone gets it at 3000.
        final bobsFlat = flat;
        clock = 1500;
        await change(trip);
        clock = 3000;
        await syncInMemory(trip, bobsTrip);
        expect(
          names([bobsTrip, bobsFlat]),
          moves ? ['Trip', 'Flat'] : ['Flat', 'Trip'],
        );
      });
    }

    test('a moved group counts from its last relevant entry', () async {
      final trip = await newGroup('Trip');
      await bill(trip, alice);
      final billTime = trip.events.last.timestamp;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await trip.append(alice, EventType.groupRenamed, {'name': 'Tour'});
      clock = trip.events.last.timestamp + 100000;
      final moved = GroupReplica(
        groupId: trip.groupId,
        groupKey: trip.groupKey,
        lastActivity: 0,
      );
      await moved.merge(trip.events);
      expect(moved.lastActivity, billTime);
    });
  });

  group('a group moved to a new phone in parts', () {
    late GroupReplica trip;
    late int billTime;
    late List<GroupEvent> renames, bills;

    setUp(() async {
      trip = await newGroup('Trip');
      await bill(trip, alice);
      billTime = trip.events.last.timestamp;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await trip.append(alice, EventType.groupRenamed, {'name': 'Trip'});
      await bill(trip, alice);
      renames = [
        for (final e in trip.events)
          if (!GroupReplica.isRelevant(e.type)) e,
      ];
      bills = [
        for (final e in trip.events)
          if (GroupReplica.isRelevant(e.type)) e,
      ];
      // The move happens a while after the last entry.
      clock = trip.events.last.timestamp + 100000;
    });

    GroupReplica restored() => GroupReplica(
      groupId: trip.groupId,
      groupKey: trip.groupKey,
      lastActivity: 0,
    );

    int newestBill() =>
        bills.map((e) => e.timestamp).reduce((a, b) => a > b ? a : b);

    test('a first part without bills, then the bills', () async {
      final moved = restored();
      await moved.merge(renames);
      clock += 5000;
      await moved.merge(bills);
      expect(moved.lastActivity, newestBill());
    });

    test('a first part with an old bill, then more history', () async {
      final moved = restored();
      await moved.merge([
        bills.firstWhere((e) => e.type == EventType.expenseAdded),
      ]);
      expect(moved.lastActivity, billTime);
      clock += 5000;
      await moved.merge(trip.events);
      expect(moved.lastActivity, newestBill());
    });

    test('real news after the move counts from when it arrives', () async {
      // Held since just after the history, so Bob's later bill is news.
      final moved = GroupReplica(
        groupId: trip.groupId,
        groupKey: trip.groupKey,
        lastActivity: 0,
        heldSince: newestBill() + 1,
      );
      await moved.merge(trip.events);
      expect(moved.lastActivity, newestBill());
      final bobs = await joinFromInvite(bob, 'Bob', inviteFrom(trip, alice));
      await syncInMemory(trip, bobs);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await bill(bobs, bob);
      clock = newestBill() + 500000;
      await moved.merge(bobs.events);
      expect(moved.lastActivity, clock);
    });

    test('a clock in the future never pins it to the top', () async {
      // A group held for long. Bob's phone is ahead of this one, whose
      // clock reads 5000, so his entries count from when they arrive.
      final held = GroupReplica(
        groupId: trip.groupId,
        groupKey: trip.groupKey,
        lastActivity: 0,
        heldSince: 1,
      );
      clock = 5000;
      await held.merge(trip.events);
      expect(held.lastActivity, 5000);
      // History that claims a time later than now counts as now at most.
      final moved = GroupReplica(
        groupId: trip.groupId,
        groupKey: trip.groupKey,
        lastActivity: 0,
        heldSince: 1000000000000000,
      );
      await moved.merge(trip.events);
      expect(moved.lastActivity, 5000);
    });

    test('heldSince is kept when saved and loaded', () async {
      final moved = restored();
      await moved.merge(trip.events);
      final loaded = GroupReplica.fromJson(moved.toJson());
      expect(loaded.heldSince, moved.heldSince);
      expect(loaded.lastActivity, moved.lastActivity);
    });
  });
}
