// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/recurrence_rule.dart';

Event _event({
  required DateTime startDate,
  RecurrenceRule? recurrence,
  DateTime? endDate,
}) {
  return Event(
    id: 'event-1',
    title: 'Test event',
    startDate: startDate,
    endDate: endDate,
    recurrence: recurrence,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('Event.occursOn', () {
    test('covers the full range of a multi-day event', () {
      final event = _event(
        startDate: DateTime(2026, 10, 6, 9, 30),
        endDate: DateTime(2026, 10, 8, 18, 0),
      );

      expect(event.occursOn(DateTime(2026, 10, 6)), isTrue);
      expect(event.occursOn(DateTime(2026, 10, 7)), isTrue);
      expect(event.occursOn(DateTime(2026, 10, 8)), isTrue);
      expect(event.occursOn(DateTime(2026, 10, 9)), isFalse);
      expect(event.occursOn(DateTime(2026, 10, 5)), isFalse);
    });

    test('covers every day of a recurring multi-day event', () {
      final event = _event(
        startDate: DateTime(2026, 3, 1, 9, 30),
        endDate: DateTime(2026, 3, 3, 18, 0),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.monthly,
          count: 2,
        ),
      );

      expect(event.occursOn(DateTime(2026, 3, 1)), isTrue);
      expect(event.occursOn(DateTime(2026, 3, 2)), isTrue);
      expect(event.occursOn(DateTime(2026, 3, 3)), isTrue);
      expect(event.occursOn(DateTime(2026, 3, 4)), isFalse);

      expect(event.occursOn(DateTime(2026, 4, 1)), isTrue);
      expect(event.occursOn(DateTime(2026, 4, 2)), isTrue);
      expect(event.occursOn(DateTime(2026, 4, 3)), isTrue);
      expect(event.occursOn(DateTime(2026, 4, 4)), isFalse);

      // The count limits the starts, and their trailing days.
      expect(event.occursOn(DateTime(2026, 5, 1)), isFalse);
      expect(event.occursOn(DateTime(2026, 5, 3)), isFalse);
    });

    test('counts selected weekdays of a count-limited weekly rule', () {
      final event = _event(
        startDate: DateTime(2026, 10, 6, 9, 30), // Tuesday
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          interval: 2,
          daysOfWeek: [DateTime.monday, DateTime.friday],
          count: 3,
        ),
      );

      expect(event.occursOn(DateTime(2026, 10, 9)), isTrue); // index 0
      expect(event.occursOn(DateTime(2026, 10, 12)), isTrue); // index 1
      expect(event.occursOn(DateTime(2026, 10, 23)), isTrue); // index 2
      expect(event.occursOn(DateTime(2026, 10, 26)), isFalse); // index 3
      expect(event.occursOn(DateTime(2026, 10, 19)), isFalse); // inactive week
    });
  });

  test('compareEventsOnDay puts all-day first and then orders by time', () {
    final allDay = _event(
      startDate: DateTime(2026, 10, 8),
      endDate: DateTime(2026, 10, 8),
    ).copyWith(title: 'All day', allDay: true);
    final late = _event(
      startDate: DateTime(2026, 10, 8, 15),
    ).copyWith(title: 'Late');
    final early = _event(
      startDate: DateTime(2026, 10, 8, 9),
    ).copyWith(title: 'Early');
    final events = [late, early, allDay]..sort(compareEventsOnDay);
    expect(events.map((e) => e.title), ['All day', 'Early', 'Late']);
  });

  test('explicit no-reminder sentinel survives JSON serialization', () {
    final event = _event(
      startDate: DateTime(2026, 10, 8, 9),
    ).copyWith(reminderMinutesBefore: kEventNoReminder);
    final restored = Event.fromJson(event.toJson());
    expect(restored.reminderMinutesBefore, kEventNoReminder);
  });
}
