import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/core/split.dart';

void main() {
  test('equal shares always add up and leftovers go in sorted order', () {
    final s = equalShares(1000, ['c', 'a', 'b']);
    expect(s, {'a': 334, 'b': 333, 'c': 333});
    expect(s.values.reduce((x, y) => x + y), 1000);
  });

  test(
    'percentage shares add up and rounding goes to the largest remainder',
    () {
      expect(percentageShares(10000, {'a': 5000, 'b': 2500, 'c': 2500}), {
        'a': 5000,
        'b': 2500,
        'c': 2500,
      });
      // 1001 cents at 50/25/25: 500.5, 250.25, 250.25. The extra cent goes to
      // the largest remainder.
      final s = percentageShares(1001, {'c': 2500, 'a': 5000, 'b': 2500});
      expect(s, {'a': 501, 'b': 250, 'c': 250});
      // Equal thirds of 100 cents: ties break by id.
      expect(percentageShares(100, {'b': 3333, 'a': 3333, 'c': 3334}), {
        'a': 33,
        'b': 33,
        'c': 34,
      });
      for (final amount in [1, 7, 999, 123457]) {
        final t = percentageShares(amount, {'x': 1, 'y': 3333, 'z': 6666});
        expect(t.values.reduce((x, y) => x + y), amount);
      }
    },
  );

  test('a bill split by percentage moves balances by those percentages', () {
    final b = netBalances([
      const SplitInput(
        amount: 8000,
        payer: 'a',
        participants: ['a', 'b'],
        percentages: {'a': 2500, 'b': 7500},
      ),
    ]);
    expect(b, {'a': 6000, 'b': -6000});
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
