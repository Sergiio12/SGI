// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'notification_service.dart';

/// Permissions the app can ask the operating system for.
enum AppPermission { notifications, exactAlarms, location }

@immutable
class AppPermissionStatus {
  const AppPermissionStatus({
    required this.notifications,
    required this.exactAlarms,
    required this.location,
  });

  /// Used before the first check finishes and on platforms without the
  /// corresponding plugin: an unknown permission must not show a warning.
  static const ready = AppPermissionStatus(
    notifications: true,
    exactAlarms: true,
    location: true,
  );

  final bool notifications;
  final bool exactAlarms;
  final bool location;

  bool granted(AppPermission permission) => switch (permission) {
    AppPermission.notifications => notifications,
    AppPermission.exactAlarms => exactAlarms,
    AppPermission.location => location,
  };

  List<AppPermission> get pending => [
    if (!notifications) AppPermission.notifications,
    if (!exactAlarms) AppPermission.exactAlarms,
    if (!location) AppPermission.location,
  ];

  bool get allGranted => pending.isEmpty;
}

/// Single source of truth for the permission setup screen and the warning
/// banner. The value notifier makes every listener react to a grant without
/// needing a provider or a manual refresh from each caller.
abstract final class AppPermissions {
  static final ValueNotifier<AppPermissionStatus?> status =
      ValueNotifier<AppPermissionStatus?>(null);

  static List<AppPermission> get all => [
    AppPermission.notifications,
    if (Platform.isAndroid) AppPermission.exactAlarms,
    AppPermission.location,
  ];

  static Future<AppPermissionStatus>? _inFlight;

  static Future<AppPermissionStatus> refresh() =>
      _inFlight ??= _refreshAndClear();

  static Future<AppPermissionStatus> _refreshAndClear() async {
    try {
      return await _refresh();
    } finally {
      _inFlight = null;
    }
  }

  static Future<AppPermissionStatus> _refresh() async {
    // Desktop builds and the headless visual harness have no runtime
    // permission prompts; reporting a warning there would be misleading.
    if (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS) {
      status.value = AppPermissionStatus.ready;
      return status.value!;
    }
    final notifications = await NotificationService.areNotificationsEnabled();
    final exactAlarms =
        !Platform.isAndroid ||
        await NotificationService.canScheduleExactAlarms();
    final location = await _locationGranted();
    final value = AppPermissionStatus(
      notifications: notifications,
      exactAlarms: exactAlarms,
      location: location,
    );
    status.value = value;
    return value;
  }

  /// Requests one permission and returns the updated snapshot. A permanent
  /// location denial opens the app details page, where it can be re-enabled.
  static Future<AppPermissionStatus> request(AppPermission permission) async {
    switch (permission) {
      case AppPermission.notifications:
        await NotificationService.requestNotificationPermission();
      case AppPermission.exactAlarms:
        await NotificationService.requestExactAlarmsPermission();
      case AppPermission.location:
        await _requestLocation();
    }
    return refresh();
  }

  /// Asks for every missing permission. Exact alarms are last because that
  /// flow leaves the app for a system settings screen.
  static Future<AppPermissionStatus> requestAll() async {
    var current = await refresh();
    if (!current.notifications) {
      current = await request(AppPermission.notifications);
    }
    if (!current.location) {
      current = await request(AppPermission.location);
    }
    if (!current.exactAlarms) {
      current = await request(AppPermission.exactAlarms);
    }
    return current;
  }

  static Future<bool> _locationGranted() async {
    try {
      // A platform without the location plugin never answers the channel;
      // without the timeout the setup screen would spin forever in tests or on
      // an unsupported desktop build.
      final permission = await Geolocator.checkPermission().timeout(
        const Duration(seconds: 2),
      );
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      // Desktop and widget tests have no location implementation.
      return true;
    }
  }

  static Future<void> _requestLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        return;
      }
      await Geolocator.requestPermission();
    } catch (_) {
      // A missing platform implementation must not break the setup screen.
    }
  }
}
