import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:tabkin/l10n/app_localizations.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';
import 'package:tabkin/ui/activity_text.dart';
import 'package:tabkin/ui/format.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  setUpAll(() => initializeDateFormatting('en'));

  test(
    'the group history lists every change with its author and date',
    () async {
      final alice = await Identity.generate();
      final bob = await Identity.generate();
      final a = alice.publicKeyHex;
      final b = bob.publicKeyHex;
      final g = await GroupReplica.found(
        creator: alice,
        name: 'Trip',
        creatorName: 'Alice',
      );
      await g.append(bob, EventType.memberJoined, {
        'name': 'Bob',
        'invitedBy': a,
      }, minLamport: g.maxLamport + 1);
      await g.append(alice, EventType.expenseAdded, {
        'expenseId': 'dinner',
        'title': 'Dinner',
        'amount': 4000,
        'payer': a,
        'participants': [a, b]..sort(),
        'date': DateTime(2026, 12, 9, 20).millisecondsSinceEpoch,
      });
      await g.append(bob, EventType.expenseEdited, {
        'expenseId': 'dinner',
        'amount': 4500,
        'payer': b,
        'date': DateTime(2026, 12, 8, 20).millisecondsSinceEpoch,
      });
      await g.append(alice, EventType.groupSettings, {'nostrRelays': []});
      await g.append(alice, EventType.expenseDeleted, {'expenseId': 'dinner'});

      final s = g.state;
      final lines = [for (final x in s.history) describeActivity(x, s, en)];
      expect(lines, [
        'Alice created the group',
        'Bob joined, invited by Alice',
        'Alice added Dinner (40.00 EUR)',
        'Bob edited Dinner: amount 40.00 to 45.00 EUR, paid by Bob, '
            'date ${formatDay(DateTime(2026, 12, 8), en)}',
        'Alice set sync to WLAN Only',
        'Alice deleted Dinner (45.00 EUR)',
      ]);
      expect(s.history.map((x) => x.author), [a, b, a, b, a, a]);
      expect(s.history.every((x) => x.timestamp > 0), isTrue);
      expect(s.historyOf('dinner').map((x) => x.type), [
        EventType.expenseAdded,
        EventType.expenseEdited,
        EventType.expenseDeleted,
      ]);
    },
  );

  test('days are named relative to today', () {
    final now = DateTime(2026, 12, 10, 16);
    expect(formatDay(DateTime(2026, 12, 10, 1), en, now: now), 'Today');
    expect(formatDay(DateTime(2026, 12, 9, 23), en, now: now), 'Yesterday');
    expect(formatDay(DateTime(2026, 12, 7), en, now: now), 'Mon, 7 Dec');
    expect(formatDay(DateTime(2025, 3, 1), en, now: now), 'Sat, 1 Mar 2025');
    expect(formatTime(DateTime(2026, 1, 1, 9, 5)), '09:05');
  });

  test('date ranges stay short', () {
    final d = DateTime(2026, 12, 10, 18);
    expect(formatDateRange(d, d, en), '10 Dec 2026');
    expect(formatDateRange(DateTime(2026, 12, 7), d, en), '7 – 10 Dec 2026');
    expect(
      formatDateRange(DateTime(2026, 11, 28), d, en),
      '28 Nov – 10 Dec 2026',
    );
    expect(
      formatDateRange(DateTime(2025, 12, 28), DateTime(2026, 1, 3), en),
      '28 Dec 2025 – 3 Jan 2026',
    );
    expect(formatDate(d, en), 'Thu, 10 Dec 2026');
  });

  test('a group knows the dates of its first and last bill', () async {
    final alice = await Identity.generate();
    final a = alice.publicKeyHex;
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    expect(g.state.billDateRange, isNull);
    for (final (id, day) in [('b', 9), ('a', 7), ('c', 10)]) {
      await g.append(alice, EventType.expenseAdded, {
        'expenseId': id,
        'title': id,
        'amount': 100,
        'payer': a,
        'participants': [a],
        'date': DateTime(2026, 12, day, 12).millisecondsSinceEpoch,
      });
    }
    final (first, last) = g.state.billDateRange!;
    expect(first, DateTime(2026, 12, 7, 12));
    expect(last, DateTime(2026, 12, 10, 12));
  });

  test('each join names the member who invited that time', () async {
    final alice = await Identity.generate();
    final bob = await Identity.generate();
    final carol = await Identity.generate();
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
    await g.append(carol, EventType.memberJoined, {
      'name': 'Carol',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
    await g.append(carol, EventType.memberLeft, {});
    await g.append(carol, EventType.memberJoined, {
      'name': 'Carol',
      'invitedBy': bob.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
    final s = g.state;
    final joins = [
      for (final a in s.history)
        if (a.type == EventType.memberJoined && a.author == carol.publicKeyHex)
          describeActivity(a, s, en),
    ];
    expect(joins, [
      'Carol joined, invited by Alice',
      'Carol joined, invited by Bob',
    ]);
  });
}
