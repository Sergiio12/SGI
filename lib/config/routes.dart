// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../core/license_catalog.dart';
import '../screen/calendar/calendar_screen.dart';
import '../screen/calendar/event_detail_screen.dart';
import '../screen/data/data_screen.dart';
import '../screen/diary/diary_entry_screen.dart';
import '../features/finance/presentation/finance_screen.dart';

import '../screen/goals/goal_detail_screen.dart';
import '../screen/help/help_screen.dart';
import '../screen/home_screen.dart';
import '../screen/inbox/inbox_screen.dart';
import '../screen/loading/loading_screen.dart';
import '../screen/notes/note_editor_screen.dart';
import '../screen/notes/note_detail_screen.dart';
import '../screen/dashboard/metrics_screens.dart';
import '../screen/projects/project_detail_screen.dart';
import '../screen/stats/module_stats_screens.dart';
import '../screen/stats/stats_screen.dart';
import '../screen/search/search_screen.dart';
import '../screen/settings/about_screen.dart';
import '../screen/settings/accessibility_settings_screen.dart';
import '../screen/settings/legal_document_screen.dart';
import '../screen/settings/license_screen.dart';
import '../screen/settings/licenses_screen.dart';
import '../screen/settings/appearance_screen.dart';
import '../screen/settings/behavior_settings_screen.dart';
import '../screen/settings/data_sources_screen.dart';
import '../screen/settings/notifications_screen.dart';
import '../screen/settings/settings_screen.dart';
import '../screen/settings/permissions_screen.dart';
import '../screen/settings/privacy_screen.dart';
import '../screen/settings/regional_settings_screen.dart';
import '../screen/settings/widgets_screen.dart';
import '../screen/settings/navbar_config_screen.dart';
import '../screen/settings/notification_content_screen.dart';
import '../screen/settings/preferences_screen.dart';
import '../screen/review/weekly_review_screen.dart';
import '../screen/tasks/task_detail_screen.dart';
import '../screen/trips/trip_detail_screen.dart';
import '../screen/trash/trash_screen.dart';
import '../widgets/app_chrome.dart';

class AppRoutes {
  static const String loading = '/';
  static const String home = '/home';
  static const String taskDetail = '/task';
  static const String projectDetail = '/project';
  static const String goalDetail = '/goal';
  static const String eventDetail = '/event';
  static const String noteEditor = '/note';
  static const String noteDetail = '/note-detail';
  static const String search = '/search';
  static const String inbox = '/inbox';
  static const String help = '/help';

  static const String calendar = '/calendar';
  static const String progress = '/progress';
  static const String settings = '/settings';
  static const String trash = '/trash';
  static const String stats = '/stats';
  static const String statsTasks = '/stats/tasks';
  static const String statsProjects = '/stats/projects';
  static const String statsGoals = '/stats/goals';
  static const String statsNotes = '/stats/notes';
  static const String statsFinance = '/stats/finance';
  static const String statsMedia = '/stats/media';
  static const String statsGames = '/stats/games';
  static const String statsBooks = '/stats/books';
  static const String statsTrips = '/stats/trips';
  static const String diaryEntry = '/diary';
  static const String finance = '/finance';
  static const String tripDetail = '/trip';

  // ── Settings sub-routes (normalized) ──────────────────────────────────────
  static const String accessibilitySettings = '/settings/accessibility';
  static const String regionalSettings = '/settings/region';
  static const String appearance = '/settings/appearance';
  static const String weeklyReview = '/review';
  static const String behavior = '/settings/behavior';
  static const String notifications = '/settings/notifications';
  static const String notificationContent = '/settings/notifications/content';
  static const String privacy = '/settings/privacy';
  static const String permissions = '/settings/permissions';
  static const String data = '/settings/data';
  static const String dataSources = '/settings/data-sources';
  static const String widgets = '/settings/widgets';
  static const String about = '/settings/about';
  static const String license = '/settings/license';
  static const String licenses = '/settings/licenses';
  static const String licenseDetail = '/settings/license-detail';
  static const String privacyPolicy = '/settings/legal/privacy';
  static const String legalNotice = '/settings/legal/notice';
  static const String termsOfUse = '/settings/legal/terms';
  static const String preferences = '/settings/preferences';
  static const String navbarConfig = '/settings/navbar';

