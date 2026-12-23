// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/notification_service.dart';
import 'package:second_brain/utils/device_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(ensureTimezonesInitialized);

  group('portableBackupReminderDueAt', () {
    test('returns null when no portable backup was exported', () {
      final due = NotificationService.portableBackupReminderDueAt(
        location: tz.getLocation('Europe/Madrid'),
        now: DateTime.utc(2026, 10, 10, 12),
        lastExportedAt: null,
      );

      expect(due, isNull);
    });

    test('schedules 30 calendar days later at 09:00 in the configured zone', () {
      final location = tz.getLocation('Europe/Madrid');
      final due = NotificationService.portableBackupReminderDueAt(
        location: location,
        now: DateTime.utc(2026, 10, 11, 12),
        // Madrid leaves summer time on 2026-10-25; the reminder keeps 09:00
        // local time instead of drifting to 08:00 or 10:00.
        lastExportedAt: DateTime.utc(2026, 10, 10, 12),
      );

      expect(due, isNotNull);
      expect(due!.year, 2026);
      expect(due.month, 11);
      expect(due.day, 9);
      expect(due.hour, 9);
      expect(due.minute, 0);
      expect(due.toUtc(), DateTime.utc(2026, 11, 9, 8));
    });

    test('returns null once the reminder date has passed', () {
      final due = NotificationService.portableBackupReminderDueAt(
        location: tz.getLocation('Europe/Madrid'),
        now: DateTime.utc(2026, 10, 10, 12),
        lastExportedAt: DateTime.utc(2026, 9, 1, 12),
      );

      expect(due, isNull);
    });
  });
}
