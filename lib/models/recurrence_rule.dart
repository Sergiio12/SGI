// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../utils/calendar_day.dart';

enum RecurrenceFrequency { daily, weekly, monthly, yearly }

class RecurrenceRule {
  final RecurrenceFrequency frequency;
  final int interval;
  final int? count;
  final DateTime? endDate;
  final List<int>? daysOfWeek;
  final int? dayOfMonth;

  const RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.count,
    this.endDate,
    this.daysOfWeek,
    this.dayOfMonth,
  });

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    int? count,
    DateTime? endDate,
    List<int>? daysOfWeek,
    int? dayOfMonth,
    bool clearEndDate = false,
    bool clearCount = false,
    bool clearDaysOfWeek = false,
    bool clearDayOfMonth = false,
  }) {
    return RecurrenceRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      count: clearCount ? null : (count ?? this.count),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      daysOfWeek: clearDaysOfWeek ? null : (daysOfWeek ?? this.daysOfWeek),
      dayOfMonth: clearDayOfMonth ? null : (dayOfMonth ?? this.dayOfMonth),
    );
  }

  Map<String, dynamic> toJson() => {
    'frequency': frequency.name,
    'interval': interval,
    if (count != null) 'count': count,
    if (endDate != null) 'endDate': endDate!.toIso8601String(),
    if (daysOfWeek != null) 'daysOfWeek': daysOfWeek,
    if (dayOfMonth != null) 'dayOfMonth': dayOfMonth,
  };

  /// Intervals reach the occurrence math as divisors (`%`, `~/`): anything
  /// below 1 would throw, and a very large interval can overflow date
  /// arithmetic. Stored and typed values are normalized here.
  static const int maxInterval = 999;

  static int safeInterval(Object? value) {
    if (value is! int || value < 1) return 1;
    return value > maxInterval ? maxInterval : value;
  }

  factory RecurrenceRule.fromJson(Map<String, dynamic> json) {
    return RecurrenceRule(
      frequency: RecurrenceFrequency.values.firstWhere(
        (e) => e.name == json['frequency'],
        orElse: () => RecurrenceFrequency.daily,
      ),
      interval: safeInterval(json['interval']),
      count: json['count'],
      endDate: json['endDate'] != null ? DateTime.parse(json['endDate']) : null,
      daysOfWeek: json['daysOfWeek'] != null
          ? List<int>.from(json['daysOfWeek'])
          : null,
      dayOfMonth: json['dayOfMonth'],
    );
  }

  /// Next occurrence after [from].
  ///
  /// When [anchor] (the series start date) is provided, the interval of a
  /// weekly rule with selected [daysOfWeek] is honored - `from + 1 week` may
  /// belong to an inactive week for `interval > 1` - and a finite `count` is
  /// enforced. Callers that iterate a series should always pass the original
  /// start date as [anchor].
  DateTime? nextOccurrence(DateTime from, {DateTime? anchor}) {
    DateTime next;
    switch (frequency) {
      case RecurrenceFrequency.daily:
        next = _dateWithTime(
          DateTime(from.year, from.month, from.day + interval),
          from,
        );
        break;
      case RecurrenceFrequency.weekly:
        final days = normalizedDaysOfWeek;
        if (days.isNotEmpty) {
          final found = _nextWeeklyDay(from, days, anchor);
          if (found == null) return null;
          next = found;
        } else {
          next = _dateWithTime(
            DateTime(from.year, from.month, from.day + 7 * interval),
            from,
          );
        }
        break;
      case RecurrenceFrequency.monthly:
        {
          // The day comes from the anchor, not from the previous occurrence:
          // a series that starts on the 31st would otherwise slide to the
          // 28th after a short month and never come back to the 31st.
          final base = anchor ?? from;
          final day = dayOfMonth ?? base.day;
          final baseMonthIndex = base.year * 12 + (base.month - 1);
          final fromMonthIndex = from.year * 12 + (from.month - 1);
          final diffMonths = fromMonthIndex - baseMonthIndex;
          var steps = anchor == null
              ? 1
              : (diffMonths <= 0 ? 0 : diffMonths ~/ interval);
          DateTime candidate(int step) {
            final targetIndex = baseMonthIndex + step * interval;
            final targetYear = targetIndex ~/ 12;
            final targetMonth = targetIndex % 12 + 1;
            final clampedDay = day.clamp(
              1,
              _daysInMonth(targetYear, targetMonth),
            );
            return _dateWithTime(
              DateTime(targetYear, targetMonth, clampedDay),
              from,
            );
          }

          next = candidate(steps);
          while (!next.isAfter(from)) {
            steps++;
            next = candidate(steps);
          }
        }
        break;
      case RecurrenceFrequency.yearly:
        {
          final base = anchor ?? from;
          final diffYears = from.year - base.year;
          var steps = anchor == null
              ? 1
              : (diffYears <= 0 ? 0 : diffYears ~/ interval);
          DateTime candidate(int step) {
            final targetYear = base.year + step * interval;
            final targetDay = base.day.clamp(
              1,
              _daysInMonth(targetYear, base.month),
            );
            return _dateWithTime(
              DateTime(targetYear, base.month, targetDay),
              from,
            );
          }

          next = candidate(steps);
          while (!next.isAfter(from)) {
            steps++;
            next = candidate(steps);
          }
        }
        break;
    }

    if (endDate != null) {
      final nextDay = DateTime(next.year, next.month, next.day);
      final finalDay = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (nextDay.isAfter(finalDay)) return null;
    }
    if (anchor != null && count != null) {
      final idx = occurrenceIndex(next, anchor);
      if (idx < 0 || idx >= count!) return null;
    }
    return next;
  }

  /// Selected weekdays without duplicates, so occurrence math counts each
  /// calendar day once even if stored data repeats a weekday.
  List<int> get normalizedDaysOfWeek {
    final days = daysOfWeek;
    if (days == null || days.isEmpty) return const [];
    final unique = days.toSet().toList()..sort();
    return unique;
  }

  /// Weekly rule with selected weekdays: the first listed day after [from].
  ///
  /// Without [anchor] only the next 7 days are scanned (legacy behavior used
  /// by plain "same weekday" rules). With [anchor], `interval` selects whole
  /// weeks counted from the anchor date, so every returned date belongs to an
  /// active week according to [matches].
  DateTime? _nextWeeklyDay(DateTime from, List<int> days, DateTime? anchor) {
    if (anchor == null) {
      for (int i = 1; i <= 7; i++) {
        final testDate = _dateWithTime(
          DateTime(from.year, from.month, from.day + i),
          from,
        );
        if (days.contains(testDate.weekday)) return testDate;
      }
      return null;
    }
    final anchorDay = DateTime(anchor.year, anchor.month, anchor.day);
    final fromDay = DateTime(from.year, from.month, from.day);
    final diff = calendarDaysBetween(anchorDay, fromDay);

    int offsetFor(int weekday) => (weekday - anchorDay.weekday + 7) % 7;

    if (diff < 0) {
      var firstOffset = 7;
      for (final day in days) {
        final offset = offsetFor(day);
        if (offset < firstOffset) firstOffset = offset;
      }
      if (firstOffset == 7) return null;
      return _dateWithTime(addCalendarDays(anchorDay, firstOffset), from);
    }

    final currentSpan = diff ~/ 7;
    if (currentSpan % interval == 0) {
      final offset = diff % 7;
      var best = 7;
      for (final day in days) {
        final candidate = offsetFor(day);
        if (candidate > offset && candidate < best) best = candidate;
      }
      if (best < 7) {
        return _dateWithTime(addCalendarDays(fromDay, best - offset), from);
      }
    }

    // No more selected days in this span: jump to the next active week.
    final nextSpan = (currentSpan ~/ interval + 1) * interval;
    final spanStart = addCalendarDays(anchorDay, nextSpan * 7);
    var firstOffset = 7;
    for (final day in days) {
      final candidate = offsetFor(day);
      if (candidate < firstOffset) firstOffset = candidate;
    }
    if (firstOffset == 7) return null;
    return _dateWithTime(addCalendarDays(spanStart, firstOffset), from);
  }

  /// Last date the series can reach, or `null` when it is open-ended.
  ///
  /// Only finite `count` rules need iteration; [maxCount] bounds malformed
  /// data without changing well-formed series.
  DateTime? lastOccurrence(DateTime anchor, {int maxCount = 400}) {
    final total = count;
    if (total == null) return null;
    final limit = total.clamp(0, maxCount);
    var current = anchor;
    var i = 0;
    while (i < limit) {
      final next = nextOccurrence(current, anchor: anchor);
      if (next == null) break;
      current = next;
      i++;
    }
    return current;
  }

  bool matches(DateTime date, DateTime startDate) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedStart = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );
    if (normalizedDate.isBefore(normalizedStart)) return false;
    if (endDate != null &&
        normalizedDate.isAfter(
          DateTime(endDate!.year, endDate!.month, endDate!.day),
        )) {
      return false;
    }

    switch (frequency) {
      case RecurrenceFrequency.daily:
        final diff = calendarDaysBetween(normalizedStart, normalizedDate);
        return diff % interval == 0;
      case RecurrenceFrequency.weekly:
        final diff = calendarDaysBetween(normalizedStart, normalizedDate);
        final weeksDiff = diff ~/ 7;
        if (weeksDiff % interval != 0) return false;
        if (daysOfWeek != null && daysOfWeek!.isNotEmpty) {
          return daysOfWeek!.contains(normalizedDate.weekday);
        }
        return normalizedDate.weekday == normalizedStart.weekday;
      case RecurrenceFrequency.monthly:
        final monthDiff =
            (normalizedDate.year - normalizedStart.year) * 12 +
            (normalizedDate.month - normalizedStart.month);
        if (monthDiff % interval != 0) return false;
        final targetDay = dayOfMonth ?? normalizedStart.day;
        return normalizedDate.day ==
            targetDay.clamp(
              1,
              _daysInMonth(normalizedDate.year, normalizedDate.month),
            );
      case RecurrenceFrequency.yearly:
        final yearDiff = normalizedDate.year - normalizedStart.year;
        if (yearDiff % interval != 0) return false;
        // A leap day lands on the 28th of February in the years without it.
        final targetDay = normalizedStart.day.clamp(
          1,
          _daysInMonth(normalizedDate.year, normalizedStart.month),
        );
        return normalizedDate.month == normalizedStart.month &&
            normalizedDate.day == targetDay;
    }
  }

  int occurrenceIndex(DateTime date, DateTime startDate) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedStart = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );
    if (!matches(normalizedDate, normalizedStart)) return -1;
    switch (frequency) {
      case RecurrenceFrequency.daily:
        return calendarDaysBetween(normalizedStart, normalizedDate) ~/ interval;
      case RecurrenceFrequency.weekly:
        final diff = calendarDaysBetween(normalizedStart, normalizedDate);
        final days = normalizedDaysOfWeek;
        if (days.isEmpty) {
          return diff ~/ (7 * interval);
        }
        // Spans are 7-day windows counted from the start weekday; every
        // active span contains each selected weekday exactly once, so the
        // index is (active spans before) x (selected days) + (selected days
        // earlier than the date inside its own span).
        final weeksBefore = diff ~/ 7;
        final activeSpansBefore = weeksBefore == 0
            ? 0
            : (weeksBefore - 1) ~/ interval + 1;
        final offsetInSpan = diff % 7;
        var withinSpanBefore = 0;
        for (final day in days) {
          final offset = (day - normalizedStart.weekday + 7) % 7;
          if (offset < offsetInSpan) withinSpanBefore++;
        }
        return activeSpansBefore * days.length + withinSpanBefore;
      case RecurrenceFrequency.monthly:
        return ((normalizedDate.year - normalizedStart.year) * 12 +
                (normalizedDate.month - normalizedStart.month)) ~/
            interval;
      case RecurrenceFrequency.yearly:
        return (normalizedDate.year - normalizedStart.year) ~/ interval;
    }
  }

  static DateTime _dateWithTime(DateTime date, DateTime time) {
    if (time.isUtc) {
      return DateTime.utc(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
        time.second,
        time.millisecond,
        time.microsecond,
      );
    }
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
      time.second,
      time.millisecond,
      time.microsecond,
    );
  }

  static int _daysInMonth(int year, int month) {
    if (month > 12) {
      year += (month - 1) ~/ 12;
      month = ((month - 1) % 12) + 1;
    }
    if (month < 1) {
      year += (month ~/ 12) - 1;
      month = ((month % 12) + 12) % 12;
      if (month == 0) month = 12;
    }
    if (month == 2) {
      if (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)) return 29;
      return 28;
    }
    if ([4, 6, 9, 11].contains(month)) return 30;
    return 31;
  }
}
