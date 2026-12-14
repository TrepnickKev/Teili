import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/ui/add_expense_screen.dart' show billHistory;

void main() {
  late Identity alice, bob, carol;
  late GroupReplica g;
  setUp(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    carol = await Identity.generate();
    g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    for (final (who, name) in [(bob, 'Bob'), (carol, 'Carol')]) {
      await g.append(who, EventType.memberJoined, {
        'name': name,
        'invitedBy': alice.publicKeyHex,
      }, minLamport: g.maxLamport + 1);
    }
    // Alice pays 90.00 for all three: Bob and Carol owe her 30.00 each.
    await g.append(alice, EventType.expenseAdded, {
      'expenseId': 'dinner',
      'title': 'Dinner',
      'amount': 9000,
      'payer': alice.publicKeyHex,
      'participants': [
        alice.publicKeyHex,
        bob.publicKeyHex,
        carol.publicKeyHex,
      ],
      'date': 1,
    });
  });

  Future<PaymentResult> pay(String id, Identity from, int amount) async {
    await g.append(from, EventType.expenseAdded, {
      'expenseId': id,
      'title': '',
      'amount': amount,
      'payer': from.publicKeyHex,
      'participants': [alice.publicKeyHex],
      'date': 2,
      'settlement': true,
    });
    final s = g.state;
    return s.paymentKind(s.expense(id)!);
  }

  test('only a payment of the full amount counts as settled up', () async {
    expect(await pay('bob', bob, 3000), (kind: PaymentKind.settled, open: 0));
    expect(await pay('carol1', carol, 1000), (
      kind: PaymentKind.partial,
      open: 2000,
    ));
    expect(await pay('carol2', carol, 2000), (
      kind: PaymentKind.settled,
      open: 0,
    ));
    // Bob owes nothing any more, so another payment settles nothing.
    expect(await pay('bob2', bob, 500), (kind: PaymentKind.other, open: 0));
    // Earlier payments keep their meaning when later ones arrive.
    final s = g.state;
    expect(s.paymentKind(s.expense('carol1')!).kind, PaymentKind.partial);
    expect(s.paymentKind(s.expense('bob')!).kind, PaymentKind.settled);
  });

  test('paying more than owed is not settled up', () async {
    expect(await pay('carol', carol, 5000), (kind: PaymentKind.other, open: 0));
  });

  test(
    'a full payment to one of two people owed is settled up with them',
    () async {
      // Carol also pays 90.00 for all three, so Bob owes Alice 30.00 and
      // Carol 30.00.
      await g.append(carol, EventType.expenseAdded, {
        'expenseId': 'museum',
        'title': 'Museum',
        'amount': 9000,
        'payer': carol.publicKeyHex,
        'participants': [
          alice.publicKeyHex,
          bob.publicKeyHex,
          carol.publicKeyHex,
        ],
        'date': 1,
      });
      expect(await pay('bob1', bob, 2000), (
        kind: PaymentKind.partial,
        open: 1000,
      ));
      expect(await pay('bob2', bob, 1000), (
        kind: PaymentKind.settled,
        open: 0,
      ));
      expect(g.state.balances[bob.publicKeyHex], -3000);
    },
  );

  testWidgets('a bill history lists the latest change first', (t) async {
    await t.runAsync(() async {
      for (final amount in [9500, 9900]) {
        await g.append(alice, EventType.expenseEdited, {
          'expenseId': 'dinner',
          'amount': amount,
        });
      }
    });
    late List<Widget> rows;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            rows = billHistory(
              context,
              g.state,
              'dinner',
              AppLocalizations.of(context)!,
            );
            return Scaffold(body: ListView(children: rows));
          },
        ),
      ),
    );
    final texts = [
      for (final r in rows.whereType<ListTile>())
        ((r.title as Text).data ?? ''),
    ];
    expect(texts, hasLength(3));
    expect(texts.first, contains('99.00'));
    expect(texts[1], contains('95.00'));
    expect(texts.last, contains('added'));
  });
}
