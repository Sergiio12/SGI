// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../config/routes.dart';
import '../core/navigation.dart';
import '../models/event.dart';
import '../models/event_type_config.dart';
import '../models/recurrence_rule.dart';
import '../models/task.dart';

import '../l10n/app_localizations.dart';
import '../utils/calendar_day.dart';
import '../utils/device_timezone.dart';
import '../utils/format_prefs.dart';
import '../utils/localization.dart';
import '../utils/event_type_labels.dart';
import '../utils/logging.dart';
import 'platform/platform_channel.dart';

// Channel ids are stored by the OS and must never change; the visible name
// and description are localized when the channels are created.
const _kChannelId = 'brain_task_reminders';
const _kSummaryChannelId = 'brain_daily_summary';
const _kBackupReminderChannelId = 'brain_backup_reminder';
const _kEventChannelId = 'brain_event_reminders';
const _kEventSilentChannelId = 'brain_event_silent';
const _kEventVibrationChannelId = 'brain_event_vibration';

// Group key used when the user asks reminders to be bundled instead of
// arriving one by one (Android grouping / iOS thread identifier).
const _kGroupId = 'brain_reminders';

// Android small icons must be a white silhouette on a transparent canvas;
// using the launcher mipmap here renders as a white square in the status bar.
// flutter_local_notifications resolves this value as a drawable *resource
// name*, not as an Android resource reference: passing "@drawable/..." makes
// initialization fail with INVALID_ICON and aborts every notification.
const _kAndroidNotificationIcon = 'ic_notification';

// Payload prefixes: typed payloads let the tap handler open the entity a
// reminder belongs to (task or event).
const _eventPayloadPrefix = 'event:';
const _taskPayloadPrefix = 'task:';
const _dailySummaryPayload = 'daily_summary';

