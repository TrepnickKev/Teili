import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/group_stats.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_pictures.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';

import 'replica_test.dart' show inviteFrom, joinFromInvite, syncInMemory;

void main() {
  late Identity alice, bob, carol;
  late GroupReplica a, b;

  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    carol = await Identity.generate();
  });

  setUp(() async {
    a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await syncInMemory(a, b);
  });

  Future<void> style(GroupReplica g, Identity by, Object? type, [Object? c]) =>
      g.append(by, EventType.groupStyled, {'type': type, 'color': ?c});

  group('kind and colour', () {
    test('every member sees what one sets', () async {
      await style(a, alice, 'travel');
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        expect(s.type, GroupType.travel);
        expect(s.pickedColor, isNull);
        expect(s.color, GroupColor.blue);
      }
      await style(b, bob, 'travel', 'red');
      await syncInMemory(a, b);
      expect(a.state.color, GroupColor.red);
    });

    test('changes at the same time end the same everywhere', () async {
      await style(a, alice, 'food', 'green');
      await style(b, bob, 'sports', 'purple');
      await syncInMemory(a, b);
      expect(a.state.type, b.state.type);
      expect(a.state.color, b.state.color);
      // The later one in the shared order wins as a whole.
      expect({
        (GroupType.food, GroupColor.green),
        (GroupType.sports, GroupColor.purple),
      }, contains((a.state.type, a.state.color)));
    });

    test('unknown kinds and colours from newer versions fall back', () async {
      await style(a, alice, 'spaceship', 'ultraviolet');
      expect(a.state.type, GroupType.other);
      expect(a.state.pickedColor, isNull);
    });

    test('only members can change it', () async {
      final c = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
      await style(c, carol, 'party', 'amber');
      await a.merge(c.events);
      expect(a.state.type, GroupType.other);
    });

    test('existing groups are Other with a colour from their id', () async {
      expect(a.state.type, GroupType.other);
      expect(a.state.color, GroupColor.fromId(a.groupId));
      expect(b.state.color, a.state.color);
      final ids = [for (var i = 0; i < 40; i++) 'group-$i'];
      expect(
        {for (final id in ids) GroupColor.fromId(id)}.length,
        greaterThan(4),
      );
    });
  });

  group('figures', () {
    Future<void> bill(
      String id,
      int amount,
      DateTime date, {
      bool settlement = false,
      List<String>? participants,
    }) => a.append(alice, EventType.expenseAdded, {
      'expenseId': id,
      'title': id,
      'amount': amount,
      // A payment is Bob paying Alice back.
      'payer': settlement ? bob.publicKeyHex : alice.publicKeyHex,
      'participants':
          participants ??
          (settlement
              ? [alice.publicKeyHex]
              : [alice.publicKeyHex, bob.publicKeyHex]),
      'date': date.millisecondsSinceEpoch,
      if (settlement) 'settlement': true,
    });

    final now = DateTime(2026, 12, 26, 15);

    test(
      'today runs from midnight to midnight, payments do not count',
      () async {
        await bill('morning', 1000, DateTime(2026, 12, 26, 0, 0));
        await bill('late', 500, DateTime(2026, 12, 26, 23, 59, 59));
        await bill('yesterday', 700, DateTime(2026, 12, 25, 23, 59, 59));
        await bill('tomorrow', 300, DateTime(2026, 12, 27));
        await bill('paid', 999, DateTime(2026, 12, 26, 12), settlement: true);
        final st = GroupStats.of(a.state, alice.publicKeyHex, now);
        expect(st.total, 2500);
        expect(st.today, 1500);
      },
    );

    test('what you owe matches the balance', () async {
      await bill('dinner', 4000, now);
      expect(GroupStats.of(a.state, alice.publicKeyHex, now).balance, 2000);
      expect(GroupStats.of(a.state, bob.publicKeyHex, now).balance, -2000);
      await bill('paid', 2000, now, settlement: true);
      expect(GroupStats.of(a.state, bob.publicKeyHex, now).balance, 0);
      expect(GroupStats.of(a.state, bob.publicKeyHex, now).total, 4000);
    });

    test('bills for a member without the app count in full', () async {
      const kid = 'managed-0123456789abcdef0123456789abcdef';
      await a.append(alice, EventType.memberManaged, {
        'memberId': kid,
        'name': 'Liam',
      });
      await bill(
        'zoo',
        3000,
        now,
        participants: [alice.publicKeyHex, bob.publicKeyHex, kid],
      );
      final st = GroupStats.of(a.state, bob.publicKeyHex, now);
      expect(st.total, 3000);
      expect(st.today, 3000);
      expect(st.balance, -1000);
    });
  });

  group('background picture', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('teili_pictures');
    });
    tearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    Future<File> photo(String name) async =>
        File('${dir.path}/$name')..writeAsBytesSync([1, 2, 3]);

    List<String> saved() => [
      for (final f in Directory('${dir.path}/pictures').listSync())
        f.uri.pathSegments.last,
    ]..sort();

    test('a new one replaces the old, and it can be removed', () async {
      final p = GroupPictures(dir);
      await p.set('g1', await photo('a.jpg'), now: 1);
      await p.set('g2', await photo('b.jpg'), now: 1);
      await p.set('g1', await photo('c.jpg'), now: 2);
      expect(saved(), ['g1-2.jpg', 'g2-1.jpg']);
      expect(p.of('g1')!.path, endsWith('g1-2.jpg'));
      final again = GroupPictures(dir);
      await again.load();
      expect(again.of('g1')!.path, endsWith('g1-2.jpg'));
      await again.remove('g1');
      expect(saved(), ['g2-1.jpg']);
      expect(again.of('g1'), isNull);
    });

    test('it goes when the group is deleted from the phone', () async {
      final app = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
        pictures: GroupPictures(dir),
        backgroundSync: false,
      )..me = alice;
      final g = await app.createGroup('Trip', 'EUR', type: GroupType.travel);
      expect(g.state.type, GroupType.travel);
      await app.setPicture(g.groupId, await photo('x.jpg'));
      expect(app.pictureOf(g.groupId), isNotNull);
      await app.deleteGroupLocally(g.groupId);
      expect(app.pictureOf(g.groupId), isNull);
      expect(saved(), isEmpty);
    });
  });
}
