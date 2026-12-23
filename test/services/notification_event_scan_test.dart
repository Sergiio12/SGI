// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/services/notification_service.dart';
import 'package:second_brain/utils/device_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    ensureTimezonesInitialized();
    NotificationService.configure(timezone: 'Europe/Madrid');
  });

  test('an old daily series still yields future reminder occurrences', () {
    final now = tz.TZDateTime(tz.getLocation('Europe/Madrid'), 2026, 7, 15, 12);
    final event = Event(
      id: 'old-daily',
      title: 'Daily reminder',
      startDate: DateTime(2000, 1, 1, 9),
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      createdAt: DateTime(2000, 1, 1, 9),
      updatedAt: DateTime(2000, 1, 1, 9),
    );

    final starts = NotificationService.upcomingOccurrenceStartsForTesting(
      event: event,
      now: now,
    );

    expect(starts, isNotEmpty);
    expect(starts.first.isAfter(now), isTrue);
  });

  test('a skipped old occurrence must still fit the end date and count', () {
    final start = DateTime(2024, 1, 1, 9);
    final ended = RecurrenceRule(
      frequency: RecurrenceFrequency.daily,
      endDate: DateTime(2025, 1, 1),
    );
    expect(
      NotificationService.recurringOccurrenceWithinRule(
        ended,
        DateTime(2024, 12, 31, 9),
        start,
      ),
      isTrue,
    );
    expect(
      NotificationService.recurringOccurrenceWithinRule(
        ended,
        DateTime(2026, 1, 1, 9),
        start,
      ),
      isFalse,
    );

    const limited = RecurrenceRule(
      frequency: RecurrenceFrequency.daily,
      count: 3,
    );
    expect(
      NotificationService.recurringOccurrenceWithinRule(
        limited,
        DateTime(2024, 1, 3, 9),
        start,
      ),
      isTrue,
    );
    expect(
      NotificationService.recurringOccurrenceWithinRule(
        limited,
        DateTime(2024, 1, 4, 9),
        start,
      ),
      isFalse,
    );
  });
}
