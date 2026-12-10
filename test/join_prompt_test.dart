import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';

void main() {
  test('newcomers can be added to bills from before they joined', () async {
    final alice = await Identity.generate();
    final bob = await Identity.generate();
    final a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    await a.append(alice, EventType.expenseAdded, {
      'expenseId': 'hotel',
      'title': 'Hotel',
      'amount': 9000,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex],
      'date': 1,
    });
    final b = GroupReplica(groupId: a.groupId, groupKey: a.groupKey);
    await b.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: a.maxLamport + 1);
    await a.merge(b.events);

    final bobMember = a.state.members[bob.publicKeyHex]!;
    expect(bobMember.invitedBy, alice.publicKeyHex);
    expect(a.state.earlierBillsWithout(bob.publicKeyHex).single.id, 'hotel');

    // A bill added after the join is not "earlier".
    await a.append(alice, EventType.expenseAdded, {
      'expenseId': 'taxi',
      'title': 'Taxi',
      'amount': 2000,
      'payer': alice.publicKeyHex,
      'participants': [alice.publicKeyHex],
      'date': 2,
    });
    expect(a.state.earlierBillsWithout(bob.publicKeyHex).map((e) => e.id), [
      'hotel',
    ]);

    // Re-split the hotel to include Bob.
    await a.append(alice, EventType.expenseEdited, {
      'expenseId': 'hotel',
      'participants': [alice.publicKeyHex, bob.publicKeyHex]..sort(),
    });
    expect(a.state.earlierBillsWithout(bob.publicKeyHex), isEmpty);
    expect(a.state.balances[bob.publicKeyHex], -4500);

    // The local "already asked" marker survives a save and reload.
    a.handledJoinPrompts.add('x');
    expect(GroupReplica.fromJson(a.toJson()).handledJoinPrompts, contains('x'));
  });
}
