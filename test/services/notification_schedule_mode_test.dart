// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/notification_service.dart';

void main() {
  group('NotificationService.scheduleMode', () {
    test('uses exact alarms when Android allows them', () {
      expect(
        NotificationService.scheduleMode(exactAllowed: true),
        AndroidScheduleMode.exactAllowWhileIdle,
      );
    });

    test('falls back to inexact alarms when the permission is denied', () {
      expect(
        NotificationService.scheduleMode(exactAllowed: false),
        AndroidScheduleMode.inexactAllowWhileIdle,
      );
    });
  });
}
