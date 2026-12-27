import 'group_state.dart';

/// What the header of a group shows, in minor units of its currency.
class GroupStats {
  const GroupStats({
    required this.total,
    required this.today,
    required this.balance,
  });

  /// All bills together, without payments between members.
  final int total;

  /// The bills dated today.
  final int today;

  /// What [me] gets back (above 0) or owes (below 0).
  final int balance;

  /// The figures of [s] for [me] on the local day of [now].
  factory GroupStats.of(GroupState s, String me, DateTime now) {
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    var total = 0, today = 0;
    for (final b in s.bills) {
      total += b.amount;
      final date = readableTime(b.date);
      if (date != null && !date.isBefore(start) && date.isBefore(end)) {
        today += b.amount;
      }
    }
    return GroupStats(total: total, today: today, balance: s.balances[me] ?? 0);
  }
}
