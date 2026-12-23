// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/utils/goal_schedule.dart';

void main() {
  group('GoalSchedule', () {
    test('a monthly goal uses the current month', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.monthly,
        now: DateTime(2026, 11, 16, 12),
      );

      expect(schedule.start, DateTime(2026, 11, 1));
      expect(schedule.end, DateTime(2026, 11, 30));
      expect(schedule.daysRemaining, 15);
      expect(schedule.expectedProgress, closeTo(15 / 30, 0.001));
    });

    test('a quarterly goal uses the current quarter', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.quarterly,
        now: DateTime(2026, 11, 16),
      );

      expect(schedule.start, DateTime(2026, 10, 1));
      expect(schedule.end, DateTime(2026, 12, 31));
      expect(schedule.daysRemaining, 46);
    });

    test('a yearly goal ends on December 31', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.yearly,
        now: DateTime(2026, 11, 16),
      );

      expect(schedule.start, DateTime(2026, 1, 1));
      expect(schedule.end, DateTime(2026, 12, 31));
      expect(schedule.daysRemaining, 46);
    });

    test('December rolls the quarterly window into the next year', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.quarterly,
        now: DateTime(2026, 12, 15),
      );

      expect(schedule.start, DateTime(2026, 10, 1));
      expect(schedule.end, DateTime(2026, 12, 31));
    });

    test('a monthly goal keeps all calendar days across a DST change', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.monthly,
        now: DateTime(2026, 3, 16, 12),
      );

      expect(schedule.start, DateTime(2026, 3, 1));
      expect(schedule.end, DateTime(2026, 3, 31));
      expect(schedule.daysRemaining, 16);
      expect(schedule.expectedProgress, closeTo(15 / 31, 0.001));
    });

    test('flags a goal that trails the elapsed pace', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.quarterly,
        now: DateTime(2026, 11, 16),
      );

      expect(schedule.isBehind(0.2), isTrue);
      expect(schedule.isBehind(0.8), isFalse);
      expect(schedule.isBehind(1), isFalse);
    });

    test('does not flag goals during the first days of a period', () {
      final schedule = GoalSchedule.current(
        GoalHorizon.monthly,
        now: DateTime(2026, 11, 2),
      );

      expect(schedule.isBehind(0), isFalse);
    });
  });
}
