// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/services/notification_service.dart';

void main() {
  group('NotificationService.hasEventReminderSlot', () {
    test('stops before the iOS pending-notification limit', () {
      expect(NotificationService.hasEventReminderSlot(0), isTrue);
      expect(NotificationService.hasEventReminderSlot(63), isTrue);
      expect(NotificationService.hasEventReminderSlot(64), isFalse);
      expect(NotificationService.hasEventReminderSlot(70), isFalse);
    });
  });

  group('NotificationService.notificationTargetFor', () {
    test('the daily summary is informational and does not navigate', () {
      expect(
        NotificationService.notificationTargetFor('daily_summary'),
        isNull,
      );
    });

    test('the portable backup reminder opens Management of data', () {
      expect(
        NotificationService.notificationTargetFor(
          NotificationService.portableBackupReminderPayload,
        )?.route,
        AppRoutes.data,
      );
    });

    test('arbitrary routes are not opened from a notification', () {
      expect(
        NotificationService.notificationTargetFor('route:/anything'),
        isNull,
      );
    });

    test('an official feed notice opens the inbox', () {
      expect(
        NotificationService.notificationTargetFor(
          NotificationService.officialNotificationsPayload,
        )?.route,
        AppRoutes.inbox,
      );
    });

    test('task and event payloads open their detail screen', () {
      expect(
        NotificationService.notificationTargetFor('task:abc')?.route,
        AppRoutes.taskDetail,
      );
      expect(
        NotificationService.notificationTargetFor('task:abc')?.arguments,
        'abc',
      );
      expect(
        NotificationService.notificationTargetFor('event:evt-1')?.route,
        AppRoutes.eventDetail,
      );
      expect(
        NotificationService.notificationTargetFor('event:evt-1')?.arguments,
        'evt-1',
      );
    });

    test('empty, unknown and unsupported payloads do not navigate', () {
      expect(NotificationService.notificationTargetFor(null), isNull);
      expect(NotificationService.notificationTargetFor(''), isNull);
      expect(NotificationService.notificationTargetFor('task:'), isNull);
      expect(NotificationService.notificationTargetFor('event:'), isNull);
      expect(
        NotificationService.notificationTargetFor('route:/unknown'),
        isNull,
      );
      expect(
        NotificationService.notificationTargetFor('something_else'),
        isNull,
      );
    });
  });
}
