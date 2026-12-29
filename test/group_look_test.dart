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

  group('icon and colour', () {
    Future<void> look(GroupReplica g, Identity by, Map<String, Object> body) =>
        g.append(by, EventType.groupStyled, body);

    test('every member sees what one sets', () async {
      await look(a, alice, {'icon': 'pets', 'color': 'mint'});
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        expect(s.icon, 'pets');
        expect(s.pickedIcon, 'pets');
        expect(s.color, GroupColor.mint);
      }
      await look(b, bob, {'icon': 'pets'});
      await syncInMemory(a, b);
      expect(a.state.pickedColor, isNull);
      expect(a.state.color, GroupColor.fromId(a.groupId));
    });

    test('changes at the same time end the same everywhere', () async {
      await look(a, alice, {'icon': 'local_pizza', 'color': 'green'});
      await look(b, bob, {'icon': 'pets', 'color': 'purple'});
      await syncInMemory(a, b);
      expect(a.state.icon, b.state.icon);
      expect(a.state.color, b.state.color);
      // The later one in the shared order wins as a whole.
      expect({
        ('local_pizza', GroupColor.green),
        ('pets', GroupColor.purple),
      }, contains((a.state.icon, a.state.color)));
    });

    test('icons and colours from newer versions count as automatic', () async {
      await look(a, alice, {'icon': 'spaceship', 'color': 'ultraviolet'});
      expect(a.state.pickedIcon, isNull);
      expect(a.state.icon, automaticIcon('Trip'));
      expect(a.state.pickedColor, isNull);
      expect(a.state.color, GroupColor.fromId(a.groupId));
    });

    test('only members can change it', () async {
      final c = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
      await look(c, carol, {'icon': 'pets', 'color': 'amber'});
      await a.merge(c.events);
      expect(a.state.pickedIcon, isNull);
    });

    test('groups of every kind of 0.6.0 keep their icon and colour', () async {
      for (final kind in GroupType.values) {
        // Other leaves the icon as it was, here the one of the kind before.
        final before = a.state.icon;
        await look(a, alice, {'type': kind.name});
        expect(a.state.icon, kindIcon(kind) ?? before);
        expect(
          a.state.color,
          kind.defaultColor ?? GroupColor.fromId(a.groupId),
        );
        await look(a, alice, {'type': kind.name, 'color': 'red'});
        expect(a.state.icon, kindIcon(kind) ?? before);
        expect(a.state.color, GroupColor.red);
      }
      // A group of 0.6.0 that was always Other has the automatic icon.
      final other = GroupReplica(groupId: 'other-group', groupKey: a.groupKey);
      await other.append(alice, EventType.groupCreated, {
        'name': 'Pizza night',
        'memberName': 'Alice',
        'type': 'other',
      });
      await other.append(alice, EventType.groupStyled, {
        'type': 'other',
        'color': 'blue',
      });
      expect(other.state.pickedIcon, isNull);
      expect(other.state.icon, 'local_pizza');
      expect(other.state.color, GroupColor.blue);
      // Each kind has an icon of the table, Other the automatic one.
      for (final kind in GroupType.values) {
        final id = kindIcon(kind);
        expect(id == null, kind == GroupType.other);
        if (id != null) expect(groupIconNamed(id), isNotNull, reason: id);
      }
      // A group made by 0.6.0 with a kind keeps it too.
      final old = GroupReplica(groupId: 'old-group', groupKey: a.groupKey);
      await old.append(alice, EventType.groupCreated, {
        'name': 'Weekend',
        'memberName': 'Alice',
        'type': 'food',
      });
      expect(old.state.icon, 'restaurant');
      expect(old.state.color, GroupColor.red);
    });

    test('the latest entry wins, from 0.6.0 or from this version', () async {
      await look(a, alice, {'icon': 'pets', 'color': 'mint'});
      await syncInMemory(a, b);
      // A phone on 0.6.0 sets a kind later.
      await look(b, bob, {'type': 'food'});
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        expect(s.icon, 'restaurant');
        expect(s.color, GroupColor.red);
      }
      await look(a, alice, {'icon': 'hiking'});
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        expect(s.icon, 'hiking');
        expect(s.color, GroupColor.fromId(a.groupId));
      }
    });

    test('this version writes no kind', () async {
      final dir = await Directory.systemTemp.createTemp('teili_icon');
      addTearDown(() => dir.delete(recursive: true));
      final app = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
        backgroundSync: false,
      )..me = alice;
      final g = await app.createGroup('Lisbon', 'EUR', icon: 'beach_access');
      await app.styleGroup(g, 'hiking', GroupColor.sky);
      for (final e in g.events) {
        expect(e.body.containsKey('type'), isFalse, reason: '${e.type}');
      }
      // Only the part that changed is listed, the whole look is still there
      // for 0.6.0.
      await app.styleGroup(g, 'pets', GroupColor.sky);
      expect(g.events.last.body, {
        'icon': 'pets',
        'color': 'sky',
        'changed': ['icon'],
      });
      await app.styleGroup(g, 'pets', null);
      expect(g.events.last.body, {
        'icon': 'pets',
        'changed': ['color'],
      });
    });

    test('a new group carries its icon in the creation entry', () async {
      final dir = await Directory.systemTemp.createTemp('teili_icon');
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
        icon: 'beach_access',
        color: GroupColor.pink,
      );
      expect(g.state.icon, 'beach_access');
      expect(g.state.color, GroupColor.pink);
      expect(
        g.events.map((e) => e.type),
        isNot(contains(EventType.groupStyled)),
      );
      // A later change still wins, and unchanged it writes nothing.
      await app.styleGroup(g, null, null);
      expect(g.state.pickedIcon, isNull);
      expect(g.state.icon, automaticIcon('Lisbon'));
      final count = g.events.length;
      await app.styleGroup(g, null, null);
      expect(g.events.length, count);
    });

    test('a new name changes the automatic icon, never a chosen one', () async {
      await a.append(alice, EventType.groupRenamed, {'name': 'Pizza night'});
      expect(a.state.icon, 'local_pizza');
      await look(a, alice, {'icon': 'pets'});
      await a.append(alice, EventType.groupRenamed, {'name': 'Ski trip'});
      expect(a.state.icon, 'pets');
      await look(a, alice, {
        'changed': ['icon'],
      });
      expect(a.state.icon, 'downhill_skiing');
    });

    test('an icon and a colour set at the same time both stay', () async {
      await look(a, alice, {
        'icon': 'local_pizza',
        'changed': ['icon'],
      });
      await look(b, bob, {
        'color': 'blue',
        'changed': ['color'],
      });
      // Both orders of arriving, and a third phone that gets them reversed.
      await a.merge(b.events);
      await b.merge(a.events);
      final c = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
      await c.merge(a.events.toList().reversed);
      for (final s in [a.state, b.state, c.state]) {
        expect(s.icon, 'local_pizza');
        expect(s.color, GroupColor.blue);
      }
    });

    test('the same part set at the same time ends the same', () async {
      await look(a, alice, {
        'color': 'green',
        'changed': ['color'],
      });
      await look(b, bob, {
        'color': 'purple',
        'changed': ['color'],
      });
      await syncInMemory(a, b);
      expect(a.state.color, b.state.color);
      expect([GroupColor.green, GroupColor.purple], contains(a.state.color));
      expect(a.state.pickedIcon, isNull);
    });

    test('0.6.0 changing the colour keeps a chosen icon', () async {
      await look(a, alice, {
        'icon': 'local_pizza',
        'color': 'mint',
        'changed': ['icon', 'color'],
      });
      await syncInMemory(a, b);
      // 0.6.0 shows the group as Other and writes that with its colour.
      await look(b, bob, {'type': 'other', 'color': 'blue'});
      await syncInMemory(a, b);
      for (final s in [a.state, b.state]) {
        expect(s.icon, 'local_pizza');
        expect(s.color, GroupColor.blue);
      }
      // A real kind still sets its icon.
      await look(b, bob, {'type': 'travel', 'color': 'blue'});
      expect(b.state.icon, 'flight');
    });

    test('automatic again after a chosen icon or colour', () async {
      await look(a, alice, {
        'icon': 'pets',
        'color': 'mint',
        'changed': ['icon', 'color'],
      });
      await look(a, alice, {
        'color': 'mint',
        'changed': ['icon'],
      });
      expect(a.state.pickedIcon, isNull);
      expect(a.state.color, GroupColor.mint);
      await look(a, alice, {
        'changed': ['color'],
      });
      expect(a.state.pickedColor, isNull);
      expect(a.state.color, GroupColor.fromId(a.groupId));
    });

    test('an icon that was taken out counts as automatic', () async {
      await look(a, alice, {
        'icon': 'flutter_dash',
        'changed': ['icon'],
      });
      expect(groupIconNamed('flutter_dash'), isNull);
      expect(a.state.pickedIcon, isNull);
      expect(a.state.icon, automaticIcon('Trip'));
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

    test('a version without the new colours knows none of them', () {
      final older = GroupColor.values.take(8).map((c) => c.name).toSet();
      for (final c in GroupColor.values.skip(8)) {
        expect(older, isNot(contains(c.name)));
      }
      expect(GroupColor.named('ultraviolet'), isNull);
    });

    test('the picker shows every colour once, Slate and Sand last', () {
      expect(GroupColor.pickerOrder.toSet(), GroupColor.values.toSet());
      expect(GroupColor.pickerOrder, hasLength(GroupColor.values.length));
      expect(GroupColor.pickerOrder.skip(12), [
        GroupColor.slate,
        GroupColor.sand,
      ]);
    });

    test(
      'existing groups get the automatic icon and a colour from their id',
      () async {
        expect(a.state.pickedIcon, isNull);
        expect(a.state.color, GroupColor.fromId(a.groupId));
        expect(b.state.color, a.state.color);
        final ids = [for (var i = 0; i < 40; i++) 'group-$i'];
        expect(
          {for (final id in ids) GroupColor.fromId(id)}.length,
          greaterThan(4),
        );
      },
    );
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
