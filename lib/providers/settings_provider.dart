// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/storage/settings_storage.dart';
import '../services/storage/storage_recovery_exception.dart';
import '../services/security/pin_credential_hasher.dart';
import '../services/security/secure_value_store.dart';

import '../config/navigation_tabs.dart';
import '../config/design/typography.dart';
import '../config/theme.dart';
import '../services/data_source_settings.dart';
import '../services/app_control_service.dart';
import '../services/changelog_service.dart';
import '../services/notification_service.dart';
import '../services/official_channel.dart';
import '../utils/device_timezone.dart';
import '../utils/format_prefs.dart';
import '../utils/global_settings.dart';
import '../utils/haptic_helper.dart';
import '../utils/logging.dart';

class AppearanceSettings {
  ThemeMode themeMode;
  Color accentColor;
  bool compactMode;
  bool reduceMotion;
  double fontScale;
  bool useDynamicColor;
  String fontFamily;
  double cornerRadius;
  double animationSpeed;
  bool oledBlack;
  bool reduceTransparency;
  Map<String, bool> dashboardSectionVisibility;
  List<String> dashboardSectionOrder;
  List<String> navbarTabOrder;
  bool navbarEnabled;

  /// 'always', 'selected' or 'never' (see [navbarLabelsModes]).
  String navbarLabelsMode;

  static const Map<String, bool> defaultDashboardVisibility = {
    'moduleOverview': true,
    'calendar': true,
    'timeline': true,
    'stats': true,
    'sparkline': true,
    'heatmap': false,
    'chartDonut': false,
    'chartBar': false,
    'overdue': true,
    'recentNotes': true,
  };

  static const List<String> defaultDashboardSectionOrder = [
    'moduleOverview',
    'calendar',
    'timeline',
    'stats',
    'sparkline',
    'heatmap',
    'chartDonut',
    'chartBar',
    'overdue',
    'recentNotes',
  ];

  static const List<String> defaultNavbarTabOrder = [
    'dashboard',
    'tasks',
    'projects',
    'goals',
    'notes',
  ];

  static const int maxNavbarTabs = 5;
  static const int minNavbarTabs = 3;

  /// Accepted values for [navbarLabelsMode]. The setter ignores anything else
  /// so an imported or hand-edited settings file cannot break the bar.
  static const List<String> navbarLabelsModes = ['always', 'selected', 'never'];

  /// Kept in sync with [AppNavTabs.ids] so navigation metadata lives in a
  /// single place.
  static final List<String> allAvailableTabs = AppNavTabs.ids;

  AppearanceSettings({
    this.themeMode = ThemeMode.dark,
    this.accentColor = const Color(0xFF9D4EDD),
    this.compactMode = false,
    this.reduceMotion = false,
    this.fontScale = 1.0,
    this.useDynamicColor = false,
    this.fontFamily = BrainTypography.defaultFontFamily,
    this.cornerRadius = 1.0,
    this.animationSpeed = 1.0,
    this.oledBlack = false,
    this.reduceTransparency = false,
    Map<String, bool>? dashboardSectionVisibility,
    List<String>? dashboardSectionOrder,
    List<String>? navbarTabOrder,
    this.navbarEnabled = true,
    this.navbarLabelsMode = 'always',
  }) : dashboardSectionVisibility =
           dashboardSectionVisibility ?? Map.from(defaultDashboardVisibility),
       dashboardSectionOrder =
           dashboardSectionOrder ?? List.from(defaultDashboardSectionOrder),
       navbarTabOrder = navbarTabOrder ?? List.from(defaultNavbarTabOrder);

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    Color? accentColor,
    bool? compactMode,
    bool? reduceMotion,
    double? fontScale,
    bool? useDynamicColor,
    String? fontFamily,
    double? cornerRadius,
    double? animationSpeed,
    bool? oledBlack,
    bool? reduceTransparency,
    Map<String, bool>? dashboardSectionVisibility,
    List<String>? dashboardSectionOrder,
    List<String>? navbarTabOrder,
    bool? navbarEnabled,
    String? navbarLabelsMode,
  }) => AppearanceSettings(
    themeMode: themeMode ?? this.themeMode,
    accentColor: accentColor ?? this.accentColor,
    compactMode: compactMode ?? this.compactMode,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    fontScale: fontScale ?? this.fontScale,
    useDynamicColor: useDynamicColor ?? this.useDynamicColor,
    fontFamily: fontFamily ?? this.fontFamily,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    animationSpeed: animationSpeed ?? this.animationSpeed,
    oledBlack: oledBlack ?? this.oledBlack,
    reduceTransparency: reduceTransparency ?? this.reduceTransparency,
    dashboardSectionVisibility:
        dashboardSectionVisibility ?? Map.from(this.dashboardSectionVisibility),
    dashboardSectionOrder:
        dashboardSectionOrder ?? List.from(this.dashboardSectionOrder),
    navbarTabOrder: navbarTabOrder ?? List.from(this.navbarTabOrder),
    navbarEnabled: navbarEnabled ?? this.navbarEnabled,
    navbarLabelsMode: navbarLabelsMode ?? this.navbarLabelsMode,
  );
}

class LayoutPreferences {
  String landingTabId;
  int sidebarWidth;
  bool sidebarMainExpanded;
  bool sidebarPlanningExpanded;
  List<String> hiddenTabs;

  /// When enabled, a fresh launch opens the last visited tab instead of
  /// [landingTabId].
  bool resumeLastTab;

  static const String defaultLandingTabId = 'dashboard';
  static const int defaultSidebarWidth = 240;
  static const int minSidebarWidth = 200;
  static const int maxSidebarWidth = 360;

  LayoutPreferences({
    this.landingTabId = defaultLandingTabId,
    this.sidebarWidth = defaultSidebarWidth,
    this.sidebarMainExpanded = true,
    this.sidebarPlanningExpanded = true,
    List<String>? hiddenTabs,
    this.resumeLastTab = false,
  }) : hiddenTabs = hiddenTabs ?? <String>[];

  LayoutPreferences copyWith({
    String? landingTabId,
    int? sidebarWidth,
    bool? sidebarMainExpanded,
    bool? sidebarPlanningExpanded,
    List<String>? hiddenTabs,
    bool? resumeLastTab,
  }) => LayoutPreferences(
    landingTabId: landingTabId ?? this.landingTabId,
    sidebarWidth: sidebarWidth ?? this.sidebarWidth,
    sidebarMainExpanded: sidebarMainExpanded ?? this.sidebarMainExpanded,
    sidebarPlanningExpanded:
        sidebarPlanningExpanded ?? this.sidebarPlanningExpanded,
    hiddenTabs: hiddenTabs ?? List.from(this.hiddenTabs),
    resumeLastTab: resumeLastTab ?? this.resumeLastTab,
  );
}

class FormatPreferences {
  int weekStart;
  String dateFormat;
  bool timeFormat24h;
  String moneySymbolPosition;
  int moneyDecimals;

  static const int defaultWeekStart = DateTime.monday;
  static const String defaultDateFormat = 'dayFirst';
  static const bool defaultTimeFormat24h = true;
  static const String defaultMoneySymbolPosition = 'before';
  static const int defaultMoneyDecimals = 2;

  FormatPreferences({
    this.weekStart = defaultWeekStart,
    this.dateFormat = defaultDateFormat,
    this.timeFormat24h = defaultTimeFormat24h,
    this.moneySymbolPosition = defaultMoneySymbolPosition,
    this.moneyDecimals = defaultMoneyDecimals,
  });

  FormatPreferences copyWith({
    int? weekStart,
    String? dateFormat,
    bool? timeFormat24h,
    String? moneySymbolPosition,
    int? moneyDecimals,
  }) => FormatPreferences(
    weekStart: weekStart ?? this.weekStart,
    dateFormat: dateFormat ?? this.dateFormat,
    timeFormat24h: timeFormat24h ?? this.timeFormat24h,
    moneySymbolPosition: moneySymbolPosition ?? this.moneySymbolPosition,
    moneyDecimals: moneyDecimals ?? this.moneyDecimals,
  );
}

class BehaviorPreferences {
  bool shimmerEnabled;
  bool showSuccessMessages;
  bool notesAutosaveEnabled;
  int toastDurationSeconds;
  Map<String, String> screenDefaults;

  /// Collection screens start with the search/filter header collapsed.
  bool collectionHeadersCollapsed;

  static const bool defaultShimmerEnabled = true;
  static const bool defaultShowSuccessMessages = true;
  static const bool defaultNotesAutosaveEnabled = true;
  static const int defaultToastDurationSeconds = 4;
  static const int minToastDurationSeconds = 1;
  static const int maxToastDurationSeconds = 10;

  static const Map<String, String> defaultScreenDefaults = {
    'tasks_view': 'agenda',
    'tasks_sort': 'priority',
    'notes_view': 'grid',
    'notes_sort': 'updated',
    'projects_view': 'list',
    'projects_sort': 'updated',
    'goals_view': 'list',
    'goals_sort': 'updated',
    'finance_view': 'monthly',
    'diary_view': 'month',
  };

  /// Values every screen default accepts. The UI renders its options from
  /// here so a preference can never be written with a value the screen that
  /// reads it would not understand.
  static const Map<String, List<String>> screenDefaultOptions = {
    'tasks_view': ['list', 'agenda'],
    'tasks_sort': ['priority', 'dueDate', 'title'],
    'notes_view': ['list', 'grid'],
    'notes_sort': ['updated', 'title'],
    'projects_view': ['list', 'board'],
    'projects_sort': ['updated', 'title'],
    'goals_view': ['list', 'board'],
    'goals_sort': ['updated', 'title'],
    'finance_view': ['monthly', 'daily', 'yearly'],
    'diary_view': ['month', 'week', 'year'],
  };

  BehaviorPreferences({
    this.shimmerEnabled = defaultShimmerEnabled,
    this.showSuccessMessages = defaultShowSuccessMessages,
    this.notesAutosaveEnabled = defaultNotesAutosaveEnabled,
    this.toastDurationSeconds = defaultToastDurationSeconds,
    Map<String, String>? screenDefaults,
    this.collectionHeadersCollapsed = false,
  }) : screenDefaults = screenDefaults ?? Map.from(defaultScreenDefaults);

  BehaviorPreferences copyWith({
    bool? shimmerEnabled,
    bool? showSuccessMessages,
    bool? notesAutosaveEnabled,
    int? toastDurationSeconds,
    Map<String, String>? screenDefaults,
    bool? collectionHeadersCollapsed,
  }) => BehaviorPreferences(
    shimmerEnabled: shimmerEnabled ?? this.shimmerEnabled,
    showSuccessMessages: showSuccessMessages ?? this.showSuccessMessages,
    notesAutosaveEnabled: notesAutosaveEnabled ?? this.notesAutosaveEnabled,
    toastDurationSeconds: toastDurationSeconds ?? this.toastDurationSeconds,
    screenDefaults: screenDefaults ?? Map.from(this.screenDefaults),
    collectionHeadersCollapsed:
        collectionHeadersCollapsed ?? this.collectionHeadersCollapsed,
  );
}

class NotificationSettings {
  bool enabled;
  bool remind24h;
  bool remind1h;
  int defaultReminderMinutes;
  bool quietHoursEnabled;
  int quietStartHour;
  int quietStartMinute;
  int quietEndHour;
  int quietEndMinute;
  bool notifyOnOverdue;
  bool appIconBadge;
  bool groupNotifications;
  bool dailyNotificationEnabled;
  bool portableBackupReminderEnabled;
  int dailyNotificationHour;
  int dailyNotificationMinute;
  String timezone;

  /// True when the stored zone was resolved from the device, so a later travel
  /// or OS-zone change should move reminders with it. An explicit choice is
  /// never inferred from "the device happens to be in that zone now".
  bool timezoneFollowsDevice;

  NotificationSettings({
    this.enabled = true,
    this.remind24h = true,
    this.remind1h = true,
    this.defaultReminderMinutes = 30,
    this.quietHoursEnabled = false,
    this.quietStartHour = 22,
    this.quietStartMinute = 0,
    this.quietEndHour = 8,
    this.quietEndMinute = 0,
    this.notifyOnOverdue = true,
    this.appIconBadge = true,
    this.groupNotifications = true,
    this.dailyNotificationEnabled = true,
    this.portableBackupReminderEnabled = true,
    this.dailyNotificationHour = 7,
    this.dailyNotificationMinute = 0,
    this.timezone = kFallbackTimezone,
    this.timezoneFollowsDevice = true,
  });

  TimeOfDay get quietStart =>
      TimeOfDay(hour: quietStartHour, minute: quietStartMinute);
  TimeOfDay get quietEnd =>
      TimeOfDay(hour: quietEndHour, minute: quietEndMinute);
  TimeOfDay get dailyNotificationTime =>
      TimeOfDay(hour: dailyNotificationHour, minute: dailyNotificationMinute);

  NotificationSettings copyWith({
    bool? enabled,
    bool? remind24h,
    bool? remind1h,
    int? defaultReminderMinutes,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietStartMinute,
    int? quietEndHour,
    int? quietEndMinute,
    bool? notifyOnOverdue,
    bool? appIconBadge,
    bool? groupNotifications,
    bool? dailyNotificationEnabled,
    bool? portableBackupReminderEnabled,
    int? dailyNotificationHour,
    int? dailyNotificationMinute,
    String? timezone,
    bool? timezoneFollowsDevice,
  }) => NotificationSettings(
    enabled: enabled ?? this.enabled,
    remind24h: remind24h ?? this.remind24h,
    remind1h: remind1h ?? this.remind1h,
    defaultReminderMinutes:
        defaultReminderMinutes ?? this.defaultReminderMinutes,
    quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
    quietStartHour: quietStartHour ?? this.quietStartHour,
    quietStartMinute: quietStartMinute ?? this.quietStartMinute,
    quietEndHour: quietEndHour ?? this.quietEndHour,
    quietEndMinute: quietEndMinute ?? this.quietEndMinute,
    notifyOnOverdue: notifyOnOverdue ?? this.notifyOnOverdue,
    appIconBadge: appIconBadge ?? this.appIconBadge,
    groupNotifications: groupNotifications ?? this.groupNotifications,
    dailyNotificationEnabled:
        dailyNotificationEnabled ?? this.dailyNotificationEnabled,
    portableBackupReminderEnabled:
        portableBackupReminderEnabled ?? this.portableBackupReminderEnabled,
    dailyNotificationHour: dailyNotificationHour ?? this.dailyNotificationHour,
    dailyNotificationMinute:
        dailyNotificationMinute ?? this.dailyNotificationMinute,
    timezone: timezone ?? this.timezone,
    timezoneFollowsDevice: timezoneFollowsDevice ?? this.timezoneFollowsDevice,
  );
}

