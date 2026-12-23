// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/notification_service.dart';
import 'package:second_brain/utils/device_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(ensureTimezonesInitialized);

  group('nextDailySummaryAt', () {
    test('uses the configured zone wall clock', () {
      final location = tz.getLocation('America/Mexico_City');
      final next = NotificationService.nextDailySummaryAt(
        location: location,
        now: DateTime.utc(2026, 7, 15, 12),
        hour: 7,
        minute: 0,
      );

      expect(next.hour, 7);
      expect(next.minute, 0);
      expect(next.toUtc(), DateTime.utc(2026, 7, 15, 13));
    });

    test('keeps 07:00 across the spring DST change', () {
      final location = tz.getLocation('Europe/Madrid');
      // 2026-03-28 08:00 in Madrid: today's 07:00 has passed and the next
      // calendar day is the spring-forward day.
      final next = NotificationService.nextDailySummaryAt(
        location: location,
        now: DateTime.utc(2026, 3, 28, 7),
        hour: 7,
        minute: 0,
      );

      expect(next.hour, 7);
      expect(next.toUtc(), DateTime.utc(2026, 3, 29, 5));
    });

    test('keeps 07:00 across the autumn DST change', () {
      final location = tz.getLocation('Europe/Madrid');
      final next = NotificationService.nextDailySummaryAt(
        location: location,
        now: DateTime.utc(2026, 10, 24, 6),
        hour: 7,
        minute: 0,
      );

      expect(next.hour, 7);
      expect(next.toUtc(), DateTime.utc(2026, 10, 25, 6));
    });

    test('moves to tomorrow when the target minute has arrived', () {
      final location = tz.getLocation('Europe/Madrid');
      final next = NotificationService.nextDailySummaryAt(
        location: location,
        now: DateTime.utc(2026, 7, 15, 5),
        hour: 7,
        minute: 0,
      );

      expect(next.toUtc(), DateTime.utc(2026, 7, 16, 5));
    });

    test('clamps invalid imported times instead of rolling the day', () {
      final location = tz.getLocation('Europe/Madrid');
      final next = NotificationService.nextDailySummaryAt(
        location: location,
        now: DateTime.utc(2026, 7, 15, 5),
        hour: 30,
        minute: 90,
      );

      expect(next.hour, 23);
      expect(next.minute, 59);
      expect(next.day, 15);
    });
  });

  group('quiet hours', () {
    tearDown(() {
      NotificationService.configure(
        quietHoursEnabled: false,
        timezone: 'Europe/Madrid',
      );
    });

    test('moves a daily summary inside quiet hours to the window end', () {
      NotificationService.configure(
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 8,
        timezone: 'Europe/Madrid',
      );
      final location = tz.getLocation('Europe/Madrid');
      final trigger = tz.TZDateTime(location, 2026, 11, 4, 23);

      final deferred = NotificationService.deferForQuietHoursForTesting(
        trigger,
      );

      expect(deferred, isNotNull);
      expect(deferred!.day, 5);
      expect(deferred.hour, 8);
      expect(deferred.minute, 0);
    });

    test('keeps a reminder outside quiet hours untouched', () {
      NotificationService.configure(
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 8,
        timezone: 'Europe/Madrid',
      );
      final location = tz.getLocation('Europe/Madrid');
      final trigger = tz.TZDateTime(location, 2026, 11, 4, 18);

      expect(
        NotificationService.deferForQuietHoursForTesting(trigger),
        trigger,
      );
    });

    test('keeps an all-day event day reminder deferred past midnight', () {
      NotificationService.configure(
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 8,
        timezone: 'Europe/Madrid',
      );
      final location = tz.getLocation('Europe/Madrid');
      final dayReminder = tz.TZDateTime(location, 2026, 11, 5, 7);
      final start = tz.TZDateTime(location, 2026, 11, 5);

      final allDay = NotificationService.deferEventDayReminder(
        dayReminder: dayReminder,
        allDay: true,
        start: start,
        respectQuietHours: true,
      );
      final timed = NotificationService.deferEventDayReminder(
        dayReminder: dayReminder,
        allDay: false,
        start: start,
        respectQuietHours: true,
      );

      expect(allDay, isNotNull);
      expect(allDay!.hour, 8);
      expect(timed, isNull);
    });

    test('drops a deferred reminder that would arrive too late', () {
      NotificationService.configure(
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 8,
        timezone: 'Europe/Madrid',
      );
      final location = tz.getLocation('Europe/Madrid');
      final trigger = tz.TZDateTime(location, 2026, 11, 4, 23);

      expect(
        NotificationService.deferForQuietHoursForTesting(
          trigger,
          notAfter: trigger.add(const Duration(minutes: 30)),
        ),
        isNull,
      );
    });
  });

  group('timezone preferences', () {
    test('valid stored zones win and unknown ones fall back', () {
      expect(
        resolveTimezonePreference('Europe/Madrid', 'America/Mexico_City'),
        'Europe/Madrid',
      );
      expect(
        resolveTimezonePreference('Mars/Olympus', 'America/Mexico_City'),
        'America/Mexico_City',
      );
      expect(resolveTimezonePreference(null, null), kFallbackTimezone);
      expect(
        resolveTimezonePreference('  Europe/Madrid  ', null),
        'Europe/Madrid',
      );
    });

    test('labels city and DST-aware offset', () {
      expect(isKnownTimezone('Europe/Madrid'), isTrue);
      expect(isKnownTimezone('Mars/Olympus'), isFalse);
      expect(timezoneCity('America/Argentina/Buenos_Aires'), 'Buenos Aires');
      expect(
        timezoneOffsetLabel('Europe/Madrid', at: DateTime.utc(2026, 1, 15)),
        'UTC+01:00',
      );
      expect(
        timezoneOffsetLabel('Europe/Madrid', at: DateTime.utc(2026, 7, 15)),
        'UTC+02:00',
      );
    });

    test('catalog exposes every IANA region, not a short hardcoded list', () {
      final choices = timezoneChoices(at: DateTime.utc(2026, 7, 15));
      expect(choices.length, greaterThan(100));
      expect(choices.any((choice) => choice.id == 'Europe/Madrid'), isTrue);
      expect(
        choices.any((choice) => choice.id == 'America/Mexico_City'),
        isTrue,
      );
    });
  });
}
