// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/services/notification_service.dart';
import 'package:second_brain/utils/format_prefs.dart';

void main() {
  setUp(() {
    Intl.defaultLocale = 'en_US';
    FormatPrefs.resetToDefaults();
  });

  test('notification ids are stable and non-negative', () {
    final first = NotificationService.notificationIdFor('task-1_custom');
    final second = NotificationService.notificationIdFor('task-1_custom');

    expect(first, second);
    expect(first, greaterThanOrEqualTo(0));
    expect(
      first,
      isNot(NotificationService.notificationIdFor('task-2_custom')),
    );
  });

  group('NotificationService.formatReminderDate', () {
    test('uses the configured date order and 24-hour clock', () {
      expect(
        NotificationService.formatReminderDate(DateTime(2026, 3, 5, 14, 7)),
        '05/03/2026 14:07',
      );

      FormatPrefs.update(dateFormat: 'monthFirst', timeFormat24h: false);
      expect(
        NotificationService.formatReminderDate(DateTime(2026, 3, 5, 14, 7)),
        '03/05/2026 2:07 PM',
      );
    });

    test('all-day reminders omit the time', () {
      FormatPrefs.update(dateFormat: 'iso');
      expect(
        NotificationService.formatReminderDate(
          DateTime(2026, 3, 5),
          includeTime: false,
        ),
        '2026-03-05',
      );
    });
  });
}