class GeneralPreferences {
  String languageCode;
  String countryCode;
  String currencySymbol;
  bool hapticFeedback;
  bool showHolidays;
  String? holidayRegion;
  int holidayColorValue;
  bool showTasksInCalendar;
  bool showProjectsInCalendar;
  String profileDisplayName;
  String profileAvatarEmoji;
  String profileBio;
  String hapticIntensity;
  GeneralPreferences({
    this.languageCode = 'es',
    this.countryCode = 'ES',
    this.currencySymbol = '\$',
    this.hapticFeedback = true,
    this.showHolidays = true,
    this.holidayRegion,
    this.holidayColorValue = 0xFFDC2626,
    this.showTasksInCalendar = true,
    this.showProjectsInCalendar = true,
    this.profileDisplayName = '',
    this.profileAvatarEmoji = '🧠',
    this.profileBio = '',
    this.hapticIntensity = 'medium',
  });

  Locale get locale => Locale(languageCode);

  GeneralPreferences copyWith({
    String? languageCode,
    String? countryCode,
    String? currencySymbol,
    bool? hapticFeedback,
    bool? showHolidays,
    String? holidayRegion,
    bool clearHolidayRegion = false,
    int? holidayColorValue,
    bool? showTasksInCalendar,
    bool? showProjectsInCalendar,
    String? profileDisplayName,
    String? profileAvatarEmoji,
    String? profileBio,
    String? hapticIntensity,
  }) => GeneralPreferences(
    languageCode: languageCode ?? this.languageCode,
    countryCode: countryCode ?? this.countryCode,
    currencySymbol: currencySymbol ?? this.currencySymbol,
    hapticFeedback: hapticFeedback ?? this.hapticFeedback,
    showHolidays: showHolidays ?? this.showHolidays,
    holidayRegion: clearHolidayRegion
        ? null
        : (holidayRegion ?? this.holidayRegion),
    holidayColorValue: holidayColorValue ?? this.holidayColorValue,
    showTasksInCalendar: showTasksInCalendar ?? this.showTasksInCalendar,
    showProjectsInCalendar:
        showProjectsInCalendar ?? this.showProjectsInCalendar,
    profileDisplayName: profileDisplayName ?? this.profileDisplayName,
    profileAvatarEmoji: profileAvatarEmoji ?? this.profileAvatarEmoji,
    profileBio: profileBio ?? this.profileBio,
    hapticIntensity: hapticIntensity ?? this.hapticIntensity,
  );
}

class PrivacySettings {
  bool biometricLockEnabled;
  bool pinLockEnabled;
  String? pinHash;
  int pinLength;
  int lockTimeoutMinutes;
  bool secureScreen;

  PrivacySettings({
    this.biometricLockEnabled = false,
    this.pinLockEnabled = false,
    this.pinHash,
    this.pinLength = 4,
    this.lockTimeoutMinutes = 1,
    this.secureScreen = false,
  });

  PrivacySettings copyWith({
    bool? biometricLockEnabled,
    bool? pinLockEnabled,
    String? pinHash,
    bool clearPinHash = false,
    int? pinLength,
    int? lockTimeoutMinutes,
    bool? secureScreen,
  }) => PrivacySettings(
    biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
    pinLockEnabled: pinLockEnabled ?? this.pinLockEnabled,
    pinHash: clearPinHash ? null : (pinHash ?? this.pinHash),
    pinLength: pinLength ?? this.pinLength,
    lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
    secureScreen: secureScreen ?? this.secureScreen,
  );
}

