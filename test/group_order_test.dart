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

  Future<GroupReplica> group(String name) =>
      GroupReplica.found(creator: alice, name: name, creatorName: 'Alice');

  List<String> names(Iterable<GroupReplica> gs) => [
    for (final g in sortGroups(gs)) g.state.name,
  ];

  test('the group changed last comes first', () async {
    final trip = await group('Trip');
    clock = 2000;
    final flat = await group('Flat');
    expect(names([trip, flat]), ['Flat', 'Trip']);
    clock = 3000;
    await trip.append(alice, EventType.groupRenamed, {'name': 'Trip'});
    expect(names([trip, flat]), ['Trip', 'Flat']);
  });

  test('a sync that brings news moves the group up', () async {
    final trip = await group('Trip');
    clock = 2000;
    final flat = await group('Flat');
    clock = 3000;
    final bobsTrip = await joinFromInvite(bob, 'Bob', inviteFrom(trip, alice));
    await syncInMemory(trip, bobsTrip);
    expect(names([trip, flat]), ['Trip', 'Flat']);
    // Nothing new, nothing moves.
    clock = 4000;
    await flat.append(alice, EventType.groupRenamed, {'name': 'Flat'});
    clock = 5000;
    await syncInMemory(trip, bobsTrip);
    expect(names([trip, flat]), ['Flat', 'Trip']);
  });

  test('a member with a wrong clock does not move it to the top', () async {
    final trip = await group('Trip');
    final bobsTrip = await joinFromInvite(bob, 'Bob', inviteFrom(trip, alice));
    await syncInMemory(trip, bobsTrip);
    clock = 2000;
    final flat = await group('Flat');
    // Bob's phone thinks it is next year. Alice's phone counts when it got
    // his entry, which is before Flat was made.
    clock = 1500;
    await bobsTrip.append(bob, EventType.groupRenamed, {'name': 'Trip'});
    clock = 1800;
    await syncInMemory(trip, bobsTrip);
    expect(trip.lastActivity, 1800);
    expect(names([trip, flat]), ['Flat', 'Trip']);
  });

  test('the same time goes by name', () async {
    final b = await group('beta');
    final a = await group('Alpha');
    final c = await group('Gamma');
    expect(names([c, b, a]), ['Alpha', 'beta', 'Gamma']);
  });

  test('it is kept when saved and loaded', () async {
    final trip = await group('Trip');
    clock = 9000;
    final loaded = GroupReplica.fromJson(trip.toJson());
    expect(loaded.lastActivity, 1000);
  });

  test('a copy saved before uses its newest entry, never the future', () async {
    final trip = await group('Trip');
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
      final trip = await group('Trip');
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
}
