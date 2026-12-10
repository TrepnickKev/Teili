import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';

void main() {
  late Identity alice, bob;
  late GroupReplica g;
  late String a, b;

  setUp(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    a = alice.publicKeyHex;
    b = bob.publicKeyHex;
    g = await GroupReplica.found(
      creator: alice,
      name: 'Flat',
      creatorName: 'Alice',
    );
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': a,
    }, minLamport: g.maxLamport + 1);
  });

  Future<void> addBill(String id, Map<String, Object?> extra) =>
      g.append(alice, EventType.expenseAdded, {
        'expenseId': id,
        'title': id,
        'amount': 10000,
        'payer': a,
        'participants': [a, b]..sort(),
        'date': 1,
        ...extra,
      });

  test('a bill split 30/70 is stored and balanced that way', () async {
    await addBill('rent', {
      'percentages': {a: 3000, b: 7000},
    });
    final e = g.state.expenses.single;
    expect(e.percentages, {a: 3000, b: 7000});
    expect(g.state.balances, {a: 7000, b: -7000});
  });

  test('percentages that do not add up to 100 are ignored', () async {
    await addBill('bad-total', {
      'percentages': {a: 3000, b: 6000},
    });
    await addBill('missing-person', {
      'percentages': {a: 10000},
    });
    await addBill('zero', {
      'percentages': {a: 10000, b: 0},
    });
    expect(g.state.expenses, isEmpty);
    expect(g.state.ignored.length, 3);
  });

  test('editing keeps percentages unless the people change', () async {
    await addBill('rent', {
      'percentages': {a: 3000, b: 7000},
    });
    await g.append(alice, EventType.expenseEdited, {
      'expenseId': 'rent',
      'amount': 20000,
    });
    expect(g.state.expenses.single.percentages, {a: 3000, b: 7000});
    expect(g.state.balances, {a: 14000, b: -14000});

    await g.append(alice, EventType.expenseEdited, {
      'expenseId': 'rent',
      'participants': [a, b]..sort(),
    });
    expect(g.state.expenses.single.percentages, isNull);
    expect(g.state.balances, {a: 10000, b: -10000});
  });

  test('bills split by percentage are not offered for newcomers', () async {
    final carol = await Identity.generate();
    await addBill('even', {});
    await addBill('rent', {
      'percentages': {a: 3000, b: 7000},
    });
    await g.append(carol, EventType.memberJoined, {
      'name': 'Carol',
      'invitedBy': a,
    }, minLamport: g.maxLamport + 1);
    expect(g.state.earlierBillsWithout(carol.publicKeyHex).map((e) => e.id), [
      'even',
    ]);
  });
}
