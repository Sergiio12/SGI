// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Calendar-day arithmetic that does not drift across daylight saving time.
///
/// `DateTime.difference(...).inDays` measures 24-hour periods, so a spring
/// forward change turns 7 calendar days into 6 days 23 hours. These helpers
/// compare the date fields in UTC instead.
int calendarDaysBetween(DateTime from, DateTime to) {
  final start = DateTime.utc(from.year, from.month, from.day);
  final end = DateTime.utc(to.year, to.month, to.day);
  return end.difference(start).inDays;
}

/// Adds whole calendar days while keeping the original wall-clock time.
DateTime addCalendarDays(DateTime from, int days) {
  if (from.isUtc) {
    return DateTime.utc(
      from.year,
      from.month,
      from.day + days,
      from.hour,
      from.minute,
      from.second,
      from.millisecond,
      from.microsecond,
    );
  }
  return DateTime(
    from.year,
    from.month,
    from.day + days,
    from.hour,
    from.minute,
    from.second,
    from.millisecond,
    from.microsecond,
  );
}

/// Start of the calendar week containing [date], using [weekStart] (1 = Monday).
DateTime startOfWeek(DateTime date, {int weekStart = DateTime.monday}) {
  final day = DateTime(date.year, date.month, date.day);
  final daysSinceStart = (day.weekday - weekStart + 7) % 7;
  return DateTime(day.year, day.month, day.day - daysSinceStart);
}
