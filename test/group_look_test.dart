import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/group_stats.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/group_look.dart';
import 'package:material_ui/material_ui.dart';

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

  group('tints', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
    }

    test('text reads on every tint in both themes, also where it fades', () {
      for (final (brightness, surface) in [
        (Brightness.light, ThemeData(brightness: Brightness.light)),
        (Brightness.dark, ThemeData(brightness: Brightness.dark)),
        // The app's own themes.
        (Brightness.light, ThemeData(colorSchemeSeed: Colors.teal)),
        (
          Brightness.dark,
          ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
        ),
      ]) {
        for (final c in GroupColor.values) {
          final t = GroupTint.of(c, brightness, surface.colorScheme.surface);
          expect(
            contrast(t.onTint, t.tint),
            greaterThanOrEqualTo(4.5),
            reason: '$c $brightness',
          );
          expect(
            contrast(t.onTint, t.faded),
            greaterThanOrEqualTo(4.5),
            reason: '$c $brightness faded',
          );
          // On a card's badge: the frame and maybe the large icon under it,
          // where the tint is strong and where it fades.
          for (final ground in [t.tint, t.faded]) {
            final under = [
              Color.alphaBlend(t.mark, ground),
              Color.alphaBlend(t.tile, ground),
              Color.alphaBlend(t.tile, Color.alphaBlend(t.mark, ground)),
            ];
            for (final below in [ground, Color.alphaBlend(t.mark, ground)]) {
              final bg = Color.alphaBlend(t.oweTile, below);
              for (final text in [t.owe, t.onTint]) {
                expect(
                  contrast(text, bg),
                  greaterThanOrEqualTo(4.5),
                  reason: '$c $brightness owe',
                );
              }
            }
            for (final bg in under) {
              expect(
                contrast(t.onTint, bg),
                greaterThanOrEqualTo(4.5),
                reason: '$c $brightness tile',
              );

              // A tick is a graphic, 3 to 1 is enough.
              expect(
                contrast(t.settled, bg),
                greaterThanOrEqualTo(3),
                reason: '$c $brightness settled',
              );
            }
          }
        }
      }
    });
  });

  group('picture on a card', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
    }

    test('text and badges read on a white and a black picture', () {
      for (final c in GroupColor.values) {
        final t = GroupTint.onPicture(c);
        for (final picture in [
          const Color(0xFFFFFFFF),
          const Color(0xFF000000),
        ]) {
          for (final shade in GroupTint.pictureShade) {
            final ground = Color.alphaBlend(shade, picture);
            final why = '$c on $picture under $shade';
            // The name, and the details and badge labels a little faded.
            for (final text in [
              t.onTint,
              Color.alphaBlend(t.onTint.withValues(alpha: 0.8), ground),
            ]) {
              expect(
                contrast(text, ground),
                greaterThanOrEqualTo(4.5),
                reason: why,
              );
            }
            final tile = Color.alphaBlend(t.tile, ground);
            expect(
              contrast(t.onTint, tile),
              greaterThanOrEqualTo(4.5),
              reason: why,
            );
            expect(
              contrast(t.settled, tile),
              greaterThanOrEqualTo(3),
              reason: why,
            );
            final owe = Color.alphaBlend(t.oweTile, ground);
            for (final text in [
              t.owe,
              Color.alphaBlend(t.onTint.withValues(alpha: 0.85), owe),
            ]) {
              expect(
                contrast(text, owe),
                greaterThanOrEqualTo(4.5),
                reason: why,
              );
            }
          }
        }
      }
    });
  });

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
      // A kind an older version does not know yet, as trip was before.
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

    test('a trip is its own kind with a car-trip tint', () async {
      await style(a, alice, 'trip');
      await syncInMemory(a, b);
      expect(b.state.type, GroupType.trip);
      expect(b.state.color, GroupColor.teal);
    });

    test('gaming and crafts are kinds of their own with their tints', () async {
      await style(a, alice, 'gaming');
      await syncInMemory(a, b);
      expect(b.state.type, GroupType.gaming);
      expect(b.state.color, GroupColor.purple);
      await style(b, bob, 'crafts');
      await syncInMemory(a, b);
      expect(a.state.type, GroupType.crafts);
      expect(a.state.color, GroupColor.amber);
      await style(a, alice, 'handyman');
      await syncInMemory(a, b);
      expect(b.state.type, GroupType.handyman);
      expect(b.state.color, GroupColor.orange);
    });

    test('a version without gaming and crafts shows them as Other', () {
      // What an older version does with a kind it does not know.
      final older = GroupType.values.where(
        (t) =>
            t != GroupType.gaming &&
            t != GroupType.crafts &&
            t != GroupType.handyman,
      );
      GroupType olderNamed(String name) =>
          older.where((t) => t.name == name).firstOrNull ?? GroupType.other;
      expect(olderNamed('gaming'), GroupType.other);
      expect(olderNamed('crafts'), GroupType.other);
      expect(olderNamed('handyman'), GroupType.other);
      expect(GroupType.named('handyman'), GroupType.handyman);
      expect(GroupType.named('gaming'), GroupType.gaming);
      expect(GroupType.named('crafts'), GroupType.crafts);
    });

    test('Other keeps the colour it had before the six new ones', () {
      // As worked out by 0.6.0, which knew only the first eight.
      const before = {
        'abc': GroupColor.green,
        'group-1': GroupColor.amber,
        'group-7': GroupColor.teal,
        '3f9a0c1e-family': GroupColor.purple,
        'Lisbon trip': GroupColor.green,
        'zz': GroupColor.blue,
      };
      before.forEach((id, c) => expect(GroupColor.fromId(id), c, reason: id));
      final ids = [for (var i = 0; i < 500; i++) 'group-$i'];
      expect({
        for (final id in ids) GroupColor.fromId(id),
      }, GroupColor.fromIdColors.toSet());
      expect(GroupColor.fromIdColors, GroupColor.values.take(8));
    });

    test(
      'a version without the new colours shows the kind\'s colour',
      () async {
        await style(a, alice, 'gaming', 'mint');
        expect(a.state.color, GroupColor.mint);
        // What an older version does with a colour it does not know.
        final older = GroupColor.values.take(8);
        GroupColor? olderNamed(String name) =>
            older.where((c) => c.name == name).firstOrNull;
        for (final c in GroupColor.values.skip(8)) {
          expect(olderNamed(c.name), isNull);
        }
        expect(GroupColor.named('ultraviolet'), isNull);
        // With no colour it knows, the group shows its kind's own.
        await style(a, alice, 'gaming', 'ultraviolet');
        expect(a.state.pickedColor, isNull);
        expect(a.state.color, GroupType.gaming.defaultColor);
      },
    );

    test('the picker shows every colour once, Slate and Sand last', () {
      expect(GroupColor.pickerOrder.toSet(), GroupColor.values.toSet());
      expect(GroupColor.pickerOrder, hasLength(GroupColor.values.length));
      expect(GroupColor.pickerOrder.skip(12), [
        GroupColor.slate,
        GroupColor.sand,
      ]);
    });

    test('Other stays the last kind', () {
      expect(GroupType.values.last, GroupType.other);
      expect(GroupType.values.where((t) => t.name == 'sports'), hasLength(1));
    });

    test('a new group carries its kind in the creation entry', () async {
      final dir = await Directory.systemTemp.createTemp('teili_kind');
      addTearDown(() => dir.delete(recursive: true));
      final app = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
        backgroundSync: false,
      )..me = alice;
      final g = await app.createGroup(
        'Lisbon',
        'EUR',
        type: GroupType.travel,
        color: GroupColor.pink,
      );
      expect(g.state.type, GroupType.travel);
      expect(g.state.color, GroupColor.pink);
      // No entry a phone on 0.5.1 would drop, so no gap in the history.
      expect(
        g.events.map((e) => e.type),
        isNot(contains(EventType.groupStyled)),
      );
      // A later change still wins.
      await app.styleGroup(g, GroupType.food, null);
      expect(g.state.type, GroupType.food);
      expect(g.state.pickedColor, isNull);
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
}
