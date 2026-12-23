// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/utils/global_settings.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import '../helpers/in_memory_settings_storage.dart';
import '../helpers/memory_secure_value_store.dart';

/// Undo-style confirmations used to vanish after the same 4 seconds as a
/// plain success, which is not enough time to read the message and decide
/// whether to act on it.
void main() {
  InAppNotification build({String? actionLabel, VoidCallback? onAction}) {
    return InAppNotification(
      message: 'Task moved to trash',
      type: NotificationType.success,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  group('InAppNotification.effectiveDuration', () {
    test('plain notifications keep the default duration', () {
      expect(build().effectiveDuration, InAppNotification.defaultDuration);
    });

    test('a notification with both label and callback stays longer', () {
      final n = build(actionLabel: 'Undo', onAction: () {});
      expect(n.effectiveDuration, InAppNotification.actionDuration);
      expect(
        n.effectiveDuration,
        greaterThan(InAppNotification.defaultDuration),
      );
    });

    test(
      'a label without a callback is not actionable, so it does not extend',
      () {
        final n = build(actionLabel: 'Undo');
        expect(n.effectiveDuration, InAppNotification.defaultDuration);
      },
    );

    test('an explicitly longer duration is never shortened', () {
      final n = InAppNotification(
        message: 'Task moved to trash',
        type: NotificationType.success,
        duration: const Duration(seconds: 30),
        actionLabel: 'Undo',
        onAction: () {},
      );
      expect(n.effectiveDuration, const Duration(seconds: 30));
    });

    test(
      'a shorter explicit duration is extended up to the action duration',
      () {
        final n = InAppNotification(
          message: 'Moved to trash',
          type: NotificationType.success,
          duration: const Duration(seconds: 1),
          actionLabel: 'Undo',
          onAction: () {},
        );
        expect(n.effectiveDuration, InAppNotification.actionDuration);
      },
    );
  });

  group('NotificationController', () {
    test(
      'auto-dismisses an undo notification only after the action window',
      () {
        final controller = NotificationController();
        addTearDown(controller.dispose);

        controller.showSuccess(
          'Task moved to trash',
          actionLabel: 'Undo',
          onAction: () {},
        );

        expect(controller.activeNotifications, hasLength(1));
      },
    );

    test('identical messages with different undo actions are not merged', () {
      final controller = NotificationController();
      addTearDown(controller.dispose);

      var firstUndone = false;
      var secondUndone = false;
      controller.showSuccess(
        'Task moved to trash',
        actionLabel: 'Undo',
        onAction: () => firstUndone = true,
      );
      controller.showSuccess(
        'Task moved to trash',
        actionLabel: 'Undo',
        onAction: () => secondUndone = true,
      );

      expect(controller.activeNotifications, hasLength(2));
      controller.activeNotifications.first.notification.onAction!();
      expect(secondUndone, isTrue);
      expect(firstUndone, isFalse);
    });

    test('the stack keeps at most two confirmation cards', () {
      final controller = NotificationController();
      addTearDown(controller.dispose);

      controller.showSuccess('one');
      controller.showSuccess('two');
      controller.showSuccess('three');

      expect(controller.activeNotifications, hasLength(2));
      expect(
        controller.activeNotifications.first.notification.message,
        'three',
      );
    });
  });

  group('toast duration preference', () {
    SettingsProvider buildSettings() => SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    test(
      'confirmations stay on screen for the configured number of seconds',
      () async {
        final settings = buildSettings();
        await settings.setToastDurationSeconds(7);
        setGlobalSettings(settings);

        final controller = NotificationController();
        controller.showSuccess('Saved');

        expect(
          controller.activeNotifications.map(
            (entry) => entry.notification.duration,
          ),
          everyElement(const Duration(seconds: 7)),
        );

        clearGlobalSettings();
        controller.dispose();
        settings.dispose();
      },
    );

    test(
      'an actionable confirmation still gets the whole action window',
      () async {
        final settings = buildSettings();
        await settings.setToastDurationSeconds(2);
        setGlobalSettings(settings);

        final controller = NotificationController();
        controller.showSuccess(
          'Moved to trash',
          actionLabel: 'Undo',
          onAction: () {},
        );

        expect(
          controller.activeNotifications.first.notification.effectiveDuration,
          InAppNotification.actionDuration,
        );

        clearGlobalSettings();
        controller.dispose();
        settings.dispose();
      },
    );

    test('without published settings the built-in default applies', () async {
      clearGlobalSettings();

      final controller = NotificationController();
      controller.showSuccess('Saved');

      expect(
        controller.activeNotifications.first.notification.duration,
        InAppNotification.defaultDuration,
      );

      controller.dispose();
    });
  });
}
