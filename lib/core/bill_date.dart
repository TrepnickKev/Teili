/// Bill dates, and the times of events, come from the members' phones and
/// may be anything: a phone with a wrong clock, a broken or older version,
/// or a bill without a date, which reads as 1970. These helpers keep such a
/// date from stretching a range over decades or crashing a screen. They
/// only read, the stored date stays as it is.
library;

/// DateTime holds no more than 8.64e15 ms either side of 1970.
const maxDateMillis = 8640000000000000;

/// Bills further from today than this are left out of date ranges, the
/// chart and the averages.
const plausibleYears = 10;

/// The local time of [ms], or null when DateTime cannot hold it.
DateTime? readableTime(int ms) =>
    ms.abs() > maxDateMillis ? null : DateTime.fromMillisecondsSinceEpoch(ms);

/// The local time of [ms], held to the earliest or latest time DateTime
/// can hold, so it shows and sorts without throwing.
DateTime safeTime(int ms) => DateTime.fromMillisecondsSinceEpoch(
  ms.clamp(-maxDateMillis, maxDateMillis),
);

/// Whether [ms] falls on a local day no more than [plausibleYears] before
/// or after the day of [now]. Exactly [plausibleYears] away still counts.
bool isPlausibleDate(int ms, DateTime now) {
  final t = readableTime(ms);
  if (t == null) return false;
  final day = DateTime(t.year, t.month, t.day);
  return !day.isBefore(
        DateTime(now.year - plausibleYears, now.month, now.day),
      ) &&
      !day.isAfter(DateTime(now.year + plausibleYears, now.month, now.day));
}
