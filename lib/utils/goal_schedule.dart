// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../models/goal.dart';
import 'calendar_day.dart';

/// Calendar window a goal is tracked in, derived from its horizon.
///
/// The window always follows the current calendar (this month, this quarter,
/// this year), so a goal carries no extra date fields and old documents keep
/// working. It is used to show how much of the period has elapsed and whether
/// the progress made is behind that pace.
class GoalSchedule {
  /// First day of the current period.
  final DateTime start;

  /// Last day of the current period.
  final DateTime end;

  /// Fraction of the period that has elapsed at [now], clamped to 0..1.
  final double expectedProgress;

  /// Whole days left, counting today as one. Zero once the period ended.
  final int daysRemaining;

  const GoalSchedule({
    required this.start,
    required this.end,
    required this.expectedProgress,
    required this.daysRemaining,
  });

  factory GoalSchedule.current(GoalHorizon horizon, {DateTime? now}) {
    final date = now ?? DateTime.now();
    final endExclusive = switch (horizon) {
      GoalHorizon.monthly => DateTime(date.year, date.month + 1),
      GoalHorizon.quarterly => DateTime(
        date.year,
        ((date.month - 1) ~/ 3) * 3 + 4,
      ),
      GoalHorizon.yearly => DateTime(date.year + 1),
    };
    final start = switch (horizon) {
      GoalHorizon.monthly => DateTime(date.year, date.month),
      GoalHorizon.quarterly => DateTime(
        date.year,
        ((date.month - 1) ~/ 3) * 3 + 1,
      ),
      GoalHorizon.yearly => DateTime(date.year),
    };
    final total = calendarDaysBetween(start, endExclusive);
    final today = DateTime(date.year, date.month, date.day);
    final elapsed = calendarDaysBetween(start, today).clamp(0, total);
    final daysRemaining = calendarDaysBetween(today, endExclusive);
    return GoalSchedule(
      start: start,
      end: addCalendarDays(endExclusive, -1),
      expectedProgress: total == 0 ? 0 : elapsed / total,
      daysRemaining: daysRemaining < 0 ? 0 : daysRemaining,
    );
  }

  /// True when the goal is at least ten points below the elapsed pace.
  /// The minimum expected progress keeps the first days of a period from
  /// flagging every goal as behind.
  bool isBehind(double progress) =>
      expectedProgress >= 0.15 && expectedProgress - progress >= 0.10;
}
