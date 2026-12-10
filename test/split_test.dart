import 'package:flutter_test/flutter_test.dart';
import 'package:peer_split/core/split.dart';

void main() {
  test('equal shares always add up and leftovers go in sorted order', () {
    final s = equalShares(1000, ['c', 'a', 'b']);
    expect(s, {'a': 334, 'b': 333, 'c': 333});
    expect(s.values.reduce((x, y) => x + y), 1000);
  });

  test('net balances sum to zero', () {
    final b = netBalances(
      [
        const SplitInput(
          amount: 9000,
          payer: 'a',
          participants: ['a', 'b', 'c'],
        ),
        const SplitInput(
          amount: 3000,
          payer: 'b',
          participants: ['a', 'b', 'c'],
        ),
      ],
      members: ['a', 'b', 'c', 'd'],
    );
    expect(b, {'a': 5000, 'b': -1000, 'c': -4000, 'd': 0});
    expect(b.values.reduce((x, y) => x + y), 0);
  });

  test('settle up needs at most n-1 transfers and clears all balances', () {
    final balances = {'a': 5000, 'b': -1000, 'c': -4000};
    final t = settleUp(balances);
    expect(t, [const Transfer('c', 'a', 4000), const Transfer('b', 'a', 1000)]);
    final after = Map.of(balances);
    for (final x in t) {
      after[x.from] = after[x.from]! + x.amount;
      after[x.to] = after[x.to]! - x.amount;
    }
    expect(after.values.every((v) => v == 0), isTrue);
  });
}
