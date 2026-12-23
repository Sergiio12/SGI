// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/recurrence_rule.dart';

void main() {
  group('RecurrenceRule.nextOccurrence', () {
    test('keeps the scheduled time for daily occurrences', () {
      final first = DateTime(2026, 10, 6, 9, 30);
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.daily);

      expect(rule.nextOccurrence(first), DateTime(2026, 10, 7, 9, 30));
    });

    test('keeps the scheduled time for weekly occurrences', () {
      final first = DateTime(2026, 10, 6, 9, 30);
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly);

      expect(rule.nextOccurrence(first), DateTime(2026, 10, 13, 9, 30));
    });

    test('keeps time while clamping a monthly date', () {
      final first = DateTime(2026, 1, 31, 9, 30);
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.monthly);

      expect(rule.nextOccurrence(first), DateTime(2026, 2, 28, 9, 30));
    });

    test('keeps the day of the month after a short month', () {
      // 31 January -> 28 February -> 31 March: the series must not slide to
      // the 28th of every following month.
      final start = DateTime(2026, 1, 31, 9, 30);
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.monthly);

      final february = rule.nextOccurrence(start, anchor: start);
      expect(february, DateTime(2026, 2, 28, 9, 30));
      final march = rule.nextOccurrence(february!, anchor: start);
      expect(march, DateTime(2026, 3, 31, 9, 30));
      expect(rule.matches(DateTime(2026, 3, 31), start), isTrue);
    });

    test('finds the first occurrence after an arbitrary date', () {
      final anchor = DateTime(2024, 6, 15, 9, 30);
      const yearly = RecurrenceRule(frequency: RecurrenceFrequency.yearly);
      expect(
        yearly.nextOccurrence(DateTime(2025, 3, 1, 9, 30), anchor: anchor),
        DateTime(2025, 6, 15, 9, 30),
      );
      final monthAnchor = DateTime(2026, 1, 31, 9, 30);
      const monthly = RecurrenceRule(frequency: RecurrenceFrequency.monthly);
      expect(
        monthly.nextOccurrence(DateTime(2026, 2, 15, 9, 30), anchor: monthAnchor),
        DateTime(2026, 2, 28, 9, 30),
      );
    });

    test('keeps the leap day on the 28th of the years without it', () {
      final start = DateTime(2024, 2, 29, 9, 30);
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.yearly);

      final next = rule.nextOccurrence(start, anchor: start);
      expect(next, DateTime(2025, 2, 28, 9, 30));
      expect(rule.matches(DateTime(2025, 2, 28), start), isTrue);
    });

    test('treats the end date as inclusive when it has no time component', () {
      final first = DateTime(2026, 10, 6, 9, 30);
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        endDate: DateTime(2026, 10, 13),
      );

      expect(rule.nextOccurrence(first), DateTime(2026, 10, 13, 9, 30));
      expect(rule.nextOccurrence(DateTime(2026, 10, 13, 9, 30)), isNull);
    });

    test('keeps time when the next weekday is explicitly selected', () {
      final first = DateTime(2026, 10, 6, 9, 30); // Tuesday
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        daysOfWeek: [DateTime.friday],
      );

      expect(rule.nextOccurrence(first), DateTime(2026, 10, 9, 9, 30));
    });
  });

  group('RecurrenceRule with anchor', () {
    test('skips inactive weeks when a weekly rule has an interval', () {
      final start = DateTime(2026, 10, 6, 9, 30); // Tuesday
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        daysOfWeek: [DateTime.monday, DateTime.friday],
      );

      final friday = DateTime(2026, 10, 9, 9, 30);
      final monday = DateTime(2026, 10, 12, 9, 30);
      expect(rule.nextOccurrence(start, anchor: start), friday);
      expect(rule.nextOccurrence(friday, anchor: start), monday);
      // The following week is inactive, so the series jumps two weeks.
      expect(
        rule.nextOccurrence(monday, anchor: start),
        DateTime(2026, 10, 23, 9, 30),
      );
      expect(rule.matches(DateTime(2026, 10, 19), start), isFalse);
    });

    test('skips inactive weeks when starting from an off-pattern day', () {
      final start = DateTime(2026, 10, 6, 9, 30); // Tuesday
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        daysOfWeek: [DateTime.monday, DateTime.friday],
      );

      final fromInactiveWeek = DateTime(2026, 10, 14, 9, 30); // Wednesday
      final next = rule.nextOccurrence(fromInactiveWeek, anchor: start);

      expect(next, DateTime(2026, 10, 23, 9, 30));
      expect(rule.matches(next!, start), isTrue);
    });

    test('numbers occurrences of multi-day weekly rules in order', () {
      final start = DateTime(2026, 10, 6, 9, 30); // Tuesday
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        daysOfWeek: [DateTime.monday, DateTime.friday],
      );

      expect(rule.occurrenceIndex(DateTime(2026, 10, 9), start), 0);
      expect(rule.occurrenceIndex(DateTime(2026, 10, 12), start), 1);
      expect(rule.occurrenceIndex(DateTime(2026, 10, 23), start), 2);
      expect(rule.occurrenceIndex(DateTime(2026, 10, 26), start), 3);
    });

    test('stops once a finite count is reached', () {
      final start = DateTime(2026, 10, 9, 9, 30);
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        count: 2,
      );

      final second = DateTime(2026, 10, 10, 9, 30);
      expect(rule.nextOccurrence(start, anchor: start), second);
      expect(rule.nextOccurrence(second, anchor: start), isNull);
      expect(rule.lastOccurrence(start), second);
    });

    test('lastOccurrence finds the end of a count-limited weekly series', () {
      final start = DateTime(2026, 10, 6, 9, 30); // Tuesday
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        daysOfWeek: [DateTime.monday, DateTime.friday],
        count: 3,
      );

      expect(rule.lastOccurrence(start), DateTime(2026, 10, 23, 9, 30));
    });
  });
}
