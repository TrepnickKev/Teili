import 'group_replica.dart';
import 'group_state.dart';

/// Spending in one stretch of time, a day or a month.
class SpendingPeriod {
  const SpendingPeriod(this.start, this.amount);

  /// The first day of the stretch, local time.
  final DateTime start;

  /// Minor units of the group currency.
  final int amount;
}

/// One category's part of the spending. [category] is null for the bills
/// filed under none.
class CategorySpending {
  const CategorySpending(this.category, this.amount, this.bills);
  final Category? category;
  final int amount;
  final int bills;
}

/// One person's part: what their share of the bills came to and what they
/// paid for the group.
class PersonSpending {
  const PersonSpending(this.member, this.share, this.paid);
  final String member;
  final int share;
  final int paid;
}

/// What the Statistics tab of a group shows, worked out on the phone from
/// the bills. Payments between members are not spending and do not count,
/// the same as for the total in the header. Deleted bills are left out and
/// edited ones count as they are now.
///
/// Bills dated more than [plausibleYears] from today, such as one without
/// a date from a broken phone, which reads as 1970, would stretch the
/// chart over decades. They count in the total, the categories, the people
/// and the number of bills, but not in [periods], [average] and [topDay].
/// [unusualDates] tells how many were left out.
class GroupSpending {
  const GroupSpending._({
    required this.total,
    required this.bills,
    required this.byMonth,
    required this.periods,
    required this.byCategory,
    required this.byPerson,
    required this.topDay,
    required this.average,
    required this.unusualDates,
  });

  /// How many bills are dated more than [plausibleYears] from today and
  /// left out of [periods], [average] and [topDay].
  final int unusualDates;

  /// Bills further from today than this are left out of the chart.
  static const plausibleYears = 10;

  // DateTime takes no more than 8.64e15 ms either side of 1970.
  static const _maxMillis = 8640000000000000;

  /// The spending per day, or per month when [byMonth], of the bills with
  /// a plausible date, over every
  /// calendar day or month from the first bill to the last, both included,
  /// also those without spending. Rounded to the minor unit, 0 without
  /// bills.
  final int average;

  /// The day with the most spending, the later one on a tie, null without
  /// bills. Always a day, also when [periods] are months.
  final SpendingPeriod? topDay;

  /// All bills together, in minor units.
  final int total;

  /// How many bills there are.
  final int bills;

  /// Whether [periods] are months rather than days.
  final bool byMonth;

  /// Spending per day, or per month for groups that run over more than
  /// [daysShown] days, from the first bill to the last with the empty ones
  /// in between.
  final List<SpendingPeriod> periods;

  /// Per category, the largest first, adding up to [total].
  final List<CategorySpending> byCategory;

  /// Per person, the largest share first. Shares add up to [total], and so
  /// does what everyone paid.
  final List<PersonSpending> byPerson;

  /// Up to this many days are shown one by one, longer groups by month.
  static const daysShown = 31;

  /// [now] is in ms since 1970, the app's clock when left out.
  factory GroupSpending.of(GroupState s, {int? now}) {
    final bills = s.bills;
    final today = DateTime.fromMillisecondsSinceEpoch(
      now ?? GroupReplica.now(),
    );
    // Exactly [plausibleYears] away still counts.
    final earliest = DateTime(
      today.year - plausibleYears,
      today.month,
      today.day,
    );
    final latest = DateTime(
      today.year + plausibleYears,
      today.month,
      today.day,
    );
    var total = 0;
    var unusual = 0;
    var dated = 0;
    final byDay = <DateTime, int>{};
    final byCategory = <String?, (int, int)>{};
    final shares = <String, int>{};
    final paid = <String, int>{};
    for (final b in bills) {
      total += b.amount;
      final d = b.date.abs() > _maxMillis
          ? null
          : DateTime.fromMillisecondsSinceEpoch(b.date);
      final day = d == null ? null : DateTime(d.year, d.month, d.day);
      if (day == null || day.isBefore(earliest) || day.isAfter(latest)) {
        unusual++;
      } else {
        dated += b.amount;
        byDay[day] = (byDay[day] ?? 0) + b.amount;
      }
      final cat = s.categoryOf(b)?.id;
      final (sum, n) = byCategory[cat] ?? (0, 0);
      byCategory[cat] = (sum + b.amount, n + 1);
      paid[b.payer] = (paid[b.payer] ?? 0) + b.amount;
      b.splitInput.shares.forEach((who, share) {
        shares[who] = (shares[who] ?? 0) + share;
      });
    }

    SpendingPeriod? top;
    byDay.forEach((day, amount) {
      if (top == null ||
          amount > top!.amount ||
          (amount == top!.amount && day.isAfter(top!.start))) {
        top = SpendingPeriod(day, amount);
      }
    });

    final periods = <SpendingPeriod>[];
    var byMonth = false;
    var average = 0;
    if (byDay.isNotEmpty) {
      final first = byDay.keys.reduce((a, b) => a.isBefore(b) ? a : b);
      final last = byDay.keys.reduce((a, b) => a.isAfter(b) ? a : b);
      // Counted in calendar days, so a change to or from summer time does
      // not add or drop one.
      final days =
          DateTime.utc(last.year, last.month, last.day)
              .difference(DateTime.utc(first.year, first.month, first.day))
              .inDays +
          1;
      byMonth = days > daysShown;
      if (byMonth) {
        final months = <DateTime, int>{};
        byDay.forEach((day, amount) {
          final m = DateTime(day.year, day.month);
          months[m] = (months[m] ?? 0) + amount;
        });
        for (
          var m = DateTime(first.year, first.month);
          !m.isAfter(last);
          m = DateTime(m.year, m.month + 1)
        ) {
          periods.add(SpendingPeriod(m, months[m] ?? 0));
        }
      } else {
        for (var i = 0; i < days; i++) {
          final day = DateTime(first.year, first.month, first.day + i);
          periods.add(SpendingPeriod(day, byDay[day] ?? 0));
        }
      }
    }

    // The periods run over every day or month from the first bill to the
    // last, so their number is what the spending is spread over.
    if (periods.isNotEmpty) average = (dated / periods.length).round();

    final categories =
        [
          for (final MapEntry(:key, :value) in byCategory.entries)
            CategorySpending(s.category(key), value.$1, value.$2),
        ]..sort((a, b) {
          if (a.amount != b.amount) return b.amount.compareTo(a.amount);
          // Bills without a category last among equals, then by name.
          if (a.category == null) return 1;
          if (b.category == null) return -1;
          return categoryKey(a.category!.name)
              .compareTo(categoryKey(b.category!.name));
        });

    final people =
        [
          for (final id in {...shares.keys, ...paid.keys})
            PersonSpending(id, shares[id] ?? 0, paid[id] ?? 0),
        ]..sort((a, b) {
          if (a.share != b.share) return b.share.compareTo(a.share);
          if (a.paid != b.paid) return b.paid.compareTo(a.paid);
          return a.member.compareTo(b.member);
        });

    return GroupSpending._(
      total: total,
      bills: bills.length,
      byMonth: byMonth,
      periods: periods,
      byCategory: categories,
      byPerson: people,
      topDay: top,
      average: average,
      unusualDates: unusual,
    );
  }
}
