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
Map<String, int> percentageShares(int amount, Map<String, int> percentages) =>
    weightedShares(amount, percentages);

/// One share in [weightedShares] when splitting by shares: shares are kept
/// in thousandths, so 1 is 1000 and 1.5 is 1500.
const oneShare = 1000;

/// Splits [amount] in proportion to [weights], each above zero, the same
/// way as [percentageShares]. Each participant gets the rounded-down
/// amount, and the leftover minor units go one each to the largest
/// remainders (ties by id), so the parts add up to [amount] on every phone.
Map<String, int> weightedShares(int amount, Map<String, int> weights) {
  final people = weights.keys.toList()..sort();
  final total = weights.values.fold(0, (a, w) => a + w);
  if (people.isEmpty || total <= 0) return {};
  final out = <String, int>{};
  final remainders = <String, int>{};
  var given = 0;
  for (final p in people) {
    final exact = amount * weights[p]!;
    out[p] = exact ~/ total;
    remainders[p] = exact % total;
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

/// How a bill is divided among its participants.
enum SplitKind { equal, percentage, exact, shares }

/// A bill as far as the maths is concerned. At most one of [percentages],
/// [exactAmounts] and [weights] is set. None means an equal split.
class SplitInput {
  const SplitInput({
    required this.amount,
    required this.payer,
    required this.participants,
    this.percentages,
    this.exactAmounts,
    this.weights,
  });
  final int amount;
  final String payer;
  final List<String> participants;

  /// Hundredths of a percent per participant.
  final Map<String, int>? percentages;

  /// Minor units per participant, adding up to [amount].
  final Map<String, int>? exactAmounts;

  /// Thousandths of a share per participant, see [oneShare].
  final Map<String, int>? weights;

  Map<String, int> get shares {
    if (exactAmounts != null) return exactAmounts!;
    if (weights != null) return weightedShares(amount, weights!);
    if (percentages != null) return percentageShares(amount, percentages!);
    return equalShares(amount, participants);
  }
}

/// Percentages as close as they get to [weights], each at least 1 and all
/// adding up to [fullShare]. Sent along with exact amounts and shares, so
/// versions of Teili that only know percentages still count such a bill,
/// within a few cents. Null when someone would get nothing.
Map<String, int>? approximatePercentages(Map<String, int> weights) {
  final out = weightedShares(fullShare, weights);
  if (out.length != weights.length || out.values.any((p) => p <= 0)) {
    return null;
  }
  return out;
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