class SettingsProvider extends ChangeNotifier
    with WidgetsBindingObserver
    implements GlobalSettingsSource, HapticSettingsSource {
  static const String _pinHashStoreKey = 'sgi.app-lock.pin-hash.v1';

  static const String _clockObservationKey = 'last_seen_clock_ms';
  static const String _secureScreenOptInKey = 'secure_screen_opt_in_v1';

  final SettingsStorage _settings;
  final SecureValueStore _secureStore;
  final DateTime Function() _now;

  SettingsProvider({
    required SettingsStorage storage,
    SecureValueStore? secureStore,
    DateTime Function()? clock,
  }) : _settings = storage,
       _secureStore = secureStore ?? PlatformSecureValueStore(),
       _now = clock ?? DateTime.now;

  AppearanceSettings _appearance = AppearanceSettings();
  NotificationSettings _notifications = NotificationSettings();
  GeneralPreferences _preferences = GeneralPreferences();
  PrivacySettings _privacy = PrivacySettings();
  int _pinFailedAttempts = 0;
  DateTime? _pinBlockedUntil;
  final Stopwatch _sessionWatch = Stopwatch()..start();
  Duration _pinSessionRemaining = Duration.zero;
  Duration _pinArmedAtWatch = Duration.zero;
  int _lastSeenClockMs = 0;
  Duration _forwardClockJump = Duration.zero;
  LayoutPreferences _layout = LayoutPreferences();
  FormatPreferences _format = FormatPreferences();
  BehaviorPreferences _behavior = BehaviorPreferences();
  DataSourceConfig _dataSources = const DataSourceConfig();
  NotificationContentSettings _notificationContent =
      NotificationContentSettings.localized();
  String _officialNotificationsCache = '';
  List<String> _recentSearches = const [];
  Set<String> _seenSectionTips = {};
  Set<String> _officialSeenIds = {};
  Set<String> _officialDeliveredIds = {};
  Set<String> _officialNotifiedIds = {};

  bool _isLoaded = false;
  bool _isObservingLifecycle = false;
  Timer? _batchTimer;
  final Map<String, dynamic> _pendingWrites = {};
  Future<bool> _flushQueue = Future<bool>.value(true);
  static const _batchDelay = Duration(milliseconds: 400);
  static const _retryDelay = Duration(seconds: 5);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive/hidden are the last reliable callbacks on iOS and on Android
    // devices that kill the process from the background; waiting for paused
    // could lose the last toggle.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _recordClockObservation();
      _batchTimer?.cancel();
      // Use the retry scheduler instead of a bare flush: a transient write
      // failure must not leave the last security setting only in memory.
      if (_pendingWrites.isNotEmpty) _scheduleFlush(Duration.zero);
    } else if (state == AppLifecycleState.resumed) {
      // Keep the in-memory jump for this session without writing settings on
      // every foreground switch; the next background transition persists it.
      _recordClockObservation(persist: false);
      unawaited(syncDeviceTimezone());
      if (_pendingWrites.isNotEmpty) _scheduleFlush(Duration.zero);
    }
  }

  VoidCallback? onNotificationSettingsChanged;

  static const _settingsKeys = [
    'theme_mode',
    'accent_color',
    'compact_mode',
    'reduce_motion',
    'font_scale',
    'use_dynamic_color',
    'font_family',
    'corner_radius',
    'animation_speed',
    'oled_black',
    'reduce_transparency',
    'landing_tab_id',
    'sidebar_width',
    'sidebar_main_expanded',
    'sidebar_planning_expanded',
    'hidden_tabs',
    'week_start',
    'date_format',
    'time_format_24h',
    'money_symbol_position',
    'money_decimals',
    'shimmer_enabled',
    'show_success_messages',
    'notes_autosave_enabled',
    'toast_duration_seconds',
    'screen_defaults',
    'notifications_enabled',
    'remind_24h',
    'remind_1h',
    'default_reminder_minutes',
    'quiet_hours_enabled',
    'quiet_start_hour',
    'quiet_start_minute',
    'quiet_end_hour',
    'quiet_end_minute',
    'notify_on_overdue',
    'daily_notification_enabled',
    'portable_backup_reminder_enabled',
    'daily_notification_hour',
    'daily_notification_minute',
    'timezone',
    'last_device_timezone',
    'timezone_follows_device',
    'language_code',
    'country_code',
    'currency_symbol',
    'haptic_feedback',
    'show_holidays',
    'holiday_region',
    'holiday_color',
    'show_tasks_in_calendar',
    'show_projects_in_calendar',
    'biometric_lock_enabled',
    'pin_lock_enabled',
    'pin_hash',
    'pin_length',
    'pin_failed_attempts',
    'pin_blocked_until',
    'lock_timeout_minutes',
    'profile_display_name',
    'profile_avatar_emoji',
    'profile_unique_id',
    'profile_member_since',
    'profile_bio',
    'last_seen_clock_ms',
    'app_icon_badge',
    'group_notifications',
    'haptic_intensity',
    'secure_screen',
    'secure_screen_opt_in_v1',
    'tags_seeded',
    'dashboard_sections',
    'dashboard_section_order',
    'navbar_tabs',
    'navbar_enabled',
    'navbar_labels_mode',
    'resume_last_tab',
    'last_tab_id',
    'collection_headers_collapsed',
    'notif_custom_icon',
    'notif_custom_title',
    'notif_custom_body',
    'notif_24h_icon',
    'notif_24h_title',
    'notif_24h_body',
    'notif_1h_icon',
    'official_notifications_cache',
    'official_notifications_fetched_at_ms',
    'official_notifications_last_check_ms',
    'official_notifications_seen_ids',
    'official_notifications_delivered_ids',
    'official_notifications_notified_ids',
    'notif_1h_title',
    'notif_1h_body',
    'notif_recurring_icon',
    'notif_recurring_title',
    'notif_recurring_body',
    'notif_daily_icon',
    'notif_daily_title',
    'notif_daily_body_tasks',
    'notif_daily_body_empty',
    'notif_overdue_icon',
    'notif_overdue_title',
    'notif_overdue_body',
    'notif_event_icon',
    'notif_event_title',
    'notif_event_body',
    'app_update_alerts_enabled',
    'app_update_last_seen_sha',
    'app_update_last_check_ms',
    'app_update_last_serial',
    'update_manifest_cache',
    'update_manifest_fetched_at_ms',
    'update_manifest_last_check_ms',
    'update_manifest_last_serial',
    'update_pending_build',
    'update_pending_started_at_ms',
    'section_tips_seen',
    'recent_searches',
    'official_channel_base_url',
    'app_control_cache',
    'app_control_cached_at_ms',
    'app_control_last_check_ms',
    'app_control_last_serial',
    'changelog_last_seen_build',
    'last_portable_backup_at_ms',
    'media_source',
    'games_source',
    'books_source',
    'places_source',
    'photos_source',
    'tmdb_api_key',
    'rawg_api_key',
    'google_books_api_key',
    'google_places_api_key',
    'google_search_api_key',
    'google_search_engine_id',
  ];

  bool get isLoaded => _isLoaded;

  AppearanceSettings get appearance => _appearance;
  NotificationSettings get notifications => _notifications;
  GeneralPreferences get preferences => _preferences;
  PrivacySettings get privacy => _privacy;
  NotificationContentSettings get notificationContent => _notificationContent;

  @override
  bool get hapticFeedback => _preferences.hapticFeedback;
  Locale get locale => _preferences.locale;

  ThemeMode get themeMode => _appearance.themeMode;
  Color get accentColor => _appearance.accentColor;
  bool get compactMode => _appearance.compactMode;
  bool get reduceMotion => _appearance.reduceMotion;
  double get fontScale => _appearance.fontScale;

  bool get notificationsEnabled => _notifications.enabled;
  bool get remind24h => _notifications.remind24h;
  bool get remind1h => _notifications.remind1h;
  int get defaultReminderMinutes => _notifications.defaultReminderMinutes;
  bool get quietHoursEnabled => _notifications.quietHoursEnabled;
  int get quietStartHour => _notifications.quietStartHour;
  int get quietStartMinute => _notifications.quietStartMinute;
  int get quietEndHour => _notifications.quietEndHour;
  int get quietEndMinute => _notifications.quietEndMinute;
  bool get notifyOnOverdue => _notifications.notifyOnOverdue;
  TimeOfDay get quietStart => _notifications.quietStart;
  TimeOfDay get quietEnd => _notifications.quietEnd;
  bool get dailyNotificationEnabled => _notifications.dailyNotificationEnabled;
  bool get portableBackupReminderEnabled =>
      _notifications.portableBackupReminderEnabled;
  int get dailyNotificationHour => _notifications.dailyNotificationHour;
  int get dailyNotificationMinute => _notifications.dailyNotificationMinute;
  TimeOfDay get dailyNotificationTime => _notifications.dailyNotificationTime;
  String get timezone => _notifications.timezone;

  String get currencySymbol => _preferences.currencySymbol;
  String get languageCode => _preferences.languageCode;

  bool get biometricLockEnabled => _privacy.biometricLockEnabled;
  bool get pinLockEnabled => _privacy.pinLockEnabled;
  int get pinLength => _privacy.pinLength;
  int get lockTimeoutMinutes => _privacy.lockTimeoutMinutes;
  String? get pinHash => _privacy.pinHash;
  int get pinFailedAttempts => _pinFailedAttempts;
  DateTime? get pinBlockedUntil => _pinBlockedUntil;
  bool get useDynamicColor => _appearance.useDynamicColor;
  Map<String, bool> get dashboardSectionVisibility =>
      Map.from(_appearance.dashboardSectionVisibility);
  List<String> get dashboardSectionOrder =>
      List.from(_appearance.dashboardSectionOrder);
  List<String> get navbarTabOrder => List.from(_appearance.navbarTabOrder);
  bool get navbarEnabled => _appearance.navbarEnabled;
  String get navbarLabelsMode => _appearance.navbarLabelsMode;
  bool get appIconBadge => _notifications.appIconBadge;
  bool get groupNotifications => _notifications.groupNotifications;
  @override
  String get hapticIntensity => _preferences.hapticIntensity;
  bool get secureScreen => _privacy.secureScreen;

  String get fontFamily => _appearance.fontFamily;
  double get cornerRadius => _appearance.cornerRadius;
  double get animationSpeed => _appearance.animationSpeed;
  bool get oledBlack => _appearance.oledBlack;
  bool get reduceTransparency => _appearance.reduceTransparency;

  String get landingTabId => _layout.landingTabId;
  int get sidebarWidth => _layout.sidebarWidth;
  bool get sidebarMainExpanded => _layout.sidebarMainExpanded;
  bool get sidebarPlanningExpanded => _layout.sidebarPlanningExpanded;
  List<String> get hiddenTabs => List.from(_layout.hiddenTabs);
  bool get resumeLastTab => _layout.resumeLastTab;

  /// Last module the user visited. Device-local state: it changes with every
  /// tap and is not part of the exported preferences.
  String get lastTabId =>
      (_pendingWrites['last_tab_id'] as String?) ??
      _settings.getString('last_tab_id') ??
      '';

  int get weekStart => _format.weekStart;
  String get dateFormat => _format.dateFormat;
  bool get timeFormat24h => _format.timeFormat24h;
  String get moneySymbolPosition => _format.moneySymbolPosition;
  int get moneyDecimals => _format.moneyDecimals;

  @override
  bool get shimmerEnabled => _behavior.shimmerEnabled;
  @override
  bool get showSuccessMessages => _behavior.showSuccessMessages;
  bool get notesAutosaveEnabled => _behavior.notesAutosaveEnabled;
  @override
  int get toastDurationSeconds => _behavior.toastDurationSeconds;
  bool get collectionHeadersCollapsed => _behavior.collectionHeadersCollapsed;
  Map<String, String> get screenDefaults => Map.from(_behavior.screenDefaults);
  String screenDefault(String key) =>
      _behavior.screenDefaults[key] ??
      BehaviorPreferences.defaultScreenDefaults[key] ??
      '';

  LayoutPreferences get layout => _layout;
  FormatPreferences get format => _format;
  BehaviorPreferences get behavior => _behavior;
  DataSourceConfig get dataSources => _dataSources;

  /// Build number of the app whose changelog the user has already seen.
  ///
  /// Device-local state: it is not part of the
  /// exported preferences because it describes this installation, not the
  /// person using it.
  int get lastSeenChangelogBuild {
    final pending = _pendingWrites[ChangelogService.lastSeenBuildKey];
    if (pending is int) return pending;
    return _settings.getInt(ChangelogService.lastSeenBuildKey);
  }

  /// Remembers that the changelog of [build] has been offered to the user.
  ///
  /// The marker only grows: a downgrade must not make the app offer the
  /// same release notes again.
  Future<void> markChangelogSeen(int build) async {
    if (build <= 0 || build <= lastSeenChangelogBuild) return;
    _pendingWrites[ChangelogService.lastSeenBuildKey] = build;
    notifyListeners();
    _scheduleFlush();
  }

  /// Device-local cache of the official notification feed.
  ///
  /// The feed is public and small; keeping the last valid copy lets the inbox
  /// and the unread badge work offline. It is a cache, not a preference, so
  /// it is not part of the exported preferences.
  static const String officialNotificationsCacheKey =
      'official_notifications_cache';
  static const String officialNotificationsFetchedAtKey =
      'official_notifications_fetched_at_ms';
  static const String officialNotificationsLastCheckKey =
      'official_notifications_last_check_ms';
  static const String officialNotificationsSeenKey =
      'official_notifications_seen_ids';
  static const String officialNotificationsDeliveredKey =
      'official_notifications_delivered_ids';
  static const String officialNotificationsNotifiedKey =
      'official_notifications_notified_ids';

  String get officialNotificationsCache => _officialNotificationsCache;

  DateTime? get officialNotificationsFetchedAt => _dateFromMs(
    _pendingWrites[officialNotificationsFetchedAtKey] as int? ??
        _settings.getInt(officialNotificationsFetchedAtKey),
  );

  DateTime? get officialNotificationsLastCheckAt => _dateFromMs(
    _pendingWrites[officialNotificationsLastCheckKey] as int? ??
        _settings.getInt(officialNotificationsLastCheckKey),
  );

  Set<String> get officialNotificationSeenIds => _officialSeenIds;

  static const String sectionTipsSeenKey = 'section_tips_seen';
  static const String recentSearchesKey = 'recent_searches';

  /// Section ids whose "Did you know...?" banner was already dismissed.
  Set<String> get seenSectionTips => _seenSectionTips;

  /// Recent global-search queries, newest first.
  List<String> get recentSearches => List.unmodifiable(_recentSearches);

  Future<void> setRecentSearches(List<String> searches) async {
    final seen = <String>{};
    final cleaned = <String>[];
    for (final raw in searches) {
      final value = raw.trim();
      if (value.isEmpty || !seen.add(value)) continue;
      cleaned.add(value);
      if (cleaned.length == 10) break;
    }
    if (cleaned.length == _recentSearches.length) {
      var same = true;
      for (var i = 0; i < cleaned.length; i++) {
        if (cleaned[i] != _recentSearches[i]) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    _recentSearches = cleaned;
    _pendingWrites[recentSearchesKey] = jsonEncode(cleaned);
    _scheduleFlush();
  }

  Future<void> markSectionTipSeen(String id) async {
    final clean = id.trim();
    if (clean.isEmpty || _seenSectionTips.contains(clean)) return;
    _seenSectionTips = {..._seenSectionTips, clean};
    _pendingWrites[sectionTipsSeenKey] = jsonEncode(_seenSectionTips.toList());
    notifyListeners();
    _scheduleFlush();
  }

  DateTime? get lastPortableBackupAt => _dateFromMs(
    _pendingWrites['last_portable_backup_at_ms'] as int? ??
        _settings.getInt('last_portable_backup_at_ms'),
  );

  /// Records when the user last shared a portable backup so Management of
  /// data can show its age and remind before the copy becomes stale.
  Future<void> markPortableBackupExported() async {
    final millis = _now().toUtc().millisecondsSinceEpoch;
    if (millis <= 0) return;
    _set('last_portable_backup_at_ms', millis);
    notifyListeners();
  }

  Set<String> get officialNotificationDeliveredIds => _officialDeliveredIds;
  Set<String> get officialNotificationNotifiedIds => _officialNotifiedIds;

  Future<void> cacheOfficialNotifications(
    String raw, {
    required DateTime fetchedAt,
  }) async {
    _officialNotificationsCache = raw;
    _pendingWrites[officialNotificationsCacheKey] = raw;
    _pendingWrites[officialNotificationsFetchedAtKey] = fetchedAt
        .toUtc()
        .millisecondsSinceEpoch;
    _scheduleFlush();
  }

  Future<void> markOfficialNotificationsChecked(DateTime at) async {
    _pendingWrites[officialNotificationsLastCheckKey] = at
        .toUtc()
        .millisecondsSinceEpoch;
    _scheduleFlush();
  }

  Future<void> markOfficialNotificationsSeen(Iterable<String> ids) async {
    final next = {..._officialSeenIds, ...ids.where((id) => id.isNotEmpty)};
    if (next.length == _officialSeenIds.length) return;
    _officialSeenIds = next;
    _pendingWrites[officialNotificationsSeenKey] = jsonEncode(next.toList());
    notifyListeners();
    _scheduleFlush();
  }

  Future<void> markOfficialNotificationsDelivered(Iterable<String> ids) async {
    final next = {
      ..._officialDeliveredIds,
      ...ids.where((id) => id.isNotEmpty),
    };
    if (next.length == _officialDeliveredIds.length) return;
    _officialDeliveredIds = next;
    _pendingWrites[officialNotificationsDeliveredKey] = jsonEncode(
      next.toList(),
    );
    _scheduleFlush();
  }

  Future<void> markOfficialNotificationsNotified(Iterable<String> ids) async {
    final next = {..._officialNotifiedIds, ...ids.where((id) => id.isNotEmpty)};
    if (next.length == _officialNotifiedIds.length) return;
    _officialNotifiedIds = next;
    _pendingWrites[officialNotificationsNotifiedKey] = jsonEncode(
      next.toList(),
    );
    _scheduleFlush();
  }

  /// Drops ids that are no longer in the feed so the local state does not grow
  /// forever as the developer edits or removes announcements.
  Future<void> pruneOfficialNotificationIds(Iterable<String> currentIds) async {
    final valid = currentIds.toSet();
    final seen = _officialSeenIds.intersection(valid);
    final delivered = _officialDeliveredIds.intersection(valid);
    final notified = _officialNotifiedIds.intersection(valid);
    var changed = false;
    if (seen.length != _officialSeenIds.length) {
      _officialSeenIds = seen;
      _pendingWrites[officialNotificationsSeenKey] = jsonEncode(seen.toList());
      notifyListeners();
      changed = true;
    }
    if (delivered.length != _officialDeliveredIds.length) {
      _officialDeliveredIds = delivered;
      _pendingWrites[officialNotificationsDeliveredKey] = jsonEncode(
        delivered.toList(),
      );
      changed = true;
    }
    if (notified.length != _officialNotifiedIds.length) {
      _officialNotifiedIds = notified;
      _pendingWrites[officialNotificationsNotifiedKey] = jsonEncode(
        notified.toList(),
      );
      changed = true;
    }
    if (changed) _scheduleFlush();
  }

  static DateTime? _dateFromMs(int millis) => millis > 0
      ? DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true)
      : null;

  static List<String> _decodeStringList(String? raw, {int max = 10}) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final seen = <String>{};
      final result = <String>[];
      for (final item in decoded) {
        if (item is! String) continue;
        final value = item.trim();
        if (value.isEmpty || !seen.add(value)) continue;
        result.add(value);
        if (result.length == max) break;
      }
      return result;
    } on FormatException {
      return const [];
    }
  }

  static Set<String> _decodeIdSet(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return {};
      return {
        for (final id in decoded)
          if (id is String && id.isNotEmpty) id,
      };
    } on FormatException {
      return {};
    }
  }

  /// Whether remote #MAJOR announcements may be shown.
  bool get appUpdateAlertsEnabled =>
      _pendingWrites['app_update_alerts_enabled'] as bool? ??
      _settings.getBool('app_update_alerts_enabled', defaultValue: true);

  /// Last announcement the user acknowledged, so it is never shown twice.
  String get lastSeenAppUpdateSha =>
      (_pendingWrites['app_update_last_seen_sha'] as String?) ??
      _settings.getString('app_update_last_seen_sha') ??
      '';

  /// Highest signed serial accepted from the #MAJOR channel, used to reject
  /// replays of an older announcement.
  int get lastAppUpdateSerial =>
      _pendingWrites['app_update_last_serial'] as int? ??
      _settings.getInt('app_update_last_serial');

  /// Last GitHub check, persisted to keep the unauthenticated API quiet.
  DateTime? get lastAppUpdateCheckAt {
    final millis =
        _pendingWrites['app_update_last_check_ms'] as int? ??
        _settings.getInt('app_update_last_check_ms');
    return millis > 0
        ? DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true)
        : null;
  }

  Future<void> setAppUpdateAlertsEnabled(bool value) async {
    if (value == appUpdateAlertsEnabled) return;
    _set('app_update_alerts_enabled', value);
    notifyListeners();
  }

  Future<void> markAppUpdateSeen(String sha) async {
    final clean = sha.trim();
    if (clean.isEmpty || clean == lastSeenAppUpdateSha) return;
    _set('app_update_last_seen_sha', clean);
    notifyListeners();
  }

  Future<void> markAppUpdateSerial(int serial) async {
    if (serial < 1 || serial <= lastAppUpdateSerial) return;
    _set('app_update_last_serial', serial);
  }

  Future<void> markAppUpdateChecked(DateTime at) async {
    final millis = at.toUtc().millisecondsSinceEpoch;
    if (millis <= 0 || millis == lastAppUpdateCheckAt?.millisecondsSinceEpoch) {
      return;
    }
    _set('app_update_last_check_ms', millis);
  }

  /// Raw signed update manifest envelope cached from the last valid check.
  String get updateManifestCache =>
      _pendingWrites['update_manifest_cache'] as String? ??
      _settings.getString('update_manifest_cache') ??
      '';

  DateTime? get updateManifestFetchedAt => _dateFromMs(
    _pendingWrites['update_manifest_fetched_at_ms'] as int? ??
        _settings.getInt('update_manifest_fetched_at_ms'),
  );

  DateTime? get lastUpdateManifestCheckAt => _dateFromMs(
    _pendingWrites['update_manifest_last_check_ms'] as int? ??
        _settings.getInt('update_manifest_last_check_ms'),
  );

  /// Highest signed serial accepted from the update manifest channel.
  int get lastUpdateManifestSerial =>
      _pendingWrites['update_manifest_last_serial'] as int? ??
      _settings.getInt('update_manifest_last_serial');

  static const String officialChannelBaseUrlKey = 'official_channel_base_url';
  static const String _envOfficialChannelBaseUrl = String.fromEnvironment(
    'SGI_CHANNEL_BASE_URL',
    defaultValue: OfficialChannel.defaultRepositoryBaseUrl,
  );

  /// Optional self-hosted HTTPS base URL for official feeds and updates.
  /// Empty means the default GitHub Gists backend.
  String get officialChannelBaseUrl {
    final raw =
        _pendingWrites[officialChannelBaseUrlKey] as String? ??
        _settings.getString(officialChannelBaseUrlKey) ??
        _envOfficialChannelBaseUrl;
    final normalized = OfficialChannel.normalizeBaseUrl(raw);
    // An explicitly empty value keeps the legacy Gist compatibility flow.
    if (normalized.isEmpty) return '';
    // A malformed value in restored or hand-edited settings must not send
    // requests to an unintended host. Fall back to the official repository
    // channel, not the legacy Gist backend.
    return OfficialChannel.isValidBaseUrl(normalized)
        ? normalized
        : OfficialChannel.defaultRepositoryBaseUrl;
  }

  Future<void> setOfficialChannelBaseUrl(String value) async {
    final clean = OfficialChannel.normalizeBaseUrl(value);
    if (!OfficialChannel.isValidBaseUrl(clean)) {
      throw ArgumentError.value(
        value,
        'value',
        'Invalid official channel URL.',
      );
    }
    if (clean == officialChannelBaseUrl) return;
    _set(officialChannelBaseUrlKey, clean);
    // The cached signed feeds belong to the previous backend (GitHub or a
    // self-hosted channel); clear them and their serial/check throttles so the
    // next check reads the new source cleanly.
    _officialNotificationsCache = '';
    _pendingWrites[officialNotificationsCacheKey] = '';
    _pendingWrites[officialNotificationsFetchedAtKey] = 0;
    _pendingWrites[officialNotificationsLastCheckKey] = 0;
    _pendingWrites['update_manifest_cache'] = '';
    _pendingWrites['update_manifest_fetched_at_ms'] = 0;
    _pendingWrites['update_manifest_last_check_ms'] = 0;
    _pendingWrites['update_manifest_last_serial'] = 0;
    _pendingWrites['app_control_cache'] = '';
    _pendingWrites['app_control_cached_at_ms'] = 0;
    _pendingWrites['app_control_last_check_ms'] = 0;
    _pendingWrites['app_control_last_serial'] = 0;
    _pendingWrites['app_update_last_check_ms'] = 0;
    _pendingWrites['app_update_last_serial'] = 0;
    AppControlService.resetToAllowAll();
    notifyListeners();
    _scheduleFlush();
  }

  Future<void> cacheUpdateManifest(
    String raw, {
    required DateTime fetchedAt,
  }) async {
    _set('update_manifest_cache', raw);
    _set(
      'update_manifest_fetched_at_ms',
      fetchedAt.toUtc().millisecondsSinceEpoch,
    );
  }

  Future<void> markUpdateManifestChecked(DateTime at) async {
    final millis = at.toUtc().millisecondsSinceEpoch;
    if (millis <= 0 ||
        millis == lastUpdateManifestCheckAt?.millisecondsSinceEpoch) {
      return;
    }
    _set('update_manifest_last_check_ms', millis);
  }

  Future<void> markUpdateManifestSerial(int serial) async {
    if (serial < 1 || serial <= lastUpdateManifestSerial) return;
    _set('update_manifest_last_serial', serial);
  }

  /// Raw signed app-control envelope cached from the last valid check.
  String get appControlCache =>
      _pendingWrites['app_control_cache'] as String? ??
      _settings.getString('app_control_cache') ??
      '';

  /// Highest signed serial accepted from the app-control channel.
  int get lastAppControlSerial =>
      _pendingWrites['app_control_last_serial'] as int? ??
      _settings.getInt('app_control_last_serial');

  DateTime? get lastAppControlCheckAt => _dateFromMs(
    _pendingWrites['app_control_last_check_ms'] as int? ??
        _settings.getInt('app_control_last_check_ms'),
  );

  /// Time the current signed app-control cache was last refreshed. Kept
  /// separate from the request throttle so failed refreshes cannot extend the
  /// cache's useful lifetime.
  DateTime? get appControlCachedAt => _dateFromMs(
    _pendingWrites['app_control_cached_at_ms'] as int? ??
        _settings.getInt('app_control_cached_at_ms'),
  );

  Future<void> cacheAppControl(
    String raw, {
    required int serial,
    required DateTime checkedAt,
  }) async {
    _set('app_control_cache', raw);
    if (serial >= 1 && serial > lastAppControlSerial) {
      _set('app_control_last_serial', serial);
    }
    _set('app_control_last_check_ms', checkedAt.toUtc().millisecondsSinceEpoch);
    _set(
      'app_control_cached_at_ms',
      checkedAt.toUtc().millisecondsSinceEpoch,
    );
  }

  Future<void> markAppControlChecked(DateTime at) async {
    final millis = at.toUtc().millisecondsSinceEpoch;
    if (millis <= 0 ||
        millis == lastAppControlCheckAt?.millisecondsSinceEpoch) {
      return;
    }
    _set('app_control_last_check_ms', millis);
  }

  /// Build of the pending update whose 24-hour grace period is being counted.
  int get pendingUpdateBuild =>
      _pendingWrites['update_pending_build'] as int? ??
      _settings.getInt('update_pending_build');

  /// When the pending update was first shown, or null if another build is
  /// pending or the deadline was never recorded.
  DateTime? pendingUpdateStartedAt(int build) {
    if (build <= 0 || pendingUpdateBuild != build) return null;
    final millis =
        _pendingWrites['update_pending_started_at_ms'] as int? ??
        _settings.getInt('update_pending_started_at_ms');
    return millis > 0
        ? DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true)
        : null;
  }

  /// Starts the 24-hour update window for [build] once; later calls keep the
  /// original timestamp so restarting the app cannot reset the deadline.
  Future<void> markPendingUpdateStarted(int build, DateTime at) async {
    if (build <= 0 || pendingUpdateStartedAt(build) != null) return;
    _pendingWrites['update_pending_build'] = build;
    _pendingWrites['update_pending_started_at_ms'] = at
        .toUtc()
        .millisecondsSinceEpoch;
    notifyListeners();
    _scheduleFlush();
  }

  void _scheduleFlush([Duration delay = _batchDelay]) {
    _batchTimer?.cancel();
    _batchTimer = Timer(delay, () async {
      if (!await _flushPending()) _scheduleFlush(_retryDelay);
    });
  }

  /// Queues one setting write and schedules the debounced flush.
  void _set(String key, Object? value) {
    _pendingWrites[key] = value;
    _scheduleFlush();
  }

  Future<bool> _flushPending() {
    final next = _flushQueue.then((_) => _flushPendingOnce());
    _flushQueue = next.then((_) => true, onError: (_) => false);
    return next;
  }

  Future<bool> _flushPendingOnce() async {
    if (_pendingWrites.isEmpty) return true;
    final writes = Map<String, dynamic>.from(_pendingWrites);
    try {
      await _settings.setAll(writes);
      // A newer value may have arrived while the encrypted write was in
      // flight. Remove only values that this write actually persisted.
      for (final entry in writes.entries) {
        if (_pendingWrites[entry.key] == entry.value) {
          _pendingWrites.remove(entry.key);
        }
      }
      return true;
    } catch (error, stack) {
      // Keep failed values queued for the next explicit/lifecycle flush, but do
      // not hide the persistence failure from the development diagnostics.
      for (final entry in writes.entries) {
        _pendingWrites.putIfAbsent(entry.key, () => entry.value);
      }
      AppLogger().error(
        'Settings persistence failed; pending values were retained',
        category: LogCategory.provider,
        zone: LogZone.settings,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  Future<void> load({bool verifySecureStore = true}) async {
    AppLogger().info(
      'SettingsProvider loading',
      category: LogCategory.provider,
      zone: LogZone.settings,
    );
    _batchTimer?.cancel();
    _pendingWrites.clear();
    // Encrypted settings failures must not be converted to an empty cache,
    // which could silently disable privacy controls such as the app lock.
    await _settings.load();
    if (!_isObservingLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _isObservingLifecycle = true;
    }

    // Migrate the legacy SHA-256 PIN digest out of the plaintext settings
    // payload. A broken platform secure store must fail closed when the lock
    // is enabled; without a lock it can be skipped so the rest of the app
    // still opens.
    final pinLockEnabled = _settings.getBool(
      'pin_lock_enabled',
      defaultValue: false,
    );
    var biometricLockEnabled = _settings.getBool(
      'biometric_lock_enabled',
      defaultValue: false,
    );
    var secureStoreAvailable = true;
    String? storedPinHash;
    // Without a PIN or biometric lock there is no verifier to use. The app
    // skips the secure store at startup (a damaged Keystore entry must not
    // block the whole app); the verification path is kept for tests and for
    // installations that do have a lock.
    if (verifySecureStore || pinLockEnabled || biometricLockEnabled) {
      try {
        storedPinHash = await _secureStore.read(_pinHashStoreKey);
      } catch (error, stack) {
        if (pinLockEnabled) rethrow;
        secureStoreAvailable = false;
        AppLogger().warning(
          'Secure store unavailable; continuing without the PIN verifier',
          category: LogCategory.auth,
          error: error,
          stack: stack,
        );
      }
      final hadStoredPinHash = storedPinHash != null;
      final legacyPinHash = _settings.getString('pin_hash');
      var legacyMigrated = false;
      if (secureStoreAvailable &&
          storedPinHash == null &&
          legacyPinHash != null) {
        try {
          await _secureStore.write(_pinHashStoreKey, legacyPinHash);
          legacyMigrated = true;
        } catch (error, stack) {
          // Keep the legacy value in settings and use it for this session;
          // the next load retries the migration instead of locking out.
          AppLogger().warning(
            'Could not migrate the legacy PIN verifier; keeping the settings copy',
            category: LogCategory.auth,
            error: error,
            stack: stack,
          );
        }
        storedPinHash = legacyPinHash;
      } else if (secureStoreAvailable && storedPinHash != null) {
        // Re-save to migrate any existing iOS Keychain item to the device-only
        // accessibility selected by PlatformSecureValueStore. A failed
        // migration write must not hide a verifier that was read correctly.
        try {
          await _secureStore.write(_pinHashStoreKey, storedPinHash);
        } catch (error, stack) {
          AppLogger().warning(
            'Could not re-save the PIN verifier; using the value already read',
            category: LogCategory.auth,
            error: error,
            stack: stack,
          );
        }
      }
      if (legacyPinHash != null && (hadStoredPinHash || legacyMigrated)) {
        await _settings.remove('pin_hash');
      }
    }

    if (pinLockEnabled && storedPinHash == null) {
      throw const StorageRecoveryRequiredException(
        'The app lock is enabled but its secure PIN verifier is missing.',
      );
    }
    if (pinLockEnabled && !PinCredentialHasher.isValidVerifier(storedPinHash)) {
      throw const StorageRecoveryRequiredException(
        'The app lock PIN verifier is malformed.',
      );
    }
    if (storedPinHash != null && _settings.isEmpty) {
      throw const StorageRecoveryRequiredException(
        'A secure PIN verifier exists but its settings record is missing.',
      );
    }
    if (secureStoreAvailable && storedPinHash != null && !pinLockEnabled) {
      // Enabling the lock writes the secure verifier before the settings flag;
      // if the process stopped between those writes, the lock was never
      // committed as enabled. Remove the orphaned verifier rather than expose
      // a misleading partially configured state.
      await _secureStore.delete(_pinHashStoreKey);
      storedPinHash = null;
    }

    // Biometrics are only a shortcut for the PIN, never the only credential.
    // A restored or hand-edited settings file could otherwise leave biometric
    // unlock enabled with no PIN fallback.
    if (biometricLockEnabled && !pinLockEnabled) {
      biometricLockEnabled = false;
      _pendingWrites['biometric_lock_enabled'] = false;
    }

    _appearance = AppearanceSettings(
      themeMode: _themeModeFromString(
        _settings.getString('theme_mode') ?? 'dark',
      ),
      accentColor: Color(
        _settings.getInt(
          'accent_color',
          defaultValue: const Color(0xFF9D4EDD).toARGB32(),
        ),
      ),
      compactMode: _settings.getBool('compact_mode', defaultValue: false),
      reduceMotion: _settings.getBool('reduce_motion', defaultValue: false),
      fontScale: _clampDouble(
        _settings.getDouble('font_scale', defaultValue: 1.0),
        BrainFontScale.min,
        BrainFontScale.max,
      ),
      useDynamicColor: _settings.getBool(
        'use_dynamic_color',
        defaultValue: false,
      ),
      fontFamily: _sanitizeFontFamily(_settings.getString('font_family')),
      cornerRadius: _clampDouble(
        _settings.getDouble('corner_radius', defaultValue: 1.0),
        BrainTheme.cornerRadiusMin,
        BrainTheme.cornerRadiusMax,
      ),
      animationSpeed: _clampDouble(
        _settings.getDouble('animation_speed', defaultValue: 1.0),
        BrainTheme.animationSpeedMin,
        BrainTheme.animationSpeedMax,
      ),
      oledBlack: _settings.getBool('oled_black', defaultValue: false),
      reduceTransparency: _settings.getBool(
        'reduce_transparency',
        defaultValue: false,
      ),
      dashboardSectionVisibility: _loadDashboardVisibility(),
      dashboardSectionOrder: _loadDashboardSectionOrder(),
      navbarTabOrder: _loadNavbarTabOrder(),
      navbarEnabled: _settings.getBool('navbar_enabled', defaultValue: true),
      navbarLabelsMode: _sanitizeNavbarLabelsMode(
        _settings.getString('navbar_labels_mode'),
      ),
    );
    BrainTheme.updateAccentColor(_appearance.accentColor);
    BrainTheme.updateCompactMode(_appearance.compactMode);
    BrainTheme.updateReduceMotion(_appearance.reduceMotion);
    BrainTheme.updateCornerRadius(_appearance.cornerRadius);
    BrainTheme.updateAnimationSpeed(_appearance.animationSpeed);
    BrainTheme.updateOledBlack(_appearance.oledBlack);
    BrainTheme.updateReduceTransparency(_appearance.reduceTransparency);
    BrainTheme.updateFontFamily(_appearance.fontFamily);

    _layout = LayoutPreferences(
      landingTabId: _sanitizeTabId(
        _settings.getString('landing_tab_id'),
        'dashboard',
      ),
      sidebarWidth: _clampInt(
        _settings.getInt(
          'sidebar_width',
          defaultValue: LayoutPreferences.defaultSidebarWidth,
        ),
        LayoutPreferences.minSidebarWidth,
        LayoutPreferences.maxSidebarWidth,
      ),
      sidebarMainExpanded: _settings.getBool(
        'sidebar_main_expanded',
        defaultValue: true,
      ),
      sidebarPlanningExpanded: _settings.getBool(
        'sidebar_planning_expanded',
        defaultValue: true,
      ),
      hiddenTabs: _loadHiddenTabs(),
      resumeLastTab: _settings.getBool('resume_last_tab', defaultValue: false),
    );

    _format = FormatPreferences(
      weekStart: _sanitizeWeekStart(
        _settings.getInt('week_start', defaultValue: DateTime.monday),
      ),
      dateFormat: _sanitizeDateFormat(_settings.getString('date_format')),
      timeFormat24h: _settings.getBool('time_format_24h', defaultValue: true),
      moneySymbolPosition: _sanitizeMoneySymbolPosition(
        _settings.getString('money_symbol_position'),
      ),
      moneyDecimals: _clampInt(
        _settings.getInt('money_decimals', defaultValue: 2),
        0,
        4,
      ),
    );
    _syncFormatPrefs();

    _behavior = BehaviorPreferences(
      shimmerEnabled: _settings.getBool('shimmer_enabled', defaultValue: true),
      showSuccessMessages: _settings.getBool(
        'show_success_messages',
        defaultValue: BehaviorPreferences.defaultShowSuccessMessages,
      ),
      notesAutosaveEnabled: _settings.getBool(
        'notes_autosave_enabled',
        defaultValue: BehaviorPreferences.defaultNotesAutosaveEnabled,
      ),
      toastDurationSeconds: _clampInt(
        _settings.getInt(
          'toast_duration_seconds',
          defaultValue: BehaviorPreferences.defaultToastDurationSeconds,
        ),
        BehaviorPreferences.minToastDurationSeconds,
        BehaviorPreferences.maxToastDurationSeconds,
      ),
      screenDefaults: _loadScreenDefaults(),
      collectionHeadersCollapsed: _settings.getBool(
        'collection_headers_collapsed',
        defaultValue: false,
      ),
    );

    _dataSources = DataSourceConfig(
      media: DataSourceConfig.mediaFromString(
        _settings.getString('media_source'),
      ),
      games: DataSourceConfig.gamesFromString(
        _settings.getString('games_source'),
      ),
      books: DataSourceConfig.booksFromString(
        _settings.getString('books_source'),
      ),
      places: DataSourceConfig.placesFromString(
        _settings.getString('places_source'),
      ),
      photos: DataSourceConfig.photosFromString(
        _settings.getString('photos_source'),
      ),
      tmdbApiKey: DataSourceConfig.sanitizeKey(
        _settings.getString('tmdb_api_key'),
      ),
      rawgApiKey: DataSourceConfig.sanitizeKey(
        _settings.getString('rawg_api_key'),
      ),
      googleBooksApiKey: DataSourceConfig.sanitizeKey(
        _settings.getString('google_books_api_key'),
      ),
      googlePlacesApiKey: DataSourceConfig.sanitizeKey(
        _settings.getString('google_places_api_key'),
      ),
      googleSearchApiKey: DataSourceConfig.sanitizeKey(
        _settings.getString('google_search_api_key'),
      ),
      googleSearchEngineId: DataSourceConfig.sanitizeKey(
        _settings.getString('google_search_engine_id'),
      ),
    );
    _syncDataSources();

    // Do not query the platform timezone before the first frame. On some
    // emulators/OEM builds that channel blocks the main thread, so the splash
    // never leaves. The stored zone is authoritative; UTC is the fallback.
    const String? deviceTimezone = null;
    final storedTimezone = _settings.getString('timezone');
    final lastDeviceTimezone = _lastKnownDeviceTimezone;
    // Older installs stored no flag. Infer it once from the old marker; after
    // this read, an explicit choice keeps its own flag even when the device
    // happens to be in the same zone today.
    var followsDevice = _settings.getBool(
      'timezone_follows_device',
      defaultValue: lastDeviceTimezone == storedTimezone,
    );
    String resolvedTimezone;
    if (storedTimezone == null ||
        storedTimezone.isEmpty ||
        !isKnownTimezone(storedTimezone)) {
      resolvedTimezone = resolveTimezonePreference(null, deviceTimezone);
      followsDevice = true;
      if (storedTimezone != null && storedTimezone.isNotEmpty) {
        // Repair imports or old builds that stored an IANA id the bundled
        // database does not know: scheduling would otherwise silently keep
        // falling back while Settings displayed a fake zone.
        _pendingWrites['timezone'] = resolvedTimezone;
        _pendingWrites['timezone_follows_device'] = true;
      }
    } else if (followsDevice &&
        deviceTimezone != null &&
        deviceTimezone != storedTimezone) {
      // The device moved (travel, OS change) and this install follows it.
      resolvedTimezone = deviceTimezone;
      _pendingWrites['timezone'] = deviceTimezone;
    } else {
      resolvedTimezone = storedTimezone;
    }
    if (deviceTimezone != null && lastDeviceTimezone != deviceTimezone) {
      _pendingWrites['last_device_timezone'] = deviceTimezone;
    }

    _notifications = NotificationSettings(
      enabled: _settings.getBool('notifications_enabled', defaultValue: true),
      remind24h: _settings.getBool('remind_24h', defaultValue: true),
      remind1h: _settings.getBool('remind_1h', defaultValue: true),
      defaultReminderMinutes: _clampInt(
        _settings.getInt('default_reminder_minutes', defaultValue: 30),
        5,
        1440,
      ),
      quietHoursEnabled: _settings.getBool(
        'quiet_hours_enabled',
        defaultValue: false,
      ),
      quietStartHour: _clampInt(
        _settings.getInt('quiet_start_hour', defaultValue: 22),
        0,
        23,
      ),
      quietStartMinute: _clampInt(
        _settings.getInt('quiet_start_minute', defaultValue: 0),
        0,
        59,
      ),
      quietEndHour: _clampInt(
        _settings.getInt('quiet_end_hour', defaultValue: 8),
        0,
        23,
      ),
      quietEndMinute: _clampInt(
        _settings.getInt('quiet_end_minute', defaultValue: 0),
        0,
        59,
      ),
      notifyOnOverdue: _settings.getBool(
        'notify_on_overdue',
        defaultValue: true,
      ),
      appIconBadge: _settings.getBool('app_icon_badge', defaultValue: true),
      groupNotifications: _settings.getBool(
        'group_notifications',
        defaultValue: true,
      ),
      dailyNotificationEnabled: _settings.getBool(
        'daily_notification_enabled',
        defaultValue: true,
      ),
      portableBackupReminderEnabled: _settings.getBool(
        'portable_backup_reminder_enabled',
        defaultValue: true,
      ),
      dailyNotificationHour: _clampInt(
        _settings.getInt('daily_notification_hour', defaultValue: 7),
        0,
        23,
      ),
      dailyNotificationMinute: _clampInt(
        _settings.getInt('daily_notification_minute', defaultValue: 0),
        0,
        59,
      ),
      timezone: resolvedTimezone,
      timezoneFollowsDevice: followsDevice,
    );

    _preferences = GeneralPreferences(
      languageCode: _settings.getString('language_code') ?? 'es',
      countryCode: _settings.getString('country_code') ?? 'ES',
      showHolidays: _settings.getBool('show_holidays', defaultValue: true),
      holidayRegion: _settings.getString('holiday_region'),
      holidayColorValue: _settings.getInt(
        'holiday_color',
        defaultValue: 0xFFDC2626,
      ),
      showTasksInCalendar: _settings.getBool(
        'show_tasks_in_calendar',
        defaultValue: true,
      ),
      showProjectsInCalendar: _settings.getBool(
        'show_projects_in_calendar',
        defaultValue: true,
      ),
      currencySymbol: _settings.getString('currency_symbol') ?? '\$',
      hapticFeedback: _settings.getBool('haptic_feedback', defaultValue: true),
      profileDisplayName: _settings.getString('profile_display_name') ?? '',
      profileAvatarEmoji: _settings.getString('profile_avatar_emoji') ?? '🧠',
      profileBio: _settings.getString('profile_bio') ?? '',
      hapticIntensity: _settings.getString('haptic_intensity') ?? 'medium',
    );

    // The defaults are resolved for the stored language, not the device locale:
    // otherwise a fresh Spanish install on an English phone would seed every
    // reminder in English while Settings says Spanish.
    _notificationContent = _loadNotificationContent();

    // Secure screen is opt-in: earlier builds seeded it as enabled, so
    // installs without the opt-in marker are moved to off exactly once.
    final secureScreenOptInMigrated = _settings.getBool(
      _secureScreenOptInKey,
      defaultValue: false,
    );
    _privacy = PrivacySettings(
      biometricLockEnabled: biometricLockEnabled,
      pinLockEnabled: _settings.getBool(
        'pin_lock_enabled',
        defaultValue: false,
      ),
      pinHash: storedPinHash,
      pinLength: _clampInt(
        _settings.getInt('pin_length', defaultValue: 4),
        4,
        6,
      ),
      lockTimeoutMinutes: _clampInt(
        _settings.getInt('lock_timeout_minutes', defaultValue: 1),
        0,
        60,
      ),
      secureScreen: secureScreenOptInMigrated
          ? _settings.getBool('secure_screen', defaultValue: false)
          : false,
    );
    _pinFailedAttempts = _settings
        .getInt('pin_failed_attempts', defaultValue: 0)
        .clamp(0, 1000);
    _restorePinLockout();
    _lastSeenClockMs = _settings.getInt(_clockObservationKey, defaultValue: 0);
    _recordClockObservation();

    _officialNotificationsCache =
        _settings.getString(officialNotificationsCacheKey) ?? '';
    _recentSearches = _decodeStringList(_settings.getString(recentSearchesKey));
    _seenSectionTips = _decodeIdSet(_settings.getString(sectionTipsSeenKey));
    _officialSeenIds = _decodeIdSet(
      _settings.getString(officialNotificationsSeenKey),
    );
    _officialDeliveredIds = _decodeIdSet(
      _settings.getString(officialNotificationsDeliveredKey),
    );
    final notifiedRaw = _settings.getString(officialNotificationsNotifiedKey);
    _officialNotifiedIds = notifiedRaw == null
        ? {..._officialDeliveredIds}
        : _decodeIdSet(notifiedRaw);

    _isLoaded = true;
    notifyListeners();

    if (_settings.isEmpty) {
      _pendingWrites.addAll({
        'theme_mode': _themeModeToString(_appearance.themeMode),
        'accent_color': _appearance.accentColor.toARGB32(),
        'compact_mode': _appearance.compactMode,
        'reduce_motion': _appearance.reduceMotion,
        'font_scale': _appearance.fontScale,

        'use_dynamic_color': _appearance.useDynamicColor,
        'font_family': _appearance.fontFamily,
        'corner_radius': _appearance.cornerRadius,
        'animation_speed': _appearance.animationSpeed,
        'oled_black': _appearance.oledBlack,
        'reduce_transparency': _appearance.reduceTransparency,
        'landing_tab_id': _layout.landingTabId,
        'resume_last_tab': _layout.resumeLastTab,
        'sidebar_width': _layout.sidebarWidth,
        'sidebar_main_expanded': _layout.sidebarMainExpanded,
        'sidebar_planning_expanded': _layout.sidebarPlanningExpanded,
        'hidden_tabs': jsonEncode(_layout.hiddenTabs),
        'week_start': _format.weekStart,
        'date_format': _format.dateFormat,
        'time_format_24h': _format.timeFormat24h,
        'money_symbol_position': _format.moneySymbolPosition,
        'money_decimals': _format.moneyDecimals,
        'shimmer_enabled': _behavior.shimmerEnabled,
        'show_success_messages': _behavior.showSuccessMessages,
        'toast_duration_seconds': _behavior.toastDurationSeconds,
        'screen_defaults': jsonEncode(_behavior.screenDefaults),
        'collection_headers_collapsed': _behavior.collectionHeadersCollapsed,
        'notifications_enabled': _notifications.enabled,
        'remind_24h': _notifications.remind24h,
        'remind_1h': _notifications.remind1h,
        'default_reminder_minutes': _notifications.defaultReminderMinutes,
        'quiet_hours_enabled': _notifications.quietHoursEnabled,
        'quiet_start_hour': _notifications.quietStartHour,
        'quiet_start_minute': _notifications.quietStartMinute,
        'quiet_end_hour': _notifications.quietEndHour,
        'quiet_end_minute': _notifications.quietEndMinute,
        'notify_on_overdue': _notifications.notifyOnOverdue,
        'app_icon_badge': _notifications.appIconBadge,
        'group_notifications': _notifications.groupNotifications,
        'daily_notification_enabled': _notifications.dailyNotificationEnabled,
        'daily_notification_hour': _notifications.dailyNotificationHour,
        'daily_notification_minute': _notifications.dailyNotificationMinute,
        'timezone': _notifications.timezone,
        'timezone_follows_device': _notifications.timezoneFollowsDevice,
        ..._notificationContentKeys(_notificationContent),
        'language_code': _preferences.languageCode,
        'country_code': _preferences.countryCode,
        'show_holidays': _preferences.showHolidays,
        'holiday_region': _preferences.holidayRegion ?? '',
        'holiday_color': _preferences.holidayColorValue,
        'currency_symbol': _preferences.currencySymbol,
        'haptic_feedback': _preferences.hapticFeedback,
        'profile_display_name': _preferences.profileDisplayName,
        'profile_avatar_emoji': _preferences.profileAvatarEmoji,
        'profile_bio': _preferences.profileBio,
        'haptic_intensity': _preferences.hapticIntensity,
        'biometric_lock_enabled': _privacy.biometricLockEnabled,
        'pin_lock_enabled': _privacy.pinLockEnabled,
        'pin_length': _privacy.pinLength,
        'lock_timeout_minutes': _privacy.lockTimeoutMinutes,
        'secure_screen': _privacy.secureScreen,
        'secure_screen_opt_in_v1': true,
        'dashboard_sections': jsonEncode(
          _appearance.dashboardSectionVisibility,
        ),
        'dashboard_section_order': jsonEncode(
          _appearance.dashboardSectionOrder,
        ),
        'navbar_tabs': jsonEncode(_appearance.navbarTabOrder),
        'navbar_enabled': _appearance.navbarEnabled,
        'navbar_labels_mode': _appearance.navbarLabelsMode,
        'media_source': _dataSources.media.name,
        'games_source': _dataSources.games.name,
        'books_source': _dataSources.books.name,
        'places_source': _dataSources.places.name,
        'photos_source': _dataSources.photos.name,
        'tmdb_api_key': _dataSources.tmdbApiKey,
        'rawg_api_key': _dataSources.rawgApiKey,
        'google_books_api_key': _dataSources.googleBooksApiKey,
        'google_places_api_key': _dataSources.googlePlacesApiKey,
        'google_search_api_key': _dataSources.googleSearchApiKey,
        'google_search_engine_id': _dataSources.googleSearchEngineId,
      });
    } else if (!secureScreenOptInMigrated) {
      _pendingWrites['secure_screen'] = false;
      _pendingWrites[_secureScreenOptInKey] = true;
    }
    // Timezone migration and the first-run defaults are queued during load.
    // Flush them in the background: awaiting a write here left the native
    // splash forever when the filesystem was full or unresponsive. The values
    // are already applied in memory by setAll, and a failed write stays queued
    // for the next scheduled or lifecycle flush.
    if (_pendingWrites.isNotEmpty) unawaited(_flushPending());
    Intl.defaultLocale = _preferences.languageCode;
    _syncNotificationService();
    unawaited(NotificationService.refreshChannels());
  }

  // ──── Appearance ────────────────────────────────────────────────────────────

  Future<void> setThemeMode(ThemeMode mode) async {
    _appearance = _appearance.copyWith(themeMode: mode);
    notifyListeners();
    _set('theme_mode', _themeModeToString(mode));
  }

  Future<void> setAccentColor(Color color) async {
    _appearance = _appearance.copyWith(accentColor: color);
    BrainTheme.updateAccentColor(color);
    notifyListeners();
    _set('accent_color', color.toARGB32());
  }

  Future<void> setCompactMode(bool value) async {
    _appearance = _appearance.copyWith(compactMode: value);
    BrainTheme.updateCompactMode(value);
    notifyListeners();
    _set('compact_mode', value);
  }

  Future<void> setReduceMotion(bool value) async {
    _appearance = _appearance.copyWith(reduceMotion: value);
    BrainTheme.updateReduceMotion(value);
    notifyListeners();
    _set('reduce_motion', value);
  }

  Future<void> setFontScale(double value) async {
    _appearance = _appearance.copyWith(fontScale: value);
    notifyListeners();
    _set('font_scale', value);
  }

  Future<void> setUseDynamicColor(bool value) async {
    _appearance = _appearance.copyWith(useDynamicColor: value);
    BrainTheme.tryUseDynamicColor(value);
    notifyListeners();
    _set('use_dynamic_color', value);
  }

  Future<void> setFontFamily(String value) async {
    final family = _sanitizeFontFamily(value);
    _appearance = _appearance.copyWith(fontFamily: family);
    // Through BrainTheme, not BrainTypography: only the former clears the
    // cached ThemeData, and a stale cache keeps painting the old family.
    BrainTheme.updateFontFamily(family);
    notifyListeners();
    _set('font_family', family);
  }

  Future<void> setCornerRadius(double value) async {
    final clamped = value.isNaN || value.isInfinite
        ? 1.0
        : value.clamp(BrainTheme.cornerRadiusMin, BrainTheme.cornerRadiusMax);
    _appearance = _appearance.copyWith(cornerRadius: clamped);
    BrainTheme.updateCornerRadius(clamped);
    notifyListeners();
    _set('corner_radius', clamped);
  }

  Future<void> setAnimationSpeed(double value) async {
    final clamped = value.isNaN || value.isInfinite
        ? 1.0
        : value.clamp(
            BrainTheme.animationSpeedMin,
            BrainTheme.animationSpeedMax,
          );
    _appearance = _appearance.copyWith(animationSpeed: clamped);
    BrainTheme.updateAnimationSpeed(clamped);
    notifyListeners();
    _set('animation_speed', clamped);
  }

  Future<void> setOledBlack(bool value) async {
    _appearance = _appearance.copyWith(oledBlack: value);
    BrainTheme.updateOledBlack(value);
    notifyListeners();
    _set('oled_black', value);
  }

  Future<void> setReduceTransparency(bool value) async {
    _appearance = _appearance.copyWith(reduceTransparency: value);
    BrainTheme.updateReduceTransparency(value);
    notifyListeners();
    _set('reduce_transparency', value);
  }

  /// Resets only the visual layer (theme, accent, typography and effects).
  /// Layout, navigation and user data stay untouched.
  Future<void> resetAppearanceToDefaults() async {
    final defaults = AppearanceSettings();
    _appearance = _appearance.copyWith(
      themeMode: defaults.themeMode,
      accentColor: defaults.accentColor,
      compactMode: defaults.compactMode,
      reduceMotion: defaults.reduceMotion,
      fontScale: defaults.fontScale,
      useDynamicColor: defaults.useDynamicColor,
      fontFamily: defaults.fontFamily,
      cornerRadius: defaults.cornerRadius,
      animationSpeed: defaults.animationSpeed,
      oledBlack: defaults.oledBlack,
      reduceTransparency: defaults.reduceTransparency,
    );
    BrainTheme.updateAccentColor(defaults.accentColor);
    BrainTheme.updateCompactMode(defaults.compactMode);
    BrainTheme.updateReduceMotion(defaults.reduceMotion);
    BrainTheme.updateCornerRadius(defaults.cornerRadius);
    BrainTheme.updateAnimationSpeed(defaults.animationSpeed);
    BrainTheme.updateOledBlack(defaults.oledBlack);
    BrainTheme.updateReduceTransparency(defaults.reduceTransparency);
    BrainTheme.tryUseDynamicColor(defaults.useDynamicColor);
    BrainTheme.updateFontFamily(defaults.fontFamily);
    notifyListeners();
    _set('theme_mode', _themeModeToString(defaults.themeMode));
    _set('accent_color', defaults.accentColor.toARGB32());
    _set('compact_mode', defaults.compactMode);
    _set('reduce_motion', defaults.reduceMotion);
    _set('font_scale', defaults.fontScale);
    _set('use_dynamic_color', defaults.useDynamicColor);
    _set('font_family', defaults.fontFamily);
    _set('corner_radius', defaults.cornerRadius);
    _set('animation_speed', defaults.animationSpeed);
    _set('oled_black', defaults.oledBlack);
    _set('reduce_transparency', defaults.reduceTransparency);
  }

  // ──── Layout preferences ───────────────────────────────────────────────────

  Future<void> setLandingTabId(String value) async {
    final tab = _sanitizeTabId(value, LayoutPreferences.defaultLandingTabId);
    _layout = _layout.copyWith(landingTabId: tab);
    notifyListeners();
    _set('landing_tab_id', tab);
  }

  Future<void> setSidebarWidth(int value) async {
    final clamped = _clampInt(
      value,
      LayoutPreferences.minSidebarWidth,
      LayoutPreferences.maxSidebarWidth,
    );
    _layout = _layout.copyWith(sidebarWidth: clamped);
    notifyListeners();
    _set('sidebar_width', clamped);
  }

  Future<void> setSidebarMainExpanded(bool value) async {
    _layout = _layout.copyWith(sidebarMainExpanded: value);
    notifyListeners();
    _set('sidebar_main_expanded', value);
  }

  Future<void> setSidebarPlanningExpanded(bool value) async {
    _layout = _layout.copyWith(sidebarPlanningExpanded: value);
    notifyListeners();
    _set('sidebar_planning_expanded', value);
  }

  Future<void> setResumeLastTab(bool value) async {
    if (value == _layout.resumeLastTab) return;
    _layout = _layout.copyWith(resumeLastTab: value);
    notifyListeners();
    _set('resume_last_tab', value);
  }

  /// Remembers the active module for the "resume last tab" option. Called on
  /// every tap, so it only writes when the id actually changes.
  Future<void> setLastTabId(String value) async {
    if (!AppNavTabs.ids.contains(value) || value == lastTabId) return;
    _set('last_tab_id', value);
  }

  Future<void> setHiddenTabs(List<String> value) async {
    final seen = <String>{};
    final cleaned = [
      for (final tab in value)
        if (AppNavTabs.ids.contains(tab) && seen.add(tab)) tab,
    ];
    _layout = _layout.copyWith(hiddenTabs: cleaned);
    notifyListeners();
    _set('hidden_tabs', jsonEncode(cleaned));
  }

  // ──── Format preferences ───────────────────────────────────────────────────

  Future<void> setWeekStart(int value) async {
    final weekStart = _sanitizeWeekStart(value);
    _format = _format.copyWith(weekStart: weekStart);
    _syncFormatPrefs();
    notifyListeners();
    _set('week_start', weekStart);
  }

  Future<void> setDateFormat(String value) async {
    final dateFormat = _sanitizeDateFormat(value);
    _format = _format.copyWith(dateFormat: dateFormat);
    _syncFormatPrefs();
    notifyListeners();
    _set('date_format', dateFormat);
  }

  Future<void> setTimeFormat24h(bool value) async {
    _format = _format.copyWith(timeFormat24h: value);
    _syncFormatPrefs();
    notifyListeners();
    _set('time_format_24h', value);
  }

  Future<void> setMoneySymbolPosition(String value) async {
    final position = _sanitizeMoneySymbolPosition(value);
    _format = _format.copyWith(moneySymbolPosition: position);
    _syncFormatPrefs();
    notifyListeners();
    _set('money_symbol_position', position);
  }

  Future<void> setMoneyDecimals(int value) async {
    final decimals = _clampInt(value, 0, 4);
    _format = _format.copyWith(moneyDecimals: decimals);
    _syncFormatPrefs();
    notifyListeners();
    _set('money_decimals', decimals);
  }

  // ──── Behavior preferences ─────────────────────────────────────────────────

  Future<void> setShimmerEnabled(bool value) async {
    _behavior = _behavior.copyWith(shimmerEnabled: value);
    notifyListeners();
    _set('shimmer_enabled', value);
  }

  Future<void> setShowSuccessMessages(bool value) async {
    _behavior = _behavior.copyWith(showSuccessMessages: value);
    notifyListeners();
    _set('show_success_messages', value);
  }

  Future<void> setNotesAutosaveEnabled(bool value) async {
    _behavior = _behavior.copyWith(notesAutosaveEnabled: value);
    notifyListeners();
    _set('notes_autosave_enabled', value);
  }

  Future<void> setCollectionHeadersCollapsed(bool value) async {
    if (value == _behavior.collectionHeadersCollapsed) return;
    _behavior = _behavior.copyWith(collectionHeadersCollapsed: value);
    notifyListeners();
    _set('collection_headers_collapsed', value);
  }

  Future<void> setToastDurationSeconds(int value) async {
    final clamped = _clampInt(
      value,
      BehaviorPreferences.minToastDurationSeconds,
      BehaviorPreferences.maxToastDurationSeconds,
    );
    _behavior = _behavior.copyWith(toastDurationSeconds: clamped);
    notifyListeners();
    _set('toast_duration_seconds', clamped);
  }

  Future<void> setScreenDefault(String key, String value) async {
    final options = BehaviorPreferences.screenDefaultOptions[key];
    if (options == null || !options.contains(value)) return;
    final updated = Map<String, String>.from(_behavior.screenDefaults);
    updated[key] = value;
    _behavior = _behavior.copyWith(screenDefaults: updated);
    notifyListeners();
    _set('screen_defaults', jsonEncode(updated));
  }

  // ──── External data sources ────────────────────────────────────────────────

  void _applyDataSources(DataSourceConfig value, String key, Object write) {
    _dataSources = value;
    _syncDataSources();
    notifyListeners();
    _set(key, write);
  }

  Future<void> setMediaApiSource(MediaApiSource value) async {
    if (value == _dataSources.media) return;
    _applyDataSources(
      _dataSources.copyWith(media: value),
      'media_source',
      value.name,
    );
  }

  Future<void> setGamesApiSource(GamesApiSource value) async {
    if (value == _dataSources.games) return;
    _applyDataSources(
      _dataSources.copyWith(games: value),
      'games_source',
      value.name,
    );
  }

  Future<void> setBooksApiSource(BooksApiSource value) async {
    if (value == _dataSources.books) return;
    _applyDataSources(
      _dataSources.copyWith(books: value),
      'books_source',
      value.name,
    );
  }

  Future<void> setPlacesApiSource(PlacesApiSource value) async {
    if (value == _dataSources.places) return;
    _applyDataSources(
      _dataSources.copyWith(places: value),
      'places_source',
      value.name,
    );
  }

  Future<void> setPhotosApiSource(PhotosApiSource value) async {
    if (value == _dataSources.photos) return;
    _applyDataSources(
      _dataSources.copyWith(photos: value),
      'photos_source',
      value.name,
    );
  }

  Future<void> setTmdbApiKey(String value) async {
    final clean = DataSourceConfig.sanitizeKey(value);
    if (clean == _dataSources.tmdbApiKey) return;
    _applyDataSources(
      _dataSources.copyWith(tmdbApiKey: clean),
      'tmdb_api_key',
      clean,
    );
  }

  Future<void> setRawgApiKey(String value) async {
    final clean = DataSourceConfig.sanitizeKey(value);
    if (clean == _dataSources.rawgApiKey) return;
    _applyDataSources(
      _dataSources.copyWith(rawgApiKey: clean),
      'rawg_api_key',
      clean,
    );
  }

  Future<void> setGoogleBooksApiKey(String value) async {
    final clean = DataSourceConfig.sanitizeKey(value);
    if (clean == _dataSources.googleBooksApiKey) return;
    _applyDataSources(
      _dataSources.copyWith(googleBooksApiKey: clean),
      'google_books_api_key',
      clean,
    );
  }

  Future<void> setGooglePlacesApiKey(String value) async {
    final clean = DataSourceConfig.sanitizeKey(value);
    if (clean == _dataSources.googlePlacesApiKey) return;
    _applyDataSources(
      _dataSources.copyWith(googlePlacesApiKey: clean),
      'google_places_api_key',
      clean,
    );
  }

  Future<void> setGoogleSearchApiKey(String value) async {
    final clean = DataSourceConfig.sanitizeKey(value);
    if (clean == _dataSources.googleSearchApiKey) return;
    _applyDataSources(
      _dataSources.copyWith(googleSearchApiKey: clean),
      'google_search_api_key',
      clean,
    );
  }

  Future<void> setGoogleSearchEngineId(String value) async {
    final clean = DataSourceConfig.sanitizeKey(value);
    if (clean == _dataSources.googleSearchEngineId) return;
    _applyDataSources(
      _dataSources.copyWith(googleSearchEngineId: clean),
      'google_search_engine_id',
      clean,
    );
  }

  // ──── Notifications ─────────────────────────────────────────────────────────

  Future<void> setNotificationsEnabled(bool value) async {
    _notifications = _notifications.copyWith(enabled: value);
    _syncNotificationService();
    notifyListeners();
    _set('notifications_enabled', value);
  }

  /// Re-applies the current notification settings and reschedules pending
  /// reminders. Used when exact-alarm access is granted after the reminders
  /// were already scheduled inexactly.
  void rescheduleNotifications() => onNotificationSettingsChanged?.call();

  Future<void> setRemind24h(bool value) async {
    _notifications = _notifications.copyWith(remind24h: value);
    _syncNotificationService();
    notifyListeners();
    _set('remind_24h', value);
  }

  Future<void> setRemind1h(bool value) async {
    _notifications = _notifications.copyWith(remind1h: value);
    _syncNotificationService();
    notifyListeners();
    _set('remind_1h', value);
  }

  Future<void> setDefaultReminderMinutes(int minutes) async {
    _notifications = _notifications.copyWith(defaultReminderMinutes: minutes);
    _syncNotificationService();
    notifyListeners();
    _set('default_reminder_minutes', minutes);
  }

  Future<void> setQuietHoursEnabled(bool value) async {
    _notifications = _notifications.copyWith(quietHoursEnabled: value);
    _syncNotificationService();
    notifyListeners();
    _set('quiet_hours_enabled', value);
  }

  Future<void> setQuietStart(TimeOfDay time) async {
    _notifications = _notifications.copyWith(
      quietStartHour: time.hour,
      quietStartMinute: time.minute,
    );
    _syncNotificationService();
    notifyListeners();
    _pendingWrites['quiet_start_hour'] = time.hour;
    _set('quiet_start_minute', time.minute);
  }

  Future<void> setQuietEnd(TimeOfDay time) async {
    _notifications = _notifications.copyWith(
      quietEndHour: time.hour,
      quietEndMinute: time.minute,
    );
    _syncNotificationService();
    notifyListeners();
    _pendingWrites['quiet_end_hour'] = time.hour;
    _set('quiet_end_minute', time.minute);
  }

  Future<void> setNotifyOnOverdue(bool value) async {
    _notifications = _notifications.copyWith(notifyOnOverdue: value);
    // Overdue reminders are scheduled one shot per task: without re-syncing,
    // disabling the toggle left the already armed alarms firing.
    _syncNotificationService();
    notifyListeners();
    _set('notify_on_overdue', value);
  }

  Future<void> setDailyNotificationEnabled(bool value) async {
    _notifications = _notifications.copyWith(dailyNotificationEnabled: value);
    _syncNotificationService();
    notifyListeners();
    _set('daily_notification_enabled', value);
  }

  Future<void> setPortableBackupReminderEnabled(bool value) async {
    _notifications = _notifications.copyWith(
      portableBackupReminderEnabled: value,
    );
    _syncNotificationService();
    notifyListeners();
    _set('portable_backup_reminder_enabled', value);
  }

  Future<void> setDailyNotificationTime(TimeOfDay time) async {
    _notifications = _notifications.copyWith(
      dailyNotificationHour: time.hour,
      dailyNotificationMinute: time.minute,
    );
    _syncNotificationService();
    notifyListeners();
    _pendingWrites['daily_notification_hour'] = time.hour;
    _set('daily_notification_minute', time.minute);
  }

  Future<void> setTimezone(String value, {bool followDevice = false}) async {
    final clean = value.trim();
    if (!isKnownTimezone(clean)) return;
    // Selecting the same zone explicitly still has to switch the install off
    // "follow the device"; otherwise a later trip silently moves reminders.
    if (clean == _notifications.timezone &&
        !followDevice &&
        !_notifications.timezoneFollowsDevice) {
      return;
    }
    _notifications = _notifications.copyWith(
      timezone: clean,
      timezoneFollowsDevice: followDevice,
    );
    _syncNotificationService();
    notifyListeners();
    _pendingWrites['timezone'] = clean;
    _pendingWrites['timezone_follows_device'] = followDevice;
    // Mark the zone as the one the device was in so the next travel/OS change
    // moves the reminders with it. A manual choice keeps pointing elsewhere.
    if (followDevice) _pendingWrites['last_device_timezone'] = clean;
    _scheduleFlush();
  }

  // ──── Notification Content ─────────────────────────────────────────────────

  NotificationContentSettings _loadNotificationContent() {
    final d = NotificationContentSettings.localizedFor(
      Locale(_preferences.languageCode),
    );
    return NotificationContentSettings(
      customIcon: _settings.getString('notif_custom_icon') ?? d.customIcon,
      customTitle: _settings.getString('notif_custom_title') ?? d.customTitle,
      customBody: _settings.getString('notif_custom_body') ?? d.customBody,
      twentyFourIcon: _settings.getString('notif_24h_icon') ?? d.twentyFourIcon,
      twentyFourTitle:
          _settings.getString('notif_24h_title') ?? d.twentyFourTitle,
      twentyFourBody: _settings.getString('notif_24h_body') ?? d.twentyFourBody,
      oneHourIcon: _settings.getString('notif_1h_icon') ?? d.oneHourIcon,
      oneHourTitle: _settings.getString('notif_1h_title') ?? d.oneHourTitle,
      oneHourBody: _settings.getString('notif_1h_body') ?? d.oneHourBody,
      recurringIcon:
          _settings.getString('notif_recurring_icon') ?? d.recurringIcon,
      recurringTitle:
          _settings.getString('notif_recurring_title') ?? d.recurringTitle,
      recurringBody:
          _settings.getString('notif_recurring_body') ?? d.recurringBody,
      dailyIcon: _settings.getString('notif_daily_icon') ?? d.dailyIcon,
      dailyTitle: _settings.getString('notif_daily_title') ?? d.dailyTitle,
      dailyBodyWithTasks:
          _settings.getString('notif_daily_body_tasks') ?? d.dailyBodyWithTasks,
      dailyBodyNoTasks:
          _settings.getString('notif_daily_body_empty') ?? d.dailyBodyNoTasks,
      overdueIcon: _settings.getString('notif_overdue_icon') ?? d.overdueIcon,
      overdueTitle:
          _settings.getString('notif_overdue_title') ?? d.overdueTitle,
      overdueBody: _settings.getString('notif_overdue_body') ?? d.overdueBody,
      eventIcon: _settings.getString('notif_event_icon') ?? d.eventIcon,
      eventTitle: _settings.getString('notif_event_title') ?? d.eventTitle,
      eventBody: _settings.getString('notif_event_body') ?? d.eventBody,
    );
  }

  static Map<String, dynamic> _notificationContentKeys(
    NotificationContentSettings c,
  ) {
    return {
      'notif_custom_icon': c.customIcon,
      'notif_custom_title': c.customTitle,
      'notif_custom_body': c.customBody,
      'notif_24h_icon': c.twentyFourIcon,
      'notif_24h_title': c.twentyFourTitle,
      'notif_24h_body': c.twentyFourBody,
      'notif_1h_icon': c.oneHourIcon,
      'notif_1h_title': c.oneHourTitle,
      'notif_1h_body': c.oneHourBody,
      'notif_recurring_icon': c.recurringIcon,
      'notif_recurring_title': c.recurringTitle,
      'notif_recurring_body': c.recurringBody,
      'notif_daily_icon': c.dailyIcon,
      'notif_daily_title': c.dailyTitle,
      'notif_daily_body_tasks': c.dailyBodyWithTasks,
      'notif_daily_body_empty': c.dailyBodyNoTasks,
      'notif_overdue_icon': c.overdueIcon,
      'notif_overdue_title': c.overdueTitle,
      'notif_overdue_body': c.overdueBody,
      'notif_event_icon': c.eventIcon,
      'notif_event_title': c.eventTitle,
      'notif_event_body': c.eventBody,
    };
  }

  Future<void> setNotificationContent(NotificationContentSettings value) async {
    _notificationContent = value;
    _pendingWrites.addAll(_notificationContentKeys(value));
    _syncNotificationService();
    notifyListeners();
    _scheduleFlush();
  }

  // ──── General Preferences ───────────────────────────────────────────────────

  Future<void> setLocale(Locale locale) async {
    final previous = _preferences.languageCode;
    _preferences = _preferences.copyWith(languageCode: locale.languageCode);
    if (previous != locale.languageCode) {
      Intl.defaultLocale = locale.languageCode;
      // The notification templates come from the ARB and are stored as resolved
      // text, so a language switch has to re-derive the ones still untouched or
      // every reminder keeps the previous language. Custom text is kept.
      _notificationContent = _notificationContent.retranslated(
        from: NotificationContentSettings.localizedFor(Locale(previous)),
        to: NotificationContentSettings.localizedFor(locale),
      );
      _pendingWrites.addAll(_notificationContentKeys(_notificationContent));
      _syncNotificationService();
      unawaited(NotificationService.refreshChannels());
    }
    notifyListeners();
    _set('language_code', locale.languageCode);
  }

  Future<void> setCountryCode(String code) async {
    final changed = code != _preferences.countryCode;
    _preferences = _preferences.copyWith(
      countryCode: code,
      clearHolidayRegion: changed,
    );
    notifyListeners();
    _set('country_code', code);
    if (changed) _set('holiday_region', '');
  }

  Future<void> setHolidayRegion(String? regionCode) async {
    final region = (regionCode == null || regionCode.isEmpty)
        ? null
        : regionCode;
    _preferences = _preferences.copyWith(
      holidayRegion: region,
      clearHolidayRegion: region == null,
    );
    notifyListeners();
    _set('holiday_region', region ?? '');
  }

  Future<void> setShowHolidays(bool value) async {
    _preferences = _preferences.copyWith(showHolidays: value);
    notifyListeners();
    _set('show_holidays', value);
  }

  Future<void> setHolidayColor(int colorValue) async {
    _preferences = _preferences.copyWith(holidayColorValue: colorValue);
    notifyListeners();
    _set('holiday_color', colorValue);
  }

  Future<void> setShowTasksInCalendar(bool value) async {
    _preferences = _preferences.copyWith(showTasksInCalendar: value);
    notifyListeners();
    _set('show_tasks_in_calendar', value);
  }

  Future<void> setShowProjectsInCalendar(bool value) async {
    _preferences = _preferences.copyWith(showProjectsInCalendar: value);
    notifyListeners();
    _set('show_projects_in_calendar', value);
  }

  Future<void> setCurrencySymbol(String value) async {
    _preferences = _preferences.copyWith(currencySymbol: value);
    notifyListeners();
    _set('currency_symbol', value);
  }

  Future<void> setHapticFeedback(bool value) async {
    _preferences = _preferences.copyWith(hapticFeedback: value);
    notifyListeners();
    _set('haptic_feedback', value);
  }

  // ──── Profile ───────────────────────────────────────────────────────────────

  String get profileName => _preferences.profileDisplayName;

  String get profileAvatarEmoji => _preferences.profileAvatarEmoji;

  String get profileBio => _preferences.profileBio;

  Future<void> setProfileDisplayName(String value) async {
    _preferences = _preferences.copyWith(profileDisplayName: value);
    notifyListeners();
    _set('profile_display_name', value);
  }

  Future<void> setProfileAvatarEmoji(String value) async {
    _preferences = _preferences.copyWith(profileAvatarEmoji: value);
    notifyListeners();
    _set('profile_avatar_emoji', value);
  }

  Future<void> setProfileBio(String value) async {
    _preferences = _preferences.copyWith(profileBio: value);
    notifyListeners();
    _set('profile_bio', value);
  }

  // ──── Appearance (extra) ────────────────────────────────────────────────────

  static String _sanitizeFontFamily(String? value) =>
      value != null && BrainTypography.availableFamilies.contains(value)
      ? value
      : BrainTypography.defaultFontFamily;

  static String _sanitizeTabId(String? value, String fallback) =>
      value != null && AppNavTabs.ids.contains(value) ? value : fallback;

  static String _sanitizeNavbarLabelsMode(String? value) =>
      value != null && AppearanceSettings.navbarLabelsModes.contains(value)
      ? value
      : 'always';

  static int _sanitizeWeekStart(int value) =>
      value >= 1 && value <= 7 ? value : FormatPreferences.defaultWeekStart;

  static String _sanitizeDateFormat(String? value) =>
      value != null && FormatPrefs.dateFormatIds.contains(value)
      ? value
      : FormatPreferences.defaultDateFormat;

  static String _sanitizeMoneySymbolPosition(String? value) =>
      value != null && FormatPrefs.moneySymbolPositions.contains(value)
      ? value
      : FormatPreferences.defaultMoneySymbolPosition;

  List<String> _loadHiddenTabs() {
    final stored = _settings.getString('hidden_tabs');
    if (stored == null || stored.isEmpty) return <String>[];
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! List) return <String>[];
      final seen = <String>{};
      return [
        for (final value in decoded)
          if (value is String &&
              AppNavTabs.ids.contains(value) &&
              seen.add(value))
            value,
      ];
    } catch (_) {
      return <String>[];
    }
  }

  Map<String, String> _loadScreenDefaults() {
    final merged = Map<String, String>.from(
      BehaviorPreferences.defaultScreenDefaults,
    );
    final stored = _settings.getString('screen_defaults');
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = jsonDecode(stored);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final key = entry.key;
            final value = entry.value;
            if (key is String && value is String) {
              final options = BehaviorPreferences.screenDefaultOptions[key];
              if (options != null && options.contains(value)) {
                merged[key] = value;
              }
            }
          }
        }
      } catch (_) {
        // A malformed value falls back to the current defaults.
      }
    }
    // Installs created before Agenda became the default still carry the old
    // "list" or "board" value even if the user never changed it. Apply the new
    // default once; after this marker the user's explicit choice is preserved.
    const migrationKey = 'tasks_agenda_default_migrated_v1';
    if (!_settings.getBool(migrationKey)) {
      if (merged['tasks_view'] == 'list') {
        merged['tasks_view'] = 'agenda';
      }
      unawaited(
        _settings.setBool(migrationKey, true).catchError((_) {
          // A full or read-only disk must not turn the migration marker into
          // an unhandled startup error; the next load retries it.
        }),
      );
    }
    // The Board view no longer exists, so an old stored value falls back to
    // Agenda even when the migration marker was already written.
    if (merged['tasks_view'] == 'board') {
      merged['tasks_view'] = 'agenda';
    }
    return merged;
  }

  void _syncFormatPrefs() {
    FormatPrefs.update(
      weekStart: _format.weekStart,
      dateFormat: _format.dateFormat,
      timeFormat24h: _format.timeFormat24h,
      moneySymbolPosition: _format.moneySymbolPosition,
      moneyDecimals: _format.moneyDecimals,
    );
  }

  Map<String, bool> _loadDashboardVisibility() {
    final stored = _settings.getString('dashboard_sections');
    if (stored == null || stored.isEmpty) {
      return Map.from(AppearanceSettings.defaultDashboardVisibility);
    }
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! Map) {
        return Map.from(AppearanceSettings.defaultDashboardVisibility);
      }
      return _mergeDashboardVisibility(decoded);
    } catch (_) {
      return Map.from(AppearanceSettings.defaultDashboardVisibility);
    }
  }

  Map<String, bool> _mergeDashboardVisibility(Map<dynamic, dynamic> stored) {
    final defaults = AppearanceSettings.defaultDashboardVisibility;
    final merged = Map<String, bool>.from(defaults);
    for (final entry in stored.entries) {
      if (entry.key is String &&
          entry.value is bool &&
          defaults.containsKey(entry.key as String)) {
        merged[entry.key as String] = entry.value as bool;
      }
    }
    return merged;
  }

  void _saveDashboardVisibility(Map<String, bool> visibility) {
    _set('dashboard_sections', jsonEncode(visibility));
  }

  bool isDashboardSectionVisible(String section) =>
      _appearance.dashboardSectionVisibility[section] ?? true;

  Future<void> setDashboardSectionVisibility(
    String section,
    bool visible,
  ) async {
    if (!AppearanceSettings.defaultDashboardVisibility.containsKey(section)) {
      return;
    }
    final updated = Map<String, bool>.from(
      _appearance.dashboardSectionVisibility,
    );
    updated[section] = visible;
    _appearance = _appearance.copyWith(dashboardSectionVisibility: updated);
    notifyListeners();
    _saveDashboardVisibility(updated);
  }

  List<String> _loadDashboardSectionOrder() {
    final stored = _settings.getString('dashboard_section_order');
    if (stored == null || stored.isEmpty) {
      return List.from(AppearanceSettings.defaultDashboardSectionOrder);
    }
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! List) {
        return List.from(AppearanceSettings.defaultDashboardSectionOrder);
      }
      return _normalizeDashboardSectionOrder(decoded);
    } catch (_) {
      return List.from(AppearanceSettings.defaultDashboardSectionOrder);
    }
  }

  List<String> _normalizeDashboardSectionOrder(Iterable<dynamic> values) {
    final supported = AppearanceSettings.defaultDashboardSectionOrder.toSet();
    final seen = <String>{};
    final normalized = <String>[];
    for (final value in values) {
      if (value is String && supported.contains(value) && seen.add(value)) {
        normalized.add(value);
      }
    }
    for (final section in AppearanceSettings.defaultDashboardSectionOrder) {
      if (seen.add(section)) normalized.add(section);
    }
    return normalized;
  }

  Future<void> setDashboardSectionOrder(List<String> order) async {
    final normalized = _normalizeDashboardSectionOrder(order);
    _appearance = _appearance.copyWith(dashboardSectionOrder: normalized);
    notifyListeners();
    _set('dashboard_section_order', jsonEncode(normalized));
  }

  // ──── Navbar Tab Order ──────────────────────────────────────────────────────

  List<String> _loadNavbarTabOrder() {
    final stored = _settings.getString('navbar_tabs');
    if (stored == null || stored.isEmpty) {
      return List.from(AppearanceSettings.defaultNavbarTabOrder);
    }
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! List) {
        return List.from(AppearanceSettings.defaultNavbarTabOrder);
      }
      final tabs = decoded.cast<String>();
      final valid = tabs
          .where((t) => AppearanceSettings.allAvailableTabs.contains(t))
          .toList();
      if (valid.isEmpty) {
        return List.from(AppearanceSettings.defaultNavbarTabOrder);
      }
      return valid;
    } catch (_) {
      return List.from(AppearanceSettings.defaultNavbarTabOrder);
    }
  }

  void _saveNavbarTabOrder(List<String> order) {
    _set('navbar_tabs', jsonEncode(order));
  }

  Future<void> setNavbarTabOrder(List<String> order) async {
    final seen = <String>{};
    var clamped = [
      for (final tab in order)
        if (AppNavTabs.ids.contains(tab) && seen.add(tab)) tab,
    ].take(AppearanceSettings.maxNavbarTabs).toList();
    if (!clamped.contains('dashboard')) {
      clamped.insert(0, 'dashboard');
    }
    if (clamped.length < AppearanceSettings.minNavbarTabs) {
      clamped = List.from(_appearance.navbarTabOrder);
      if (clamped.length < AppearanceSettings.minNavbarTabs) {
        clamped = List.from(AppearanceSettings.defaultNavbarTabOrder);
      }
    }
    _appearance = _appearance.copyWith(navbarTabOrder: clamped);
    notifyListeners();
    _saveNavbarTabOrder(clamped);
  }

  Future<void> resetNavbarTabOrder() async {
    await setNavbarTabOrder(AppearanceSettings.defaultNavbarTabOrder);
  }

  Future<void> resetNavbarDefaults() async {
    await setNavbarTabOrder(AppearanceSettings.defaultNavbarTabOrder);
    if (!_appearance.navbarEnabled) {
      await setNavbarEnabled(true);
    }
  }

  Future<void> setNavbarEnabled(bool value) async {
    _appearance = _appearance.copyWith(navbarEnabled: value);
    notifyListeners();
    _set('navbar_enabled', value);
  }

  Future<void> setNavbarLabelsMode(String value) async {
    final mode = _sanitizeNavbarLabelsMode(value);
    if (mode == _appearance.navbarLabelsMode) return;
    _appearance = _appearance.copyWith(navbarLabelsMode: mode);
    notifyListeners();
    _set('navbar_labels_mode', mode);
  }

  // ──── Notifications (extra) ─────────────────────────────────────────────────

  Future<void> setAppIconBadge(bool value) async {
    _notifications = _notifications.copyWith(appIconBadge: value);
    // The badge is part of the notification payload, so the service has to
    // know about the change before the next reminder is scheduled.
    _syncNotificationService();
    notifyListeners();
    _set('app_icon_badge', value);
  }

  Future<void> setGroupNotifications(bool value) async {
    _notifications = _notifications.copyWith(groupNotifications: value);
    _syncNotificationService();
    notifyListeners();
    _set('group_notifications', value);
  }

  // ──── General Preferences (extra) ───────────────────────────────────────────

  Future<void> setHapticIntensity(String value) async {
    _preferences = _preferences.copyWith(hapticIntensity: value);
    notifyListeners();
    _set('haptic_intensity', value);
  }

  // ──── Privacy ───────────────────────────────────────────────────────────────

  /// Biometric unlock is a shortcut for the app lock, never the only key: the
  /// PIN stays as the fallback for a wet finger, a broken sensor or a face the
  /// device no longer recognises. Without a PIN there is nothing to fall back
  /// to, so the combination is refused here and not only in the screen.
  Future<void> setBiometricLockEnabled(bool value) async {
    if (value && !_privacy.pinLockEnabled) {
      throw StateError(
        'Biometric unlock needs an app PIN: it is the only fallback.',
      );
    }
    _privacy = _privacy.copyWith(biometricLockEnabled: value);
    notifyListeners();
    _set('biometric_lock_enabled', value);
  }

  /// Forward wall-clock movement since the previous app launch or background
  /// transition. Zero on a fresh install and after a rollback.
  ///
  /// Trash expiry uses it to skip a purge after a large clock jump instead of
  /// treating a changed clock as elapsed time.
  Duration get forwardClockJump => _forwardClockJump;

  /// Returns the pending observation once and clears it, so a single large
  /// launch gap cannot suppress every later purge in this session.
  Duration consumeForwardClockJump() {
    final jump = _forwardClockJump;
    _forwardClockJump = Duration.zero;
    return jump;
  }

  void _recordClockObservation({bool persist = true}) {
    final nowMs = _now().toUtc().millisecondsSinceEpoch;
    final previous = _lastSeenClockMs;
    _forwardClockJump = previous > 0 && nowMs > previous
        ? Duration(milliseconds: nowMs - previous)
        : Duration.zero;
    _lastSeenClockMs = nowMs;
    if (persist) _pendingWrites[_clockObservationKey] = nowMs;
  }

  static int _pinLockoutSeconds(int attempts) {
    if (attempts < 3) return 0;
    final exponent = (attempts - 3).clamp(0, 6);
    return (5 * (1 << exponent)).clamp(5, 300);
  }

  /// Restores a pending lockout without trusting the device clock.
  ///
  /// The persisted value only says a block is pending. The lock screen counts
  /// it down in real time and calls [markPinLockoutServed] when it finishes,
  /// so killing the app or moving the clock cannot shorten the block.
  void _restorePinLockout() {
    final storedBlockedUntil = DateTime.tryParse(
      _settings.getString('pin_blocked_until') ?? '',
    );
    final blockSeconds = _pinLockoutSeconds(_pinFailedAttempts);
    _pinArmedAtWatch = _sessionWatch.elapsed;
    if (storedBlockedUntil == null || blockSeconds <= 0) {
      _pinBlockedUntil = null;
      _pinSessionRemaining = Duration.zero;
      return;
    }
    final block = Duration(seconds: blockSeconds);
    _pinBlockedUntil = _now().toUtc().add(block);
    _pinSessionRemaining = block;
    _pendingWrites['pin_blocked_until'] = _pinBlockedUntil!.toIso8601String();
  }

  /// Time left in the current PIN lockout, measured with the session's
  /// monotonic clock so changing the device clock cannot shorten it.
  Duration get pinLockoutRemaining {
    if (_pinBlockedUntil == null) return Duration.zero;
    final left =
        _pinSessionRemaining - (_sessionWatch.elapsed - _pinArmedAtWatch);
    return left.isNegative ? Duration.zero : left;
  }

  /// Called by the lock screen after its real-time countdown reaches zero.
  ///
  /// Persisting the cleared block here, instead of trusting the wall clock on
  /// the next launch, is what makes the lockout survive clock changes and
  /// force-quits without blocking a user who already waited it out.
  Future<void> markPinLockoutServed() async {
    if (_pinBlockedUntil == null) return;
    _pinBlockedUntil = null;
    _pinSessionRemaining = Duration.zero;
    _pendingWrites['pin_blocked_until'] = '';
    notifyListeners();
    await _flushPending();
  }

  /// Records one wrong PIN and starts a temporary lockout after three tries.
  /// The delay grows from 5 seconds to five minutes; the counter is persisted
  /// in the encrypted settings so force-quitting does not reset it.
  Future<void> registerFailedPinAttempt() async {
    _pinFailedAttempts = (_pinFailedAttempts + 1).clamp(0, 1000);
    final seconds = _pinLockoutSeconds(_pinFailedAttempts);
    if (seconds > 0) {
      final block = Duration(seconds: seconds);
      _pinBlockedUntil = _now().toUtc().add(block);
      _pinSessionRemaining = block;
      _pinArmedAtWatch = _sessionWatch.elapsed;
    } else {
      _pinBlockedUntil = null;
      _pinSessionRemaining = Duration.zero;
    }
    _pendingWrites['pin_failed_attempts'] = _pinFailedAttempts;
    _pendingWrites['pin_blocked_until'] =
        _pinBlockedUntil?.toIso8601String() ?? '';
    notifyListeners();
    // Persist before the next attempt: a wrong-PIN script must not be able to
    // reset the counter by killing the process. If the write fails, the
    // in-memory lockout still blocks this session and the retry scheduler keeps
    // trying to save it.
    if (!await _flushPending()) {
      _scheduleFlush(_retryDelay);
      AppLogger().error(
        'PIN failure count could not be persisted yet',
        category: LogCategory.auth,
        zone: LogZone.security,
      );
    }
  }

  Future<void> clearPinFailures() async {
    _pinFailedAttempts = 0;
    _pinBlockedUntil = null;
    _pinSessionRemaining = Duration.zero;
    _pendingWrites['pin_failed_attempts'] = 0;
    _pendingWrites['pin_blocked_until'] = '';
    notifyListeners();
    // The unlock screen must not report success while the old lockout is still
    // the last value on disk.
    await _flushPending();
  }

  Future<void> setPinLockEnabled({
    required bool value,
    String? pinHash,
    int? pinLength,
  }) async {
    final previousPrivacy = _privacy;
    _pinFailedAttempts = 0;
    _pinBlockedUntil = null;
    _pinSessionRemaining = Duration.zero;
    _pendingWrites['pin_failed_attempts'] = 0;
    _pendingWrites['pin_blocked_until'] = '';
    if (value) {
      final hashToStore = pinHash ?? _privacy.pinHash;
      if (hashToStore == null || hashToStore.isEmpty) {
        throw StateError(
          'A PIN digest is required before enabling the app lock.',
        );
      }
      if (pinHash != null) {
        await _secureStore.write(_pinHashStoreKey, pinHash);
      }
    }

    final hadBiometrics = _privacy.biometricLockEnabled;
    _privacy = _privacy.copyWith(
      pinLockEnabled: value,
      pinHash: value ? (pinHash ?? _privacy.pinHash) : null,
      clearPinHash: !value,
      pinLength: pinLength ?? _privacy.pinLength,
      // Removing the PIN also removes the lock it was the fallback for.
      biometricLockEnabled: value ? _privacy.biometricLockEnabled : false,
    );
    notifyListeners();
    _pendingWrites['pin_lock_enabled'] = value;
    if (!value && hadBiometrics) {
      _pendingWrites['biometric_lock_enabled'] = false;
    }
    if (pinLength != null) {
      _pendingWrites['pin_length'] = pinLength;
    }

    if (value) {
      // The UI reports success after this returns. Persist the flag now, or a
      // kill in the debounce window leaves an orphan verifier that the next
      // launch deletes, starting the app unlocked.
      _batchTimer?.cancel();
      if (!await _flushPending()) {
        _privacy = previousPrivacy;
        _pendingWrites.remove('pin_lock_enabled');
        _pendingWrites.remove('pin_length');
        notifyListeners();
        final previousHash = previousPrivacy.pinHash;
        if (previousHash == null) {
          await _secureStore.delete(_pinHashStoreKey);
        } else {
          await _secureStore.write(_pinHashStoreKey, previousHash);
        }
        throw StateError(
          'The app lock could not be enabled because the settings were not saved.',
        );
      }
      return;
    }

    // The flag has to reach the disk before the verifier disappears: the other
    // order leaves "lock enabled" without a verifier, a state the user cannot
    // get out of.
    _batchTimer?.cancel();
    if (!await _flushPending()) {
      // The verifier stays, so the lock can still be opened. Restore the
      // in-memory state as well: leaving the switch off while the stored flag
      // still says enabled would disable auto-lock for this whole session.
      _privacy = previousPrivacy;
      _pendingWrites.remove('pin_lock_enabled');
      _pendingWrites.remove('biometric_lock_enabled');
      notifyListeners();
      throw StateError(
        'The app lock could not be disabled because the settings were not saved.',
      );
    }
    await _secureStore.delete(_pinHashStoreKey);
  }

  Future<void> setLockTimeoutMinutes(int minutes) async {
    _privacy = _privacy.copyWith(lockTimeoutMinutes: minutes);
    notifyListeners();
    _set('lock_timeout_minutes', minutes);
  }

  Future<void> setSecureScreen(bool value) async {
    _privacy = _privacy.copyWith(secureScreen: value);
    notifyListeners();
    _set('secure_screen', value);
  }

  // ──── Export / Import ───────────────────────────────────────────────────────

  // ──── Reset ─────────────────────────────────────────────────────────────────

  Future<void> flush() async {
    _batchTimer?.cancel();
    while (_pendingWrites.isNotEmpty) {
      if (!await _flushPending()) {
        throw StateError('Some settings could not be persisted.');
      }
    }
    AppLogger().info(
      'Settings flushed',
      category: LogCategory.provider,
      zone: LogZone.settings,
    );
  }

  Future<void> resetToDefaults() async {
    AppLogger().info(
      'Settings reset to defaults',
      category: LogCategory.provider,
      zone: LogZone.settings,
    );
    _batchTimer?.cancel();
    // Drain a write that already started before removing the keys. Otherwise
    // that older snapshot can land after removeAll and restore a setting the
    // user just reset.
    await _flushQueue;
    _pendingWrites.clear();

    final deviceTimezone = await detectDeviceTimezone();
    // Remove the flag that enables the lock before deleting its verifier.
    // If the settings write fails, the verifier is still there and the app
    // remains openable; the opposite order can leave "lock enabled" without a
    // PIN and fail closed on the next launch.
    await _settings.removeAll(_settingsKeys);
    await _secureStore.delete(_pinHashStoreKey);
    AppControlService.resetToAllowAll();

    _appearance = AppearanceSettings();
    _notifications = NotificationSettings(
      timezone: resolveTimezonePreference(null, deviceTimezone),
    );
    _preferences = GeneralPreferences();
    _privacy = PrivacySettings();
    _pinFailedAttempts = 0;
    _pinBlockedUntil = null;
    _pinSessionRemaining = Duration.zero;
    _lastSeenClockMs = 0;
    _forwardClockJump = Duration.zero;
    _layout = LayoutPreferences();
    _format = FormatPreferences();
    _behavior = BehaviorPreferences();
    _dataSources = const DataSourceConfig();
    _notificationContent = NotificationContentSettings.localized();
    _officialNotificationsCache = '';
    _officialSeenIds = {};
    _officialDeliveredIds = {};
    _officialNotifiedIds = {};
    _recentSearches = const [];

    BrainTheme.updateAccentColor(_appearance.accentColor);
    BrainTheme.updateCompactMode(_appearance.compactMode);
    BrainTheme.updateReduceMotion(_appearance.reduceMotion);
    BrainTheme.updateCornerRadius(_appearance.cornerRadius);
    BrainTheme.updateAnimationSpeed(_appearance.animationSpeed);
    BrainTheme.updateOledBlack(_appearance.oledBlack);
    BrainTheme.updateReduceTransparency(_appearance.reduceTransparency);
    BrainTheme.tryUseDynamicColor(false);
    BrainTheme.updateFontFamily(_appearance.fontFamily);
    _syncFormatPrefs();
    _syncDataSources();
    _syncNotificationService();

    notifyListeners();
  }

  @override
  void dispose() {
    // `ChangeNotifier.dispose` is synchronous: an `async` override returns
    // before `super.dispose()` runs, so a listener could be notified on a
    // notifier that is already being torn down. The pending write is started
    // here and finishes on its own; it does not notify.
    _batchTimer?.cancel();
    if (_isObservingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _isObservingLifecycle = false;
    }
    AppLogger().info(
      'SettingsProvider disposing',
      category: LogCategory.provider,
      zone: LogZone.settings,
    );
    unawaited(_flushPending());
    super.dispose();
  }

  // ──── Internal ──────────────────────────────────────────────────────────────

  /// Last device zone observed, including a write still waiting to be flushed.
  String? get _lastKnownDeviceTimezone =>
      (_pendingWrites['last_device_timezone'] as String?) ??
      _settings.getString('last_device_timezone');

  /// Re-reads the device timezone after the app returns from background.
  ///
  /// Reminders are scheduled as wall-clock times, so a device that changed
  /// zone (travel, manual change) has to reschedule them or they would keep
  /// firing on the old local time. A zone explicitly picked in Settings is
  /// preserved; only installs still following the device are moved.
  Future<void> syncDeviceTimezone() async {
    if (!_isLoaded) return;
    final deviceTimezone = await detectDeviceTimezone();
    if (deviceTimezone == null || deviceTimezone.isEmpty) return;

    final lastDeviceTimezone = _lastKnownDeviceTimezone;
    if (deviceTimezone == _notifications.timezone) {
      if (lastDeviceTimezone != deviceTimezone) {
        _set('last_device_timezone', deviceTimezone);
      }
      return;
    }

    if (_notifications.timezoneFollowsDevice) {
      // Was following the device: move the whole notification pipeline.
      await setTimezone(deviceTimezone, followDevice: true);
      _set('last_device_timezone', deviceTimezone);
      return;
    }

    // Explicit user choice: remember where the device went, keep the zone.
    if (lastDeviceTimezone != deviceTimezone) {
      _set('last_device_timezone', deviceTimezone);
    }
  }

  void _syncDataSources() => DataSources.apply(_dataSources);

  void _syncNotificationService() {
    NotificationService.configure(
      notificationsEnabled: _notifications.enabled,
      remind24h: _notifications.remind24h,
      remind1h: _notifications.remind1h,
      defaultReminderMinutes: _notifications.defaultReminderMinutes,
      quietHoursEnabled: _notifications.quietHoursEnabled,
      quietStartHour: _notifications.quietStartHour,
      quietStartMinute: _notifications.quietStartMinute,
      quietEndHour: _notifications.quietEndHour,
      quietEndMinute: _notifications.quietEndMinute,
      timezone: _notifications.timezone,
      dailyNotificationEnabled: _notifications.dailyNotificationEnabled,
      portableBackupReminderEnabled:
          _notifications.portableBackupReminderEnabled,
      dailyNotificationHour: _notifications.dailyNotificationHour,
      dailyNotificationMinute: _notifications.dailyNotificationMinute,
      notifyOnOverdue: _notifications.notifyOnOverdue,
      appIconBadge: _notifications.appIconBadge,
      groupNotifications: _notifications.groupNotifications,
      content: _notificationContent,
    );
    onNotificationSettingsChanged?.call();
  }

  static ThemeMode _themeModeFromString(String value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  static String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static double _clampDouble(double value, double min, double max) {
    if (value.isNaN || value.isInfinite) return min;
    return value.clamp(min, max);
  }

  static int _clampInt(int value, int min, int max) {
    return value.clamp(min, max);
  }
}
