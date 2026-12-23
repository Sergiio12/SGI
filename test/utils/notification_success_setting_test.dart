// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/utils/global_settings.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

void main() {
  test('success confirmations can be turned off', () async {
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    addTearDown(settings.dispose);
    setGlobalSettings(settings);
    addTearDown(clearGlobalSettings);

    final controller = NotificationController();
    addTearDown(controller.dispose);

    await settings.setShowSuccessMessages(false);
    controller.showSuccess('Saved');
    expect(controller.activeNotifications, isEmpty);

    await settings.setShowSuccessMessages(true);
    controller.showSuccess('Saved again');
    expect(controller.activeNotifications, hasLength(1));
    expect(
      controller.activeNotifications.first.notification.type,
      NotificationType.success,
    );
  });
}