/// FNV-1a keeps notification ids stable across runs and SDK upgrades.
///
/// `String.hashCode` is not promised to stay the same, and a changed id means
/// an old reminder can no longer be cancelled after the app restarts.
int _notificationId(String key) {
  var hash = 0x811c9dc5;
  for (final codeUnit in key.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash % 2147483647;
}

class NotificationContentSettings {
  final String customIcon;
  final String customTitle;
  final String customBody;
  final String twentyFourIcon;
  final String twentyFourTitle;
  final String twentyFourBody;
  final String oneHourIcon;
  final String oneHourTitle;
  final String oneHourBody;
  final String recurringIcon;
  final String recurringTitle;
  final String recurringBody;
  final String dailyIcon;
  final String dailyTitle;
  final String dailyBodyWithTasks;
  final String dailyBodyNoTasks;
  final String overdueIcon;
  final String overdueTitle;
  final String overdueBody;
  final String eventIcon;
  final String eventTitle;
  final String eventBody;

  /// Icons are language neutral and keep their defaults; the text fields
  /// default to empty and are filled by [localized] from the ARB.
  const NotificationContentSettings({
    this.customIcon = '⏰',
    this.customTitle = '',
    this.customBody = '',
    this.twentyFourIcon = '📅',
    this.twentyFourTitle = '',
    this.twentyFourBody = '',
    this.oneHourIcon = '🔔',
    this.oneHourTitle = '',
    this.oneHourBody = '',
    this.recurringIcon = '🔄',
    this.recurringTitle = '{title}',
    this.recurringBody = '',
    this.dailyIcon = '☀️',
    this.dailyTitle = '',
    this.dailyBodyWithTasks = '',
    this.dailyBodyNoTasks = '',
    this.overdueIcon = '⏰',
    this.overdueTitle = '',
    this.overdueBody = '',
    this.eventIcon = '📌',
    this.eventTitle = '',
    this.eventBody = '',
  });

  /// Default templates for the language currently selected in Settings.
  ///
  /// The `{...}` tokens are placeholders of the template itself: the service
  /// fills them in when a notification is built, so the localized value is
  /// requested with the literal token (for example `'{title}'`).
  static NotificationContentSettings localized() =>
      _fromLocalizations(currentLocalizations());

  /// [localized] for an explicit [locale].
  ///
  /// Changing the language has to re-derive the templates that came from the
  /// ARB: they are resolved once and stored as plain text, so without this a
  /// switch to English kept every notification in the previous language.
  static NotificationContentSettings localizedFor(Locale locale) {
    final supported = AppLocalizations.supportedLocales.any(
      (l) => l.languageCode == locale.languageCode,
    );
    return _fromLocalizations(
      lookupAppLocalizations(Locale(supported ? locale.languageCode : 'es')),
    );
  }

  static NotificationContentSettings _fromLocalizations(
    AppLocalizations l10n,
  ) => NotificationContentSettings(
    customTitle: l10n.notifDefaultCustomTitle('{title}'),
    customBody: l10n.notifDefaultCustomBody('{time}'),
    twentyFourTitle: l10n.notifDefaultTwentyFourTitle('{title}'),
    twentyFourBody: l10n.notifDefaultTwentyFourBody('{date}'),
    oneHourTitle: l10n.notifDefaultOneHourTitle('{title}'),
    oneHourBody: l10n.notifDefaultOneHourBody,
    recurringBody: l10n.notifDefaultRecurringBody('{date}'),
    dailyTitle: l10n.notifDefaultDailyTitle,
    dailyBodyWithTasks: l10n.notifDefaultDailyBodyWithTasks('{count}'),
    dailyBodyNoTasks: l10n.notifDefaultDailyBodyNoTasks,
    overdueTitle: l10n.notifDefaultOverdueTitle('{title}'),
    overdueBody: l10n.notifDefaultOverdueBody('{date}'),
    eventTitle: l10n.notifDefaultCustomTitle('{title}'),
    eventBody: l10n.notifDefaultEventBody('{date}'),
  );

  /// This content with the templates that were never edited re-derived from
  /// [to], keeping every field the user customised.
  ///
  /// A field counts as untouched when it still equals the default [from] held,
  /// which is the same rule `eventTypeDisplayName` uses for the seeded event
  /// type names. Icons are language neutral and come out unchanged.
  NotificationContentSettings retranslated({
    required NotificationContentSettings from,
    required NotificationContentSettings to,
  }) {
    String pick(String current, String oldDefault, String newDefault) =>
        current == oldDefault ? newDefault : current;
    return copyWith(
      customTitle: pick(customTitle, from.customTitle, to.customTitle),
      customBody: pick(customBody, from.customBody, to.customBody),
      twentyFourTitle: pick(
        twentyFourTitle,
        from.twentyFourTitle,
        to.twentyFourTitle,
      ),
      twentyFourBody: pick(
        twentyFourBody,
        from.twentyFourBody,
        to.twentyFourBody,
      ),
      oneHourTitle: pick(oneHourTitle, from.oneHourTitle, to.oneHourTitle),
      oneHourBody: pick(oneHourBody, from.oneHourBody, to.oneHourBody),
      recurringTitle: pick(
        recurringTitle,
        from.recurringTitle,
        to.recurringTitle,
      ),
      recurringBody: pick(recurringBody, from.recurringBody, to.recurringBody),
      dailyTitle: pick(dailyTitle, from.dailyTitle, to.dailyTitle),
      dailyBodyWithTasks: pick(
        dailyBodyWithTasks,
        from.dailyBodyWithTasks,
        to.dailyBodyWithTasks,
      ),
      dailyBodyNoTasks: pick(
        dailyBodyNoTasks,
        from.dailyBodyNoTasks,
        to.dailyBodyNoTasks,
      ),
      overdueTitle: pick(overdueTitle, from.overdueTitle, to.overdueTitle),
      overdueBody: pick(overdueBody, from.overdueBody, to.overdueBody),
      eventTitle: pick(eventTitle, from.eventTitle, to.eventTitle),
      eventBody: pick(eventBody, from.eventBody, to.eventBody),
    );
  }

  NotificationContentSettings copyWith({
    String? customIcon,
    String? customTitle,
    String? customBody,
    String? twentyFourIcon,
    String? twentyFourTitle,
    String? twentyFourBody,
    String? oneHourIcon,
    String? oneHourTitle,
    String? oneHourBody,
    String? recurringIcon,
    String? recurringTitle,
    String? recurringBody,
    String? dailyIcon,
    String? dailyTitle,
    String? dailyBodyWithTasks,
    String? dailyBodyNoTasks,
    String? overdueIcon,
    String? overdueTitle,
    String? overdueBody,
    String? eventIcon,
    String? eventTitle,
    String? eventBody,
  }) => NotificationContentSettings(
    customIcon: customIcon ?? this.customIcon,
    customTitle: customTitle ?? this.customTitle,
    customBody: customBody ?? this.customBody,
    twentyFourIcon: twentyFourIcon ?? this.twentyFourIcon,
    twentyFourTitle: twentyFourTitle ?? this.twentyFourTitle,
    twentyFourBody: twentyFourBody ?? this.twentyFourBody,
    oneHourIcon: oneHourIcon ?? this.oneHourIcon,
    oneHourTitle: oneHourTitle ?? this.oneHourTitle,
    oneHourBody: oneHourBody ?? this.oneHourBody,
    recurringIcon: recurringIcon ?? this.recurringIcon,
    recurringTitle: recurringTitle ?? this.recurringTitle,
    recurringBody: recurringBody ?? this.recurringBody,
    dailyIcon: dailyIcon ?? this.dailyIcon,
    dailyTitle: dailyTitle ?? this.dailyTitle,
    dailyBodyWithTasks: dailyBodyWithTasks ?? this.dailyBodyWithTasks,
    dailyBodyNoTasks: dailyBodyNoTasks ?? this.dailyBodyNoTasks,
    overdueIcon: overdueIcon ?? this.overdueIcon,
    overdueTitle: overdueTitle ?? this.overdueTitle,
    overdueBody: overdueBody ?? this.overdueBody,
    eventIcon: eventIcon ?? this.eventIcon,
    eventTitle: eventTitle ?? this.eventTitle,
    eventBody: eventBody ?? this.eventBody,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationContentSettings &&
          customIcon == other.customIcon &&
          customTitle == other.customTitle &&
          customBody == other.customBody &&
          twentyFourIcon == other.twentyFourIcon &&
          twentyFourTitle == other.twentyFourTitle &&
          twentyFourBody == other.twentyFourBody &&
          oneHourIcon == other.oneHourIcon &&
          oneHourTitle == other.oneHourTitle &&
          oneHourBody == other.oneHourBody &&
          recurringIcon == other.recurringIcon &&
          recurringTitle == other.recurringTitle &&
          recurringBody == other.recurringBody &&
          dailyIcon == other.dailyIcon &&
          dailyTitle == other.dailyTitle &&
          dailyBodyWithTasks == other.dailyBodyWithTasks &&
          dailyBodyNoTasks == other.dailyBodyNoTasks &&
          overdueIcon == other.overdueIcon &&
          overdueTitle == other.overdueTitle &&
          overdueBody == other.overdueBody &&
          eventIcon == other.eventIcon &&
          eventTitle == other.eventTitle &&
          eventBody == other.eventBody;

  @override
  int get hashCode => Object.hashAll([
    customIcon,
    customTitle,
    customBody,
    twentyFourIcon,
    twentyFourTitle,
    twentyFourBody,
    oneHourIcon,
    oneHourTitle,
    oneHourBody,
    recurringIcon,
    recurringTitle,
    recurringBody,
    dailyIcon,
    dailyTitle,
    dailyBodyWithTasks,
    dailyBodyNoTasks,
    overdueIcon,
    overdueTitle,
    overdueBody,
    eventIcon,
    eventTitle,
    eventBody,
  ]);
}

class _Settings {
  bool notificationsEnabled;
  bool remind24h;
  bool remind1h;
  int defaultReminderMinutes;
  bool quietHoursEnabled;
  int quietStartHour;
  int quietStartMinute;
  int quietEndHour;
  int quietEndMinute;
  String timezone;
  bool dailyNotificationEnabled;
  int dailyNotificationHour;
  int dailyNotificationMinute;
  bool notifyOnOverdue;
  bool appIconBadge;
  bool groupNotifications;
  bool portableBackupReminderEnabled;
  NotificationContentSettings? _content;

  /// Localized defaults when none were configured yet.
  NotificationContentSettings get content =>
      _content ??= NotificationContentSettings.localized();

  _Settings({
    this.notificationsEnabled = true,
    this.remind24h = true,
    this.remind1h = true,
    this.defaultReminderMinutes = 30,
    this.quietHoursEnabled = false,
    this.quietStartHour = 22,
    this.quietStartMinute = 0,
    this.quietEndHour = 8,
    this.quietEndMinute = 0,
    this.timezone = kFallbackTimezone,
    this.dailyNotificationEnabled = true,
    this.dailyNotificationHour = 7,
    this.dailyNotificationMinute = 0,
    this.notifyOnOverdue = true,
    this.appIconBadge = true,
    this.groupNotifications = false,
    this.portableBackupReminderEnabled = true,
    NotificationContentSettings? content,
  }) : _content = content;
}

class NotificationService {
  NotificationService._();

  /// Payload of an official feed notice. Tapping it opens the inbox.
  static const String officialNotificationsPayload = 'official_notifications';

  /// Payload of the portable backup reminder; tapping it opens Management of
  /// data so the user can export a fresh copy.
  static const String portableBackupReminderPayload = 'portable_backup_reminder';

  @visibleForTesting
  static int notificationIdFor(String key) => _notificationId(key);

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static String? _pendingNavigationPayload;
  static _Settings _settings = _Settings();
  static Future<void> _rescheduleQueue = Future<void>.value();
  static String? _channelLanguage;

  /// Cached for the duration of one queued reschedule, so a batch of hundreds
  /// of reminders does not ask Android for exact-alarm access once per item.
  static bool? _batchExactAllowed;
  static bool _inRescheduleBatch = false;
  static int _instantNotificationId = 0;
  static int _badgeCount = 0;
  // Android has no small pending-notification cap, so cover a longer absence.
  // iOS keeps 14 days to leave room for task and event reminders in its 64-slot
  // budget; the window is refreshed every time the app opens.
  static final int _dailySummaryDays = Platform.isAndroid ? 30 : 14;

  // Apple keeps at most 64 pending local notifications per app. The recurring
  // window is deliberately small: every launch reschedules it, and five
  // future occurrences leave room for current-task reminders and the daily
  // summary instead of letting iOS silently drop the excess.
  static const int _maxRecurringReminders = 5;
  static const int _recurringCancelSlots = 20;

  /// Reserve the rest of iOS's 64 pending slots for daily summaries and events.
  static const int _iosTaskReminderBudget = 40;

  /// Apple keeps at most 64 pending local notifications per app. Event
  /// reminders are scheduled after tasks and the daily summary, so this check
  /// stops them from silently pushing the oldest requests out.
  static const int _iosPendingNotificationLimit = 64;

  @visibleForTesting
  static bool hasEventReminderSlot(int pending) =>
      pending < _iosPendingNotificationLimit;

  /// Serializes reschedules. `rescheduleAll` starts with `cancelAll`, so two
  /// overlapping runs could cancel the reminders the other just scheduled.
  static Future<void> _enqueueReschedule(Future<void> Function() action) {
    Future<void> run() async {
      _batchExactAllowed = null;
      _inRescheduleBatch = true;
      try {
        await action();
      } finally {
        _inRescheduleBatch = false;
        _batchExactAllowed = null;
      }
    }

    final next = _rescheduleQueue.then((_) => run(), onError: (_) => run());
    _rescheduleQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  static void configure({
    bool? notificationsEnabled,
    bool? remind24h,
    bool? remind1h,
    int? defaultReminderMinutes,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietStartMinute,
    int? quietEndHour,
    int? quietEndMinute,
    String? timezone,
    bool? dailyNotificationEnabled,
    int? dailyNotificationHour,
    int? dailyNotificationMinute,
    bool? notifyOnOverdue,
    bool? appIconBadge,
    bool? groupNotifications,
    bool? portableBackupReminderEnabled,
    NotificationContentSettings? content,
  }) {
    AppLogger().info(
      'NotificationService configured',
      category: LogCategory.notification,
    );
    _settings = _Settings(
      notificationsEnabled:
          notificationsEnabled ?? _settings.notificationsEnabled,
      remind24h: remind24h ?? _settings.remind24h,
      remind1h: remind1h ?? _settings.remind1h,
      defaultReminderMinutes:
          defaultReminderMinutes ?? _settings.defaultReminderMinutes,
      quietHoursEnabled: quietHoursEnabled ?? _settings.quietHoursEnabled,
      quietStartHour: quietStartHour ?? _settings.quietStartHour,
      quietStartMinute: quietStartMinute ?? _settings.quietStartMinute,
      quietEndHour: quietEndHour ?? _settings.quietEndHour,
      quietEndMinute: quietEndMinute ?? _settings.quietEndMinute,
      timezone: timezone ?? _settings.timezone,
      dailyNotificationEnabled:
          dailyNotificationEnabled ?? _settings.dailyNotificationEnabled,
      dailyNotificationHour:
          dailyNotificationHour ?? _settings.dailyNotificationHour,
      dailyNotificationMinute:
          dailyNotificationMinute ?? _settings.dailyNotificationMinute,
      notifyOnOverdue: notifyOnOverdue ?? _settings.notifyOnOverdue,
      appIconBadge: appIconBadge ?? _settings.appIconBadge,
      groupNotifications: groupNotifications ?? _settings.groupNotifications,
      portableBackupReminderEnabled:
          portableBackupReminderEnabled ??
          _settings.portableBackupReminderEnabled,
      content: content ?? _settings.content,
    );
    _syncLocalTimezone();
  }

  /// Keeps the "wall clock" of the timezone package aligned with the zone the
  /// user configured, so quiet hours, `remindOnDay` and the daily summary are
  /// evaluated with the user's local hour - not UTC.
  static void _syncLocalTimezone() {
    ensureTimezonesInitialized();
    final location = _resolveConfiguredLocation(_settings.timezone);
    if (location == null) return;
    try {
      tz.setLocalLocation(location);
    } catch (e, st) {
      logError('notification_service.dart - setLocalLocation failed', e, st);
    }
  }

  static tz.Location? _resolveConfiguredLocation(String? identifier) {
    if (identifier == null || identifier.isEmpty) return null;
    try {
      return tz.getLocation(identifier);
    } catch (_) {
      return null;
    }
  }

  // ─── Inicialización ────────────────────────────────────────────────────────

  static Future<void> init() async {
    if (_initialized) return;

    ensureTimezonesInitialized();
    try {
      // The configured zone wins once settings have been loaded; before that
      // (cold start) fall back to the device timezone so quiet hours and the
      // daily summary already use the user's real local hour.
      final configured = _resolveConfiguredLocation(_settings.timezone);
      final device = _resolveConfiguredLocation(await detectDeviceTimezone());
      // A zone explicitly configured in Settings must win over the device
      // zone on every cold start, not only after the next configure().
      final location = configured ?? device;
      if (location != null) tz.setLocalLocation(location);
    } catch (e, st) {
      logError('notification_service.dart - operation failed', e, st);
    }

    const androidInit = AndroidInitializationSettings(
      _kAndroidNotificationIcon,
    );
    // Reminders are enabled by default, so the permission is requested by the
    // dedicated setup screen right after onboarding. The Darwin init flags stay
    // disabled; iOS prompts later through requestNotificationPermission().
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    // v21: initialize usa named parameter "settings"
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      ),
      onDidReceiveNotificationResponse: _onTap,
    );

    await _createAndroidChannels();

    _initialized = true;
    try {
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _queueOrNavigate(launchDetails?.notificationResponse?.payload);
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Could not inspect notification launch details',
        category: LogCategory.notification,
        error: error,
        stack: stack,
      );
    }
    // The permission dialog is requested from the permission setup screen or
    // the notifications toggle, never from this init: it also runs during
    // startup, before the user has seen any explanation.
    AppLogger().info(
      'NotificationService initialized',
      category: LogCategory.notification,
    );
  }

  /// Creates the Android channels with the current app language. Channel
  /// labels are stored by the OS, so they have to be recreated when the
  /// language changes; `_channelLanguage` avoids a platform call on every
  /// settings sync.
  static Future<void> _createAndroidChannels() async {
    if (!Platform.isAndroid) return;
    final l10n = currentLocalizations();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _kChannelId,
        l10n.notifChannelTasksName,
        description: l10n.notifChannelTasksDesc,
        importance: Importance.high,
        enableVibration: true,
        playSound: true,
      ),
    );
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _kSummaryChannelId,
        l10n.notifChannelSummaryName,
        description: l10n.notifChannelSummaryDesc,
        importance: Importance.defaultImportance,
        enableVibration: false,
        playSound: false,
      ),
    );
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _kBackupReminderChannelId,
        l10n.notifChannelBackupName,
        description: l10n.notifChannelBackupDesc,
        importance: Importance.defaultImportance,
        enableVibration: false,
        playSound: true,
      ),
    );
    // Android 8+ locks sound/vibration to the channel id, so each event-type
    // sound choice needs a stable channel of its own.
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _kEventChannelId,
        l10n.notifChannelTasksName,
        description: l10n.notifChannelTasksDesc,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _kEventSilentChannelId,
        l10n.notifChannelTasksName,
        description: l10n.notifChannelTasksDesc,
        importance: Importance.high,
        playSound: false,
        enableVibration: false,
      ),
    );
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _kEventVibrationChannelId,
        l10n.notifChannelTasksName,
        description: l10n.notifChannelTasksDesc,
        importance: Importance.high,
        playSound: false,
        enableVibration: true,
      ),
    );
    _channelLanguage = currentLanguageCode();
  }

  /// Recreates the Android channel labels when the app language changed.
  static Future<void> refreshChannels() async {
    if (!_initialized || !Platform.isAndroid) return;
    if (_channelLanguage == currentLanguageCode()) return;
    await _createAndroidChannels();
  }

  /// Requests OS permission only after the user explicitly enables reminders.
  /// Exact-alarm access has its own explicit control in notification settings;
  /// scheduling falls back to an inexact alarm while it is not granted.
  static Future<bool> requestNotificationPermission() async {
    if (!_initialized) await init();
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final requestResult = await android?.requestNotificationsPermission();
      final enabled = await android?.areNotificationsEnabled();
      return enabled ?? requestResult ?? true;
    }
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    if (Platform.isMacOS) {
      final macos = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      return await macos?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  /// Whether the OS will currently deliver notifications from this app.
  ///
  /// Used by the permission setup screen and the persistent warning banner.
  /// Unsupported platforms and unexpected channel errors count as enabled so a
  /// missing plugin cannot block the UI in tests or on desktop.
  static Future<bool> areNotificationsEnabled() async {
    if (!_initialized) return true;
    try {
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.areNotificationsEnabled() ?? true;
      }
      if (Platform.isIOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final options = await ios?.checkPermissions();
        return options == null ||
            options.isEnabled ||
            options.isProvisionalEnabled;
      }
      if (Platform.isMacOS) {
        final macos = _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        final options = await macos?.checkPermissions();
        return options == null ||
            options.isEnabled ||
            options.isProvisionalEnabled;
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Could not check notification permission',
        category: LogCategory.notification,
        error: error,
        stack: stack,
      );
    }
    return true;
  }

  /// Opens the per-app notification settings screen. Used after a permanent
  /// denial, when the in-app permission dialog can no longer appear.
  static Future<void> openNotificationSettings() =>
      PlatformChannel.openNotificationSettings();

  /// Whether Android will let the app use exact alarms right now.
  ///
  /// Other platforms always return true because their notification schedulers
  /// do not require this special permission.
  static Future<bool> canScheduleExactAlarms() => _canScheduleExactAlarms();

  /// Opens the Android exact-alarm permission screen and re-checks the result.
  ///
  /// Returns false when the user comes back without granting access; callers
  /// can keep scheduling inexact alarms instead of failing.
  static Future<bool> requestExactAlarmsPermission() async {
    if (!Platform.isAndroid) return true;
    // This only opens a system screen; it does not depend on initialize()
    // having created the channels, so a failed startup cannot block it.
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestExactAlarmsPermission();
      return await _canScheduleExactAlarms();
    } catch (error, stack) {
      AppLogger().warning(
        'Could not request exact-alarm permission',
        category: LogCategory.notification,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  static void _onTap(NotificationResponse response) {
    AppLogger().info(
      'Notification tapped: ${response.payload}',
      category: LogCategory.notification,
    );
    _queueOrNavigate(response.payload);
  }

  /// Route and arguments a notification payload opens, or null when the
  /// payload is informational and tapping it must not navigate.
  @visibleForTesting
  static ({String route, Object? arguments})? notificationTargetFor(
    String? payload,
  ) {
    if (payload == null || payload.isEmpty) return null;
    if (payload == _dailySummaryPayload) return null;
    if (payload == portableBackupReminderPayload) {
      return (route: AppRoutes.data, arguments: null);
    }
    if (payload == officialNotificationsPayload) {
      return (route: AppRoutes.inbox, arguments: null);
    }
    if (payload.startsWith(_eventPayloadPrefix)) {
      final eventId = payload.substring(_eventPayloadPrefix.length);
      return eventId.isEmpty
          ? null
          : (route: AppRoutes.eventDetail, arguments: eventId);
    }
    if (payload.startsWith(_taskPayloadPrefix)) {
      final taskId = payload.substring(_taskPayloadPrefix.length);
      return taskId.isEmpty
          ? null
          : (route: AppRoutes.taskDetail, arguments: taskId);
    }
    return null;
  }

  static void _queueOrNavigate(String? payload) {
    if (notificationTargetFor(payload) == null) return;

    final navigator = appNavigatorKey.currentState;
    if (navigator == null) {
      _pendingNavigationPayload = payload;
      return;
    }
    _pendingNavigationPayload = null;
    _openPayload(payload!, navigator);
  }

  static void _openPayload(String payload, NavigatorState navigator) {
    final target = notificationTargetFor(payload);
    if (target == null) return;
    navigator.pushNamed(target.route, arguments: target.arguments);
  }

  /// Opens the route saved from a notification tap during cold startup.
  static void openPendingNotificationRoute() {
    final payload = _pendingNavigationPayload;
    final navigator = appNavigatorKey.currentState;
    if (payload == null || navigator == null) return;
    _pendingNavigationPayload = null;
    _openPayload(payload, navigator);
  }

  // ─── Detalles ──────────────────────────────────────────────────────────────

  static NotificationDetails get _details {
    final group = _settings.groupNotifications;
    final badge = _settings.appIconBadge;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _kChannelId,
        currentLocalizations().notifChannelTasksName,
        channelDescription: currentLocalizations().notifChannelTasksDesc,
        icon: _kAndroidNotificationIcon,
        importance: Importance.high,
        priority: Priority.high,
        enableVibration: true,
        // Keep task titles and details off the lock screen: the app lock can
        // hide the UI, but a public notification would still show its text.
        visibility: NotificationVisibility.private,
        // Bundling is opt-in: without it each reminder keeps its own entry.
        groupKey: group ? _kGroupId : null,
        groupAlertBehavior: group
            ? GroupAlertBehavior.summary
            : GroupAlertBehavior.all,
        // The launcher decides whether to render the count or a dot; the
        // count is kept in sync by rescheduleAll.
        number: badge ? _badgeCount : null,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: badge,
        presentSound: true,
        threadIdentifier: group ? _kGroupId : null,
      ),
    );
  }

  static NotificationDetails _quietDetails({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required bool presentSound,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      icon: _kAndroidNotificationIcon,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      enableVibration: false,
      visibility: NotificationVisibility.private,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: false,
      presentSound: presentSound,
    ),
  );

  static NotificationDetails get _summaryDetails => _quietDetails(
    channelId: _kSummaryChannelId,
    channelName: currentLocalizations().notifChannelSummaryName,
    channelDescription: currentLocalizations().notifChannelSummaryDesc,
    presentSound: false,
  );

  static NotificationDetails get _backupReminderDetails => _quietDetails(
    channelId: _kBackupReminderChannelId,
    channelName: currentLocalizations().notifChannelBackupName,
    channelDescription: currentLocalizations().notifChannelBackupDesc,
    presentSound: true,
  );

  static NotificationDetails _eventDetailsFor(NotificationSound sound) {
    final channel = switch (sound) {
      NotificationSound.silent => _kEventSilentChannelId,
      NotificationSound.vibration => _kEventVibrationChannelId,
      NotificationSound.default_ ||
      NotificationSound.ringtone => _kEventChannelId,
    };
    final playSound =
        sound == NotificationSound.default_ ||
        sound == NotificationSound.ringtone;
    final vibrate =
        sound == NotificationSound.default_ ||
        sound == NotificationSound.vibration;
    final l10n = currentLocalizations();
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        l10n.notifChannelTasksName,
        channelDescription: l10n.notifChannelTasksDesc,
        icon: _kAndroidNotificationIcon,
        importance: Importance.high,
        priority: Priority.high,
        playSound: playSound,
        enableVibration: vibrate,
        visibility: NotificationVisibility.private,
        number: _settings.appIconBadge ? _badgeCount : null,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: _settings.appIconBadge,
        presentSound: playSound,
      ),
    );
  }

  // ─── API pública ───────────────────────────────────────────────────────────

  static Future<void> scheduleTaskReminders(Task task) =>
      _enqueueReschedule(() => _scheduleTaskRemindersNow(task));

  static Future<void> _scheduleTaskRemindersNow(
    Task task, {
    bool clearExisting = true,
  }) async {
    if (!_initialized) return;
    // A task may have old notifications scheduled before the user disabled
    // notifications. Always clear those stale reminders before honoring the
    // current preference or checking the task's new due date/status.
    if (clearExisting) await _cancelTaskRemindersNow(task.id);
    if (!_settings.notificationsEnabled) return;

    final dueDate = task.dueDate;
    if (dueDate == null || !task.isActive) return;
    final payload = '$_taskPayloadPrefix${task.id}';

    final now = tz.TZDateTime.now(tz.local);
    final reminderBase = task.reminderBase ?? dueDate;
    final tzDue = _localWallClock(reminderBase);

    // Two reminders can land on the same minute (a custom reminder of 60
    // minutes and the one-hour reminder): the user would get the same
    // notification twice.
    final scheduledTriggers = <int>{};

    // 1️⃣ Recordatorio personalizado
    final remind =
        task.reminderMinutesBefore ?? _settings.defaultReminderMinutes;
    if (remind > 0) {
      final trigger = _deferredForQuietHours(
        tzDue.subtract(Duration(minutes: remind)),
        notAfter: tzDue,
      );
      if (trigger != null &&
          trigger.isAfter(now) &&
          scheduledTriggers.add(trigger.millisecondsSinceEpoch)) {
        await _schedule(
          id: _notificationId('${task.id}_custom'),
          title: _buildTitle(_settings.content.customTitle, {
            'title': task.title,
          }),
          body: _renderTemplate(_settings.content.customBody, {
            'time': _timeUntil(reminderBase),
          }),
          scheduledDate: trigger,
          payload: payload,
        );
      }
    }

    // 2️⃣ 24 horas antes (solo si está habilitado)
    if (_settings.remind24h) {
      final minus24h = _deferredForQuietHours(
        tzDue.subtract(const Duration(hours: 24)),
        notAfter: tzDue,
      );
      if (minus24h != null &&
          minus24h.isAfter(now) &&
          scheduledTriggers.add(minus24h.millisecondsSinceEpoch)) {
        await _schedule(
          id: _notificationId('${task.id}_24h'),
          title: _buildTitle(_settings.content.twentyFourTitle, {
            'title': task.title,
          }),
          body: _renderTemplate(_settings.content.twentyFourBody, {
            'date': _formatDate(dueDate),
          }),
          scheduledDate: minus24h,
          payload: payload,
        );
      }
    }

    // 3️⃣ 1 hora antes (solo si está habilitado)
    if (_settings.remind1h) {
      final minus1h = _deferredForQuietHours(
        tzDue.subtract(const Duration(hours: 1)),
        notAfter: tzDue,
      );
      if (minus1h != null &&
          minus1h.isAfter(now) &&
          scheduledTriggers.add(minus1h.millisecondsSinceEpoch)) {
        await _schedule(
          id: _notificationId('${task.id}_1h'),
          title: _buildTitle(_settings.content.oneHourTitle, {
            'title': task.title,
          }),
          body: _renderTemplate(_settings.content.oneHourBody, {
            'date': _formatDate(dueDate),
          }),
          scheduledDate: minus1h,
          payload: payload,
        );
      }
    }

    // 4️⃣ Al momento del vencimiento (tarea vencida)
    if (_settings.notifyOnOverdue) {
      final tzOverdue = _localWallClock(task.overdueBase ?? dueDate);
      final overdueAt = _deferredForQuietHours(tzOverdue);
      if (overdueAt != null &&
          overdueAt.isAfter(now) &&
          scheduledTriggers.add(overdueAt.millisecondsSinceEpoch)) {
        await _schedule(
          id: _notificationId('${task.id}_overdue'),
          title: _buildTitle(_settings.content.overdueTitle, {
            'title': task.title,
          }),
          body: _renderTemplate(_settings.content.overdueBody, {
            'date': _formatDate(dueDate),
          }),
          scheduledDate: overdueAt,
          payload: payload,
        );
      }
    }
  }

  static Future<void> cancelTaskReminders(String taskId) =>
      _enqueueReschedule(() => _cancelTaskRemindersNow(taskId));

  static Future<void> _cancelTaskRemindersNow(String taskId) async {
    if (!_initialized) return;
    await Future.wait([
      _plugin.cancel(id: _notificationId('${taskId}_custom')),
      _plugin.cancel(id: _notificationId('${taskId}_24h')),
      _plugin.cancel(id: _notificationId('${taskId}_1h')),
      _plugin.cancel(id: _notificationId('${taskId}_overdue')),
    ]);
  }

  static Future<void> cancelAll() => _enqueueReschedule(_cancelAllNow);

  static Future<void> _cancelAllNow() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
    _badgeCount = 0;
  }

  static Future<void> scheduleRecurringReminders(
    RecurrenceRule rule,
    String taskId,
    String title,
    DateTime dueDate, {
    DateTime? anchor,
    bool dateOnly = false,
  }) => _enqueueReschedule(
    () => _scheduleRecurringRemindersNow(
      rule,
      taskId,
      title,
      dueDate,
      anchor: anchor,
      dateOnly: dateOnly,
    ),
  );

  static Future<void> _scheduleRecurringRemindersNow(
    RecurrenceRule rule,
    String taskId,
    String title,
    DateTime dueDate, {
    DateTime? anchor,
    bool dateOnly = false,
    bool clearExisting = true,
  }) async {
    if (!_initialized) return;
    // Clear reminders left behind by an earlier enabled configuration before
    // returning for a disabled notification preference.
    if (clearExisting) await _cancelRecurringRemindersNow(taskId);
    if (!_settings.notificationsEnabled) return;

    final now = tz.TZDateTime.now(tz.local);
    const maxOccurrences = _maxRecurringReminders;
    // A rule whose triggers always fall inside quiet hours would otherwise
    // advance occurrences forever without scheduling anything. The cap also
    // bounds the walk over the history of an old series.
    const maxScan = 4000;

    final reminderDue = dateOnly
        ? DateTime(dueDate.year, dueDate.month, dueDate.day, 9)
        : dueDate;
    final seriesAnchor = anchor ?? reminderDue;
    DateTime? current = rule.nextOccurrence(reminderDue, anchor: seriesAnchor);
    int idx = 0;
    int scanned = 0;

    while (current != null && idx < maxOccurrences && scanned < maxScan) {
      scanned++;
      final tzCurrent = _localWallClock(current);
      if (!tzCurrent.isAfter(now)) {
        // The occurrence is already past: jump over the history instead of
        // walking it, or an old series would give up before reaching today.
        final skipped = _skipPastOccurrence(current, now, rule);
        if (skipped != null) {
          if (!recurringOccurrenceWithinRule(rule, skipped, seriesAnchor)) {
            break;
          }
          current = skipped;
          continue;
        }
      }
      final fireAt = _deferredForQuietHours(tzCurrent);
      if (fireAt != null && fireAt.isAfter(now)) {
        await _schedule(
          id: _notificationId('${taskId}_recur_$idx'),
          title: _buildTitle(_settings.content.recurringTitle, {
            'title': title,
          }),
          body: _renderTemplate(_settings.content.recurringBody, {
            'date': _formatDate(current),
          }),
          scheduledDate: fireAt,
          payload: '$_taskPayloadPrefix$taskId',
        );
        idx++;
      }
      current = rule.nextOccurrence(current, anchor: seriesAnchor);
    }
  }

  /// Whether a fast-forwarded occurrence is still part of the rule's finite
  /// end date and count.
  @visibleForTesting
  static bool recurringOccurrenceWithinRule(
    RecurrenceRule rule,
    DateTime occurrence,
    DateTime anchor,
  ) {
    final end = rule.endDate;
    if (end != null &&
        DateTime(
          occurrence.year,
          occurrence.month,
          occurrence.day,
        ).isAfter(DateTime(end.year, end.month, end.day))) {
      return false;
    }
    final count = rule.count;
    if (count != null) {
      final index = rule.occurrenceIndex(occurrence, anchor);
      if (index < 0 || index >= count) return false;
    }
    return true;
  }

  /// Moves a cursor that is still in the past close to the present, keeping
  /// the phase of the series. Returns null when the rule has to be walked one
  /// occurrence at a time.
  static DateTime? _skipPastOccurrence(
    DateTime current,
    tz.TZDateTime now,
    RecurrenceRule rule,
  ) {
    final days = now.difference(_localWallClock(current)).inDays;
    if (days <= 0) return null;
    final interval = rule.interval < 1 ? 1 : rule.interval;
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        final steps = days ~/ interval + 1;
        return addCalendarDays(current, steps * interval);
      case RecurrenceFrequency.weekly:
        // A rule with selected weekdays has to be walked: the jump would
        // land on a weekday of the next span and skip the first one.
        if (rule.normalizedDaysOfWeek.isNotEmpty) return null;
        final steps = days ~/ (7 * interval) + 1;
        return addCalendarDays(current, steps * 7 * interval);
      case RecurrenceFrequency.monthly:
      case RecurrenceFrequency.yearly:
        return null;
    }
  }

  static Future<void> cancelRecurringReminders(String taskId) =>
      _enqueueReschedule(() => _cancelRecurringRemindersNow(taskId));

  static Future<void> _cancelRecurringRemindersNow(String taskId) async {
    if (!_initialized) return;
    // Keep cancelling the old 20-slot range so upgrades clear the reminders
    // scheduled by earlier builds.
    await Future.wait(
      List.generate(
        _recurringCancelSlots,
        (i) => _plugin.cancel(id: _notificationId('${taskId}_recur_$i')),
      ),
    );
  }

  static Future<void> scheduleDailySummary(
    List<Task> tasks,
  ) => _enqueueReschedule(() async {
    if (!_initialized) return;
    if (!_settings.notificationsEnabled ||
        !_settings.dailyNotificationEnabled) {
      await cancelDailySummary();
      return;
    }

    await cancelDailySummary();

    try {
      final location =
          _resolveConfiguredLocation(_settings.timezone) ?? tz.local;
      final first = nextDailySummaryAt(
        location: location,
        now: DateTime.now(),
        hour: _settings.dailyNotificationHour,
        minute: _settings.dailyNotificationMinute,
      );

      // A repeating notification repeats the body it was created with, so a
      // "3 tasks today" summary stayed at 3 forever. Schedule one shot per day
      // instead and recompute the count for each date.
      for (var offset = 0; offset < _dailySummaryDays; offset++) {
        final scheduledDate = tz.TZDateTime(
          location,
          first.year,
          first.month,
          first.day + offset,
          first.hour,
          first.minute,
        );
        // The daily summary is a notification like any other: if its time
        // falls inside quiet hours, move it to the end of the window and count
        // the tasks of the day it actually lands on.
        final deferred = _deferredForQuietHours(scheduledDate);
        if (deferred == null) continue;
        final taskCount = tasks.where((t) {
          final dueDate = t.dueDate;
          return dueDate != null &&
              t.isActive &&
              dueDate.year == deferred.year &&
              dueDate.month == deferred.month &&
              dueDate.day == deferred.day;
        }).length;
        final body = taskCount > 0
            ? _renderTemplate(_settings.content.dailyBodyWithTasks, {
                'count': '$taskCount',
              })
            : _settings.content.dailyBodyNoTasks;

        await _schedule(
          id: _notificationId('daily_summary_$offset'),
          title: _buildTitle(_settings.content.dailyTitle, const {}),
          body: body,
          scheduledDate: deferred,
          notificationDetails: _summaryDetails,
          payload: _dailySummaryPayload,
        );
      }
    } catch (e, st) {
      logError(
        'notification_service.dart - daily summary scheduling failed',
        e,
        st,
      );
    }
  });

  /// Next occurrence of the configured daily time in [location].
  ///
  /// Built from calendar fields instead of adding 24 hours: on a DST change
  /// `add(Duration(days: 1))` moves the wall clock by an hour, so a 07:00
  /// summary could arrive at 06:00 or 08:00 the next day.
  @visibleForTesting
  static tz.TZDateTime nextDailySummaryAt({
    required tz.Location location,
    required DateTime now,
    required int hour,
    required int minute,
  }) {
    final safeHour = hour < 0 ? 0 : (hour > 23 ? 23 : hour);
    final safeMinute = minute < 0 ? 0 : (minute > 59 ? 59 : minute);
    final localNow = tz.TZDateTime.from(now, location);
    var target = tz.TZDateTime(
      location,
      localNow.year,
      localNow.month,
      localNow.day,
      safeHour,
      safeMinute,
    );
    if (!target.isAfter(localNow)) {
      target = tz.TZDateTime(
        location,
        localNow.year,
        localNow.month,
        localNow.day + 1,
        safeHour,
        safeMinute,
      );
    }
    return target;
  }

  static Future<void> cancelDailySummary() async {
    if (!_initialized) return;
    await Future.wait([
      _plugin.cancel(id: _notificationId('daily_summary')),
      for (var offset = 0; offset < _dailySummaryDays; offset++)
        _plugin.cancel(id: _notificationId('daily_summary_$offset')),
    ]);
  }

  /// Schedules one reminder 30 days after the last portable backup export.
  /// Overdue or missing exports are left to the in-app notice in Management of
  /// data instead of repeating a daily alarm.
  static Future<void> schedulePortableBackupReminder({
    required DateTime? lastExportedAt,
  }) => _enqueueReschedule(() async {
    if (!_initialized) return;
    await _cancelPortableBackupReminderNow();
    if (!_settings.notificationsEnabled ||
        !_settings.portableBackupReminderEnabled ||
        lastExportedAt == null) {
      return;
    }
    try {
      final location =
          _resolveConfiguredLocation(_settings.timezone) ?? tz.local;
      final due = portableBackupReminderDueAt(
        location: location,
        now: DateTime.now(),
        lastExportedAt: lastExportedAt,
      );
      if (due == null) return;
      final deferred = _deferredForQuietHours(due);
      if (deferred == null) return;
      final l10n = currentLocalizations();
      await _schedule(
        id: _notificationId(portableBackupReminderPayload),
        title: l10n.backupReminderNotificationTitle,
        body: l10n.backupReminderNotificationBody,
        scheduledDate: deferred,
        notificationDetails: _backupReminderDetails,
        payload: portableBackupReminderPayload,
      );
    } catch (e, st) {
      logError(
        'notification_service.dart - portable backup reminder scheduling failed',
        e,
        st,
      );
    }
  });

  @visibleForTesting
  static tz.TZDateTime? portableBackupReminderDueAt({
    required tz.Location location,
    required DateTime now,
    required DateTime? lastExportedAt,
  }) {
    if (lastExportedAt == null) return null;
    final exported = tz.TZDateTime.from(lastExportedAt, location);
    final due = tz.TZDateTime(
      location,
      exported.year,
      exported.month,
      exported.day + 30,
      9,
    );
    return due.isAfter(now) ? due : null;
  }

  static Future<void> _cancelPortableBackupReminderNow() async {
    if (!_initialized) return;
    await _plugin.cancel(
      id: _notificationId(portableBackupReminderPayload),
    );
  }

  static Future<void> rescheduleAll(List<Task> tasks) => _enqueueReschedule(
    () async {
      if (!_initialized) return;
      await _cancelAllNow();
      // User actions can add or remove tasks while this runs; iterating the
      // provider list directly would throw ConcurrentModificationError after
      // cancelAll() had already removed every reminder.
      final snapshot = List<Task>.of(tasks)
        ..sort((first, second) {
          final dueCompare = (first.dueDate ?? DateTime(9999)).compareTo(
            second.dueDate ?? DateTime(9999),
          );
          if (dueCompare != 0) return dueCompare;
          return second.priority.index.compareTo(first.priority.index);
        });
      final now = DateTime.now();
      final endOfToday = DateTime(now.year, now.month, now.day + 1);
      _badgeCount = snapshot.where((task) {
        final due = task.dueDate;
        return task.isActive && due != null && due.isBefore(endOfToday);
      }).length;
      var pending = Platform.isIOS ? await _pendingNotificationCount() : 0;
      for (final task in snapshot) {
        if (Platform.isIOS && pending >= _iosTaskReminderBudget) break;
        await _scheduleTaskRemindersNow(task, clearExisting: false);
        if (task.isActive && task.recurrence != null && task.dueDate != null) {
          if (Platform.isIOS && pending >= _iosTaskReminderBudget) break;
          await _scheduleRecurringRemindersNow(
            task.recurrence!,
            task.id,
            task.title,
            task.dueDate!,
            anchor: task.recurrenceAnchor ?? task.dueDate,
            dateOnly: task.isDateOnlyDue,
            clearExisting: false,
          );
        }
        if (Platform.isIOS) {
          pending = await _pendingNotificationCount();
        }
      }
    },
  );

  static Future<int> _pendingNotificationCount() async {
    try {
      return (await _plugin.pendingNotificationRequests()).length;
    } catch (_) {
      return 0;
    }
  }

  /// Slots scheduled per event. Five future occurrences are enough to cover
  /// the next weeks without filling the iOS pending-notification budget.
  static const int _kEventReminderSlots = 5;

  /// Cancellation keeps the old 20-slot range so an upgrade also removes the
  /// reminders scheduled by earlier builds.
  static const int _kEventReminderCancelSlots = 20;

  static Future<void> scheduleEventReminders({
    required Event event,
    required int? defaultReminderMinutes,
    required List<int> additionalReminders,
    required bool remindOnDay,
    required int remindOnDayHour,
    bool respectQuietHours = true,
    NotificationSound notificationSound = NotificationSound.default_,
  }) => _enqueueReschedule(
    () => _scheduleEventRemindersNow(
      event: event,
      defaultReminderMinutes: defaultReminderMinutes,
      additionalReminders: additionalReminders,
      remindOnDay: remindOnDay,
      remindOnDayHour: remindOnDayHour,
      respectQuietHours: respectQuietHours,
      notificationSound: notificationSound,
    ),
  );

  static Future<void> _scheduleEventRemindersNow({
    required Event event,
    required int? defaultReminderMinutes,
    required List<int> additionalReminders,
    required bool remindOnDay,
    required int remindOnDayHour,
    bool respectQuietHours = true,
    NotificationSound notificationSound = NotificationSound.default_,
  }) async {
    if (!_initialized) return;
    // Clear reminders left behind by an earlier enabled configuration before
    // returning for disabled notifications or a deleted event.
    await _cancelEventRemindersNow(event.id);
    if (!_settings.notificationsEnabled) return;
    if (event.isDeleted) return;
    if (event.reminderMinutesBefore == kEventNoReminder) return;

    final now = tz.TZDateTime.now(tz.local);
    final payload = '$_eventPayloadPrefix${event.id}';
    final custom = event.reminderMinutesBefore ?? defaultReminderMinutes;
    // When the event type asks to respect quiet hours, a reminder that falls
    // inside the window is moved to the end of it - but only while it still
    // arrives before the event starts. Otherwise it is dropped, because a
    // reminder for something already happening is noise.
    tz.TZDateTime? scheduleAt(tz.TZDateTime trigger, tz.TZDateTime boundary) {
      if (!respectQuietHours) return trigger;
      return _deferredForQuietHours(trigger, notAfter: boundary);
    }

    final starts = _upcomingOccurrenceStarts(
      event,
      remindOnDay: remindOnDay,
      remindOnDayHour: remindOnDayHour,
      now: now,
    );

    var scheduled = 0;
    for (final start in starts) {
      if (scheduled >= _kEventReminderSlots) break;
      final tzStart = _localWallClock(start);
      final vars = {
        'title': event.title,
        'type': event.eventType.labelOf(currentLocalizations()),
        'date': _formatDate(start, includeTime: !event.allDay),
      };

      // A repeated option, or a custom value also present in the extra list,
      // must not produce the same notification twice.
      final reminderMinutes = <int>{
        if (custom != null && custom >= 0) custom,
        ...additionalReminders.where((minutes) => minutes >= 0),
      };
      for (final minutes in reminderMinutes) {
        if (minutes < 0 || scheduled >= _kEventReminderSlots) continue;
        final trigger = scheduleAt(
          tzStart.subtract(Duration(minutes: minutes)),
          tzStart,
        );
        if (trigger != null && trigger.isAfter(now)) {
          await _scheduleEvent(
            id: _notificationId('${event.id}_evt_${scheduled++}'),
            vars: vars,
            scheduledDate: trigger,
            payload: payload,
            notificationSound: notificationSound,
          );
        }
      }

      if (!remindOnDay || scheduled >= _kEventReminderSlots) continue;
      final dayReminder = tz.TZDateTime(
        tz.local,
        start.year,
        start.month,
        start.day,
        remindOnDayHour,
      );
      // For timed events the day reminder must still precede the start
      // (an all-day event starts at midnight, so its reminder is later).
      final beforeStartOk = event.allDay || dayReminder.isBefore(tzStart);
      final dayTrigger = deferEventDayReminder(
        dayReminder: dayReminder,
        allDay: event.allDay,
        start: tzStart,
        respectQuietHours: respectQuietHours,
      );
      if (dayTrigger != null && dayTrigger.isAfter(now) && beforeStartOk) {
        await _scheduleEvent(
          id: _notificationId('${event.id}_evt_${scheduled++}'),
          vars: vars,
          scheduledDate: dayTrigger,
          payload: payload,
          notificationSound: notificationSound,
        );
      }
    }
  }

  /// Occurrence starts whose reminder window has not fully passed yet,
  /// starting at the event start date. Non-recurring events yield their start
  /// (or nothing when it already passed), so callers never schedule reminders
  /// for events in the past.
  static List<DateTime> _upcomingOccurrenceStarts(
    Event event, {
    required bool remindOnDay,
    required int remindOnDayHour,
    required tz.TZDateTime now,
  }) {
    final rule = event.recurrence;
    if (rule == null) {
      final windowEnd = _occurrenceWindowEnd(
        event.startDate,
        allDay: event.allDay,
        remindOnDay: remindOnDay,
        remindOnDayHour: remindOnDayHour,
      );
      return windowEnd.isAfter(now) ? [event.startDate] : const [];
    }

    // Enough to jump over years of past recurrences without ever looping
    // forever on a malformed rule; the slot cap bounds what is scheduled.
    const maxScan = 6000;
    const maxStarts = 30;
    final starts = <DateTime>[];
    DateTime? current = event.startDate;
    var scanned = 0;
    while (current != null && scanned < maxScan && starts.length < maxStarts) {
      scanned++;
      final windowEnd = _occurrenceWindowEnd(
        current,
        allDay: event.allDay,
        remindOnDay: remindOnDay,
        remindOnDayHour: remindOnDayHour,
      );
      if (windowEnd.isAfter(now)) {
        starts.add(current);
      } else {
        // A daily series started years ago would spend the whole scan budget
        // on past occurrences before reaching today. Jump the cursor, then
        // verify that the finite series still covers it.
        final skipped = _skipPastOccurrence(current, now, rule);
        if (skipped != null) {
          current = skipped;
          final end = rule.endDate;
          if (end != null &&
              DateTime(
                current.year,
                current.month,
                current.day,
              ).isAfter(DateTime(end.year, end.month, end.day))) {
            break;
          }
          final count = rule.count;
          if (count != null) {
            final index = rule.occurrenceIndex(current, event.startDate);
            if (index < 0 || index >= count) break;
          }
          continue;
        }
      }
      current = rule.nextOccurrence(current, anchor: event.startDate);
    }
    return starts;
  }

  @visibleForTesting
  static List<DateTime> upcomingOccurrenceStartsForTesting({
    required Event event,
    required tz.TZDateTime now,
    bool remindOnDay = false,
    int remindOnDayHour = 9,
  }) => _upcomingOccurrenceStarts(
    event,
    remindOnDay: remindOnDay,
    remindOnDayHour: remindOnDayHour,
    now: now,
  );

  /// Moment after which an occurrence can no longer produce a reminder: the
  /// start itself, or the all-day `remindOnDay` trigger when it is later.
  static tz.TZDateTime _occurrenceWindowEnd(
    DateTime start, {
    required bool allDay,
    required bool remindOnDay,
    required int remindOnDayHour,
  }) {
    final tzStart = _localWallClock(start);
    if (!allDay || !remindOnDay) return tzStart;
    final dayReminder = tz.TZDateTime(
      tz.local,
      start.year,
      start.month,
      start.day,
      remindOnDayHour,
    );
    return dayReminder.isAfter(tzStart) ? dayReminder : tzStart;
  }

  static Future<void> _scheduleEvent({
    required int id,
    required Map<String, String> vars,
    required tz.TZDateTime scheduledDate,
    required String payload,
    required NotificationSound notificationSound,
  }) async {
    if (Platform.isIOS &&
        !hasEventReminderSlot(await _pendingNotificationCount())) {
      AppLogger().warning(
        'Event reminder skipped: the iOS pending-notification limit is full',
        category: LogCategory.notification,
      );
      return;
    }
    final content = _settings.content;
    await _schedule(
      id: id,
      title: _buildTitle(content.eventTitle, vars),
      body: _renderTemplate(content.eventBody, vars),
      scheduledDate: scheduledDate,
      payload: payload,
      notificationDetails: _eventDetailsFor(notificationSound),
    );
  }

  static Future<void> cancelEventReminders(String eventId) =>
      _enqueueReschedule(() => _cancelEventRemindersNow(eventId));

  static Future<void> _cancelEventRemindersNow(String eventId) async {
    if (!_initialized) return;
    await Future.wait(
      List.generate(
        _kEventReminderCancelSlots,
        (i) => _plugin.cancel(id: _notificationId('${eventId}_evt_$i')),
      ),
    );
  }

  static Future<void> rescheduleAllEvents(
    List<Event> events,
    EventTypeConfig Function(EventType) configFor,
  ) => _enqueueReschedule(() async {
    if (!_initialized) return;
    for (final event in events) {
      if (event.isDeleted) continue;
      final config = configFor(event.eventType);
      if (!config.notificationsEnabled) {
        // A disabled type needs its old reminders removed.
        await _cancelEventRemindersNow(event.id);
        continue;
      }
      // The "now" variant is already inside this reschedule queue.
      await _scheduleEventRemindersNow(
        event: event,
        defaultReminderMinutes: config.defaultReminderMinutes,
        additionalReminders: config.additionalReminders,
        remindOnDay: config.remindOnDay,
        remindOnDayHour: config.remindOnDayHour,
        respectQuietHours: config.respectQuietHours,
        notificationSound: config.notificationSound,
      );
    }
  });

  /// Shows an immediate local notification and reports whether the OS
  /// actually received it. Returns false when notifications are disabled or
  /// the permission is missing, so callers can retry later instead of marking
  /// the message as shown.
  static Future<bool> showInstantNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_initialized) await init();
    if (!_settings.notificationsEnabled) return false;
    if (!await areNotificationsEnabled()) return false;
    await _plugin.show(
      // A fixed zero made every instant message overwrite the previous one.
      id: 900000 + (_instantNotificationId++ % 100000),
      title: title,
      body: body,
      notificationDetails: _details,
      payload: payload,
    );
    return true;
  }

  // ─── Helpers privados ──────────────────────────────────────────────────────

  static String renderNotificationTitle(
    String template,
    Map<String, String> variables,
  ) {
    return _buildTitle(template, variables);
  }

  static String renderNotificationBody(
    String template,
    Map<String, String> variables,
  ) {
    return _renderTemplate(template, variables);
  }

  static String _renderTemplate(
    String template,
    Map<String, String> variables,
  ) {
    var result = template;
    for (final entry in variables.entries) {
      result = result.replaceAll('{${entry.key}}', entry.value);
    }
    return result.trim();
  }

  static String _buildTitle(String template, Map<String, String> variables) {
    return _renderTemplate(template, variables);
  }

  /// Exact alarms are optional on Android 12+. Asking first avoids a
  /// guaranteed `exact_alarms_not_permitted` exception and its stack trace
  /// when the user has not granted the special permission.
  static Future<bool> _canScheduleExactAlarms() async {
    if (!Platform.isAndroid) return true;
    if (_inRescheduleBatch) {
      final cached = _batchExactAllowed;
      if (cached != null) return cached;
    }
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final allowed = await android?.canScheduleExactNotifications() ?? false;
      if (_inRescheduleBatch) _batchExactAllowed = allowed;
      return allowed;
    } catch (error, stack) {
      AppLogger().warning(
        'Could not check exact-alarm permission; scheduling inexact',
        category: LogCategory.notification,
        error: error,
        stack: stack,
      );
      if (_inRescheduleBatch) _batchExactAllowed = false;
      return false;
    }
  }

  @visibleForTesting
  static AndroidScheduleMode scheduleMode({required bool exactAllowed}) =>
      exactAllowed
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  static Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    NotificationDetails? notificationDetails,
    DateTimeComponents? matchDateTimeComponents,
    String? payload,
  }) async {
    final exactAllowed = await _canScheduleExactAlarms();

    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: notificationDetails ?? _details,
      androidScheduleMode: mode,
      matchDateTimeComponents: matchDateTimeComponents,
      payload: payload,
    );

    try {
      await schedule(scheduleMode(exactAllowed: exactAllowed));
    } catch (error, stack) {
      if (!exactAllowed) {
        AppLogger().error(
          'Notification scheduling failed',
          category: LogCategory.notification,
          error: error,
          stack: stack,
        );
        return;
      }
      // The permission can be revoked between the check and the call.
      AppLogger().warning(
        'Exact notification scheduling failed; retrying inexact',
        category: LogCategory.notification,
        error: error,
      );
      try {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
      } catch (fallbackError, fallbackStack) {
        AppLogger().error(
          'Notification scheduling failed',
          category: LogCategory.notification,
          error: fallbackError,
          stack: fallbackStack,
        );
      }
    }
  }

  /// Date and (unless [includeTime] is false) time in the patterns selected in
  /// Settings, so a 12-hour clock or ISO date reaches notifications too.
  @visibleForTesting
  static String formatReminderDate(DateTime date, {bool includeTime = true}) =>
      _formatDate(date, includeTime: includeTime);

  static String _formatDate(DateTime date, {bool includeTime = true}) {
    final day = FormatPrefs.formatDate(date);
    return includeTime ? '$day ${FormatPrefs.formatTime(date)}' : day;
  }

  /// Interprets a stored (naive local) date as wall-clock time in [tz.local].
  ///
  /// Tasks and events keep the time the user picked - "09:00" means 09:00 in
  /// the configured zone - so the fields are rebuilt in `tz.local` instead of
  /// converting an instant: the wall clock stays the same when the configured
  /// zone differs from the device zone, and `TZDateTime` normalizes times that
  /// fall inside a DST gap.
  static tz.TZDateTime _localWallClock(DateTime date) {
    if (date.isUtc) return tz.TZDateTime.from(date, tz.local);
    return tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }

  static bool _isQuietTime(tz.TZDateTime date) {
    if (!_settings.quietHoursEnabled) return false;
    final minutes = date.hour * 60 + date.minute;
    final start = _settings.quietStartHour * 60 + _settings.quietStartMinute;
    final end = _settings.quietEndHour * 60 + _settings.quietEndMinute;
    // The end of the window belongs to the user: a reminder at 08:00 with
    // quiet hours until 08:00 fires right away instead of a day later.
    if (start <= end) return minutes >= start && minutes < end;
    return minutes >= start || minutes < end;
  }

  /// Moves a reminder that would fire inside quiet hours to the end of the
  /// window instead of dropping it.
  ///
  /// A 06:30 reminder used to disappear silently when quiet hours ran until
  /// 08:00. Deferring it keeps the commitment visible, which is the whole point
  /// of a reminder. Reminders that must precede an event or a due time pass it
  /// as [notAfter]; when the moved reminder would land too late it is dropped
  /// (returned null) rather than delivered as a stale one.
  @visibleForTesting
  static tz.TZDateTime? deferForQuietHoursForTesting(
    tz.TZDateTime trigger, {
    tz.TZDateTime? notAfter,
  }) => _deferredForQuietHours(trigger, notAfter: notAfter);

  /// Defers an event's same-day reminder inside quiet hours.
  ///
  /// All-day events start at midnight, so their day reminder is allowed to
  /// land after the start; timed events must still precede the start.
  @visibleForTesting
  static tz.TZDateTime? deferEventDayReminder({
    required tz.TZDateTime dayReminder,
    required bool allDay,
    required tz.TZDateTime start,
    required bool respectQuietHours,
  }) {
    if (!respectQuietHours) return dayReminder;
    return _deferredForQuietHours(dayReminder, notAfter: allDay ? null : start);
  }

  static tz.TZDateTime? _deferredForQuietHours(
    tz.TZDateTime trigger, {
    tz.TZDateTime? notAfter,
  }) {
    if (!_isQuietTime(trigger)) return trigger;
    var candidate = tz.TZDateTime(
      tz.local,
      trigger.year,
      trigger.month,
      trigger.day,
      _settings.quietEndHour,
      _settings.quietEndMinute,
    );
    if (!candidate.isAfter(trigger)) {
      candidate = tz.TZDateTime(
        tz.local,
        trigger.year,
        trigger.month,
        trigger.day + 1,
        _settings.quietEndHour,
        _settings.quietEndMinute,
      );
    }
    if (notAfter != null && candidate.isAfter(notAfter)) return null;
    return candidate;
  }

  static String _timeUntil(DateTime dueDate) {
    final diff = _localWallClock(
      dueDate,
    ).difference(tz.TZDateTime.now(tz.local));
    if (diff.inDays > 0) {
      return currentLocalizations().notificationDueDaysIn(diff.inDays);
    }
    if (diff.inHours > 0) {
      return currentLocalizations().notificationDueHoursIn(diff.inHours);
    }
    final minutes = diff.inMinutes < 0 ? 0 : diff.inMinutes;
    return currentLocalizations().notificationDueMinutesIn(minutes);
  }
}