  // ── Legacy aliases (keep for backward compatibility) ──────────────────────
  static const String _legacyData = '/data';
  static const String _legacyWidgets = '/widgets';

  static Map<String, WidgetBuilder> get routes => {
    loading: (_) => const LoadingScreen(),
    search: (_) => AppChromeShell(child: const SearchScreen()),
    inbox: (_) => AppChromeShell(child: const InboxScreen()),

    // Calendar is the only legacy shell route whose screen has no AppBar of
    // its own; it keeps the shared header.
    calendar: (_) =>
        const AppChromeShell(showHeader: true, child: CalendarScreen()),
    progress: (_) => AppChromeShell(child: const StatsScreen()),
    settings: (_) => AppChromeShell(child: const SettingsScreen()),
    trash: (_) => AppChromeShell(child: const TrashScreen()),
    stats: (_) => AppChromeShell(child: const StatsScreen()),
    statsTasks: (_) => AppChromeShell(child: const TaskMetricsScreen()),
    statsProjects: (_) => AppChromeShell(child: const ProjectMetricsScreen()),
    statsGoals: (_) => AppChromeShell(child: const GoalMetricsScreen()),
    statsNotes: (_) => AppChromeShell(child: const NoteMetricsScreen()),
    statsFinance: (_) => AppChromeShell(child: const FinanceStatsScreen()),
    statsMedia: (_) => AppChromeShell(child: const MediaStatsScreen()),
    statsGames: (_) => AppChromeShell(child: const GamesStatsScreen()),
    statsBooks: (_) => AppChromeShell(child: const BooksStatsScreen()),
    statsTrips: (_) => AppChromeShell(child: const TripsStatsScreen()),
    finance: (_) => AppChromeShell(child: const FinanceScreen()),

    // Legacy alias routes
    _legacyData: (_) => AppChromeShell(child: const DataScreen()),
    _legacyWidgets: (_) => AppChromeShell(child: const WidgetsScreen()),
  };

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    Route<dynamic> page(
      Widget child, {
      bool chrome = true,
      // Pushed screens render their own AppBar; do not stack the module header
      // above them. The shell header is opt-in for legacy headerless screens.
      bool showHeader = false,
    }) => _buildSlideFadeRoute(
      child,
      settings: settings,
      chrome: chrome,
      showHeader: showHeader,
    );
    switch (settings.name) {
      case home:
        return page(const HomeScreen(), chrome: false);
      case taskDetail:
        final taskId = _safeStringArg(settings.arguments) ?? '';
        return page(TaskDetailScreen(taskId: taskId));
      case projectDetail:
        final projectId = _safeStringArg(settings.arguments);
        return page(ProjectDetailScreen(projectId: projectId));
      case goalDetail:
        final goalId = _safeStringArg(settings.arguments);
        return page(GoalDetailScreen(goalId: goalId));
      case eventDetail:
        String? eventId;
        DateTime? prefillDate;
        TimeOfDay? prefillTime;
        TimeOfDay? prefillEndTime;
        String? prefillTitle;
        var prefillAllDay = false;
        final args = settings.arguments;
        if (args is String) {
          eventId = args;
        } else if (args is Map) {
          eventId = args['eventId'] as String?;
          prefillDate = args['prefillDate'] as DateTime?;
          prefillTime = args['prefillTime'] as TimeOfDay?;
          prefillEndTime = args['prefillEndTime'] as TimeOfDay?;
          prefillTitle = args['prefillTitle'] as String?;
          prefillAllDay = args['prefillAllDay'] == true;
        }
        return page(
          EventDetailScreen(
            eventId: eventId,
            prefillDate: prefillDate,
            prefillTime: prefillTime,
            prefillEndTime: prefillEndTime,
            prefillTitle: prefillTitle,
            prefillAllDay: prefillAllDay,
          ),
        );
      case noteEditor:
        String? noteId;
        String? projectId;
        final noteArgs = settings.arguments;
        if (noteArgs is String) {
          noteId = noteArgs;
        } else if (noteArgs is Map) {
          noteId = _safeStringArg(noteArgs['noteId']);
          projectId = _safeStringArg(noteArgs['projectId']);
        }
        return page(
          NoteEditorScreen(noteId: noteId, initialProjectId: projectId),
          showHeader: false,
        );
      case noteDetail:
        final noteId = _safeStringArg(settings.arguments);
        return page(NoteDetailScreen(noteId: noteId));
      case diaryEntry:
        String? entryId;
        DateTime? prefillDate;
        final args = settings.arguments;
        if (args is String) {
          entryId = args;
        } else if (args is Map) {
          entryId = args['entryId'] as String?;
          prefillDate = args['prefillDate'] as DateTime?;
        }
        return page(
          DiaryEntryScreen(entryId: entryId, prefillDate: prefillDate),
        );
      case appearance:
        return page(const AppearanceScreen());
      case weeklyReview:
        return page(const WeeklyReviewScreen());
      case behavior:
        return page(const BehaviorSettingsScreen());
      case accessibilitySettings:
        return page(const AccessibilitySettingsScreen());
      case regionalSettings:
        return page(const RegionalSettingsScreen());
      case notifications:
        return page(const NotificationsScreen());
      case notificationContent:
        return page(const NotificationContentScreen());
      case privacy:
        return page(const PrivacyScreen());
      case permissions:
        return page(const PermissionsScreen());
      case dataSources:
        return page(const DataSourcesScreen());
      case about:
        return page(const AboutScreen());
      case help:
        return page(const HelpScreen());
      case license:
        return page(const LicenseScreen());
      case licenses:
        return page(const LicensesScreen());
      case licenseDetail:
        final component = settings.arguments;
        if (component is LicenseComponent) {
          return page(LicenseDetailScreen(component: component));
        }
        return page(const LicensesScreen());
      case privacyPolicy:
        return page(
          const LegalDocumentScreen(type: LegalDocumentType.privacyPolicy),
        );
      case legalNotice:
        return page(
          const LegalDocumentScreen(type: LegalDocumentType.legalNotice),
        );
      case termsOfUse:
        return page(
          const LegalDocumentScreen(type: LegalDocumentType.termsOfUse),
        );
      case data:
        return page(DataScreen(startRestoreOnOpen: settings.arguments == true));
      case _legacyData:
        return page(const DataScreen());
      case widgets:
      case _legacyWidgets:
        return page(const WidgetsScreen());
      case preferences:
        return page(const PreferencesScreen());
      case navbarConfig:
        return page(const NavbarConfigScreen());
      case tripDetail:
        final tripId = _safeStringArg(settings.arguments);
        return page(TripDetailScreen(tripId: tripId));
      default:
        return page(const HomeScreen(), chrome: false);
    }
  }

  static PageRouteBuilder _buildSlideFadeRoute(
    Widget page, {
    RouteSettings? settings,
    bool chrome = true,
    bool showHeader = false,
  }) {
    final content = chrome
        ? AppChromeShell(showHeader: showHeader, child: page)
        : page;
    return PageRouteBuilder(
      settings: settings ?? const RouteSettings(),
      pageBuilder: (_, __, ___) => content,
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (_, animation, __, child) {
        return SlideTransition(
          position:
              Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                ),
              ),
          child: FadeTransition(
            opacity: Tween<double>(begin: 0.5, end: 1).animate(animation),
            child: child,
          ),
        );
      },
    );
  }

  static String? _safeStringArg(Object? arg) {
    if (arg is String) return arg;
    return null;
  }
}
