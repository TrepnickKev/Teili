/// Bill-splitting arithmetic. All amounts are integers in minor units
/// (e.g. cents) so every phone gets the exact same numbers.
library;

/// Splits [amount] equally among [participants]. Leftover minor units go one
/// each to the participants in sorted order, so the shares always add up to
/// [amount] and every phone assigns them the same way.
Map<String, int> equalShares(int amount, Iterable<String> participants) {
  final people = participants.toSet().toList()..sort();
  if (people.isEmpty) return {};
  final base = amount ~/ people.length;
  final rest = amount - base * people.length;
  return {
    for (var i = 0; i < people.length; i++)
      people[i]: base + (i < rest ? 1 : 0),
  };
}

/// Total of a percentage split: shares are hundredths of a percent, so
/// 50 % is 5000 and all shares of a bill add up to 10000.
const fullShare = 10000;

/// Splits [amount] by [percentages] (hundredths of a percent, summing to
/// [fullShare]). Each participant gets the rounded-down amount, and the
/// leftover minor units go one each to the largest remainders (ties by id),
/// so the shares add up to [amount] on every phone.
Map<String, int> percentageShares(int amount, Map<String, int> percentages) {
  final people = percentages.keys.toList()..sort();
  final out = <String, int>{};
  final remainders = <String, int>{};
  var given = 0;
  for (final p in people) {
    final exact = amount * percentages[p]!;
    out[p] = exact ~/ fullShare;
    remainders[p] = exact % fullShare;
    given += out[p]!;
  }
  final byRemainder = [...people]
    ..sort((a, b) {
      final c = remainders[b]!.compareTo(remainders[a]!);
      return c != 0 ? c : a.compareTo(b);
    });
  for (var i = 0; given < amount; i++, given++) {
    final p = byRemainder[i % byRemainder.length];
    out[p] = out[p]! + 1;
  }
  return out;
}

/// A bill as far as the maths is concerned.
class SplitInput {
  const SplitInput({
    required this.amount,
    required this.payer,
    required this.participants,
    this.percentages,
  });
  final int amount;
  final String payer;
  final List<String> participants;

  /// Hundredths of a percent per participant, or null for an equal split.
  final Map<String, int>? percentages;

  Map<String, int> get shares => percentages == null
      ? equalShares(amount, participants)
      : percentageShares(amount, percentages!);
}

/// Net balance per member: positive = is owed money, negative = owes money.
/// Always sums to zero.
Map<String, int> netBalances(
  Iterable<SplitInput> bills, {
  Iterable<String> members = const [],
}) {
  final out = {for (final m in members) m: 0};
  for (final b in bills) {
    out[b.payer] = (out[b.payer] ?? 0) + b.amount;
    b.shares.forEach((who, share) {
      out[who] = (out[who] ?? 0) - share;
    });
  }
  return out;
}

class Transfer {
  const Transfer(this.from, this.to, this.amount);
  final String from;
  final String to;
  final int amount;

  @override
  bool operator ==(Object other) =>
      other is Transfer &&
      other.from == from &&
      other.to == to &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(from, to, amount);

  @override
  String toString() => '$from -> $to: $amount';
}

/// Suggests who pays whom to settle everything: repeatedly matches the
/// biggest debtor with the biggest creditor. Needs at most n-1 transfers.
/// Ties break by member id so the suggestion is the same on every phone.
List<Transfer> settleUp(Map<String, int> balances) {
  int byAmountThenId(MapEntry<String, int> a, MapEntry<String, int> b) {
    final c = b.value.compareTo(a.value);
    return c != 0 ? c : a.key.compareTo(b.key);
  }

  final creditors = [
    for (final e in balances.entries)
      if (e.value > 0) MapEntry(e.key, e.value),
  ];
  final debtors = [
    for (final e in balances.entries)
      if (e.value < 0) MapEntry(e.key, -e.value),
  ];
  final transfers = <Transfer>[];
  while (creditors.isNotEmpty && debtors.isNotEmpty) {
    creditors.sort(byAmountThenId);
    debtors.sort(byAmountThenId);
    final c = creditors.first;
    final d = debtors.first;
    final amount = c.value < d.value ? c.value : d.value;
    transfers.add(Transfer(d.key, c.key, amount));
    creditors[0] = MapEntry(c.key, c.value - amount);
    debtors[0] = MapEntry(d.key, d.value - amount);
    creditors.removeWhere((e) => e.value == 0);
    debtors.removeWhere((e) => e.value == 0);
  }
  return transfers;
}
