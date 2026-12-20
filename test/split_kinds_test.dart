import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/split.dart';
import 'package:teili/l10n/app_localizations_de.dart';
import 'package:teili/l10n/app_localizations_en.dart';
import 'package:teili/state/app_controller.dart' show splitBody;
import 'package:teili/ui/activity_text.dart' show billSplitText;
import 'package:teili/ui/format.dart';
import 'package:teili/ui/home_screen.dart' show amountYouOwe;

import 'replica_test.dart' show syncInMemory;

void main() {
  group('arithmetic', () {
    test('shares split by weight, leftovers to the largest remainder', () {
      // 1000 cents by 1, 1 and 1 share: ties go by id.
      expect(weightedShares(1000, {'c': 1000, 'b': 1000, 'a': 1000}), {
        'a': 334,
        'b': 333,
        'c': 333,
      });
      // 1001 cents by 1.5, 1 and 0.5 shares: 500.5, 333.67, 166.83.
      expect(weightedShares(1001, {'a': 1500, 'b': 1000, 'c': 500}), {
        'a': 500,
        'b': 334,
        'c': 167,
      });
      for (final amount in [1, 7, 999, 123457]) {
        final s = weightedShares(amount, {'x': 1, 'y': 2500, 'z': 333});
        expect(s.values.reduce((a, b) => a + b), amount);
      }
    });

    test('percentages for older versions add up to 100 % and skip none', () {
      final p = approximatePercentages({'a': 1000, 'b': 1000, 'c': 1000})!;
      expect(p.values.reduce((a, b) => a + b), fullShare);
      expect(p, {'a': 3334, 'b': 3333, 'c': 3333});
      // Someone with a sliver would get 0 % and the bill be refused there.
      expect(approximatePercentages({'a': 1, 'b': 100000000}), isNull);
    });

    test('shares are entered and shown with up to three decimals', () {
      expect(parseShare('1'), 1000);
      expect(parseShare('1,5'), 1500);
      expect(parseShare('0.25'), 250);
      expect(parseShare('1.2345'), isNull);
      expect(parseShare('x'), isNull);
      expect(formatShare(1000), '1');
      expect(formatShare(1500), '1.5');
      expect(formatShare(250), '0.25');
    });
  });

  group('bills', () {
    late Identity alice, bob, carol;
    late String a, b, c;
    late GroupReplica g;

    setUp(() async {
      alice = await Identity.generate();
      bob = await Identity.generate();
      carol = await Identity.generate();
      a = alice.publicKeyHex;
      b = bob.publicKeyHex;
      c = carol.publicKeyHex;
      g = await GroupReplica.found(
        creator: alice,
        name: 'Trip',
        creatorName: 'Alice',
      );
      for (final (who, name) in [(bob, 'Bob'), (carol, 'Carol')]) {
        await g.append(who, EventType.memberJoined, {
          'name': name,
          'invitedBy': a,
        }, minLamport: g.maxLamport + 1);
      }
    });

    Future<void> add(
      String id,
      Map<String, Object?> split, {
      int amount = 10000,
    }) => g.append(alice, EventType.expenseAdded, {
      'expenseId': id,
      'title': id,
      'amount': amount,
      'payer': a,
      'participants': [a, b, c]..sort(),
      'date': 1,
      ...split,
    });

    Future<void> edit(String id, Map<String, Object?> changes) =>
        g.append(alice, EventType.expenseEdited, {'expenseId': id, ...changes});

    test('a bill split unequally counts the exact amounts', () async {
      await add('hotel', splitBody(exactAmounts: {a: 2000, b: 5000, c: 3000}));
      final e = g.state.expense('hotel')!;
      expect(e.splitKind, SplitKind.exact);
      expect(g.state.balances, {a: 8000, b: -5000, c: -3000});
    });

    test('exact amounts that miss the total or a person are refused', () async {
      await add('short', {
        'amounts': {a: 2000, b: 5000, c: 2999},
      });
      await add('missing', {
        'amounts': {a: 5000, b: 5000},
      });
      await add('zero', {
        'amounts': {a: 5000, b: 5000, c: 0},
      });
      expect(g.state.expenses, isEmpty);
      expect(g.state.ignored.length, 3);
    });

    test('a bill split by shares counts in proportion', () async {
      await add(
        'taxi',
        splitBody(weights: {a: 2000, b: 1000, c: 1000}),
        amount: 1001,
      );
      expect(g.state.expense('taxi')!.splitKind, SplitKind.shares);
      // 500.5, 250.25 and 250.25: the extra cent goes to the largest
      // remainder, Alice.
      expect(g.state.balances, {a: 1001 - 501, b: -250, c: -250});
    });

    test('older versions read the percentages and land within cents', () async {
      final body = splitBody(exactAmounts: {a: 2000, b: 5001, c: 2999});
      await add('hotel', body);
      // An older version skips the keys it doesn't know and splits by these.
      final percentages = body['percentages']! as Map<String, int>;
      expect(percentages.values.reduce((x, y) => x + y), fullShare);
      final shares = percentageShares(10000, percentages);
      for (final (who, exact) in [(a, 2000), (b, 5001), (c, 2999)]) {
        expect((shares[who]! - exact).abs(), lessThanOrEqualTo(1));
      }
    });

    test('a bill read as 0.3.0 does lands within a few cents', () async {
      // 0.3.0 knows only percentages and leaves out the keys it doesn't
      // know, so it reads the same bill without them.
      for (final (amount, body) in [
        (100000, splitBody(exactAmounts: {a: 33333, b: 50001, c: 16666})),
        (123457, splitBody(weights: {a: 1500, b: 250, c: 1000})),
      ]) {
        final id = 'new$amount';
        await add(id, body, amount: amount);
        final old = {...body}
          ..remove('amounts')
          ..remove('shares');
        await add('old$amount', old, amount: amount);
        final now = g.state.expense(id)!.splitInput.shares;
        final then = g.state.expense('old$amount')!;
        expect(then.splitKind, SplitKind.percentage);
        final thenShares = then.splitInput.shares;
        expect(thenShares.values.reduce((x, y) => x + y), amount);
        for (final who in [a, b, c]) {
          // At most 1/10000 of the bill per person, 10 cents at 1000 EUR.
          expect(
            (thenShares[who]! - now[who]!).abs(),
            lessThanOrEqualTo(amount ~/ fullShare),
          );
        }
      }
    });

    test('an edit keeps the split unless it says otherwise', () async {
      await add('hotel', splitBody(exactAmounts: {a: 2000, b: 5000, c: 3000}));
      await add('taxi', splitBody(weights: {a: 2000, b: 1000, c: 1000}));
      // A new title keeps both.
      await edit('hotel', {'title': 'Hotel'});
      await edit('taxi', {'title': 'Taxi'});
      expect(g.state.expense('hotel')!.exactAmounts, {
        a: 2000,
        b: 5000,
        c: 3000,
      });
      expect(g.state.expense('taxi')!.weights, {a: 2000, b: 1000, c: 1000});
      // A new amount keeps the shares, but exact amounts no longer fit.
      await edit('taxi', {'amount': 4000});
      expect(g.state.balances[b], -1000 + 0 + -5000 + 0);
      await edit('hotel', {'amount': 9000});
      expect(g.state.expense('hotel')!.splitKind, SplitKind.equal);
      // Switching how it is split, as the app sends it.
      await edit('hotel', {
        'amount': 9000,
        ...splitBody(weights: {a: 1000, b: 1000, c: 1000}),
      });
      expect(g.state.expense('hotel')!.splitKind, SplitKind.shares);
      await edit('hotel', {
        ...splitBody(exactAmounts: {a: 1000, b: 4000, c: 4000}),
      });
      expect(g.state.expense('hotel')!.exactAmounts, {
        a: 1000,
        b: 4000,
        c: 4000,
      });
      // An older version's edit always says percentages, and wins.
      await edit('hotel', {
        'title': 'Hotel',
        'percentages': {a: 5000, b: 2500, c: 2500},
      });
      final e = g.state.expense('hotel')!;
      expect(e.splitKind, SplitKind.percentage);
      expect(e.exactAmounts, isNull);
      // Back to equal, as the app sends it.
      await edit('hotel', splitBody());
      expect(g.state.expense('hotel')!.splitKind, SplitKind.equal);
    });

    test('two phones get the same amounts whatever the order', () async {
      final other = GroupReplica(groupId: g.groupId, groupKey: g.groupKey);
      await syncInMemory(g, other);
      await add('hotel', splitBody(exactAmounts: {a: 2000, b: 5000, c: 3000}));
      await other.append(bob, EventType.expenseAdded, {
        'expenseId': 'taxi',
        'title': 'taxi',
        'amount': 1001,
        'payer': b,
        'participants': [a, b, c]..sort(),
        'date': 2,
        ...splitBody(weights: {a: 1500, b: 1000, c: 500}),
      }, minLamport: g.maxLamport);
      await syncInMemory(g, other);
      expect(other.state.balances, g.state.balances);
      expect(g.state.balances.values.reduce((x, y) => x + y), 0);
    });

    test('the bill line names the split, or the one person', () async {
      final en = AppLocalizationsEn();
      final de = AppLocalizationsDe();
      await add('hotel', splitBody(exactAmounts: {a: 2000, b: 5000, c: 3000}));
      await add('taxi', splitBody(weights: {a: 2000, b: 1000, c: 1000}));
      await g.append(alice, EventType.expenseAdded, {
        'expenseId': 'gift',
        'title': 'gift',
        'amount': 500,
        'payer': a,
        'participants': [b],
        'date': 3,
      });
      final s = g.state;
      expect(billSplitText(s.expense('hotel')!, s, en), 'split unequally');
      expect(billSplitText(s.expense('taxi')!, s, en), 'split by shares');
      expect(billSplitText(s.expense('hotel')!, s, de), 'ungleich aufgeteilt');
      expect(
        billSplitText(s.expense('taxi')!, s, de),
        'nach Anteilen aufgeteilt',
      );
      expect(billSplitText(s.expense('gift')!, s, en), 'for Bob');
    });

    test('the badge shows what you owe, and nothing when owed', () async {
      await add('hotel', splitBody(exactAmounts: {a: 2000, b: 5000, c: 3000}));
      expect(amountYouOwe(g.state, b), 5000);
      expect(amountYouOwe(g.state, a), 0);
      expect(amountYouOwe(g.state, 'stranger'), 0);
    });
  });
}
