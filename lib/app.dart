// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'config/lock_gate.dart';
import 'config/design/app_colors.dart';
import 'config/design/typography.dart';
import 'config/theme.dart';
import 'config/routes.dart';
import 'core/error_boundary.dart';
import 'core/floating_ui_state.dart';
import 'core/global_exception_manager.dart';
import 'core/log_interceptor.dart';
import 'core/navigation.dart';
import 'utils/logging.dart';
import 'l10n/app_localizations.dart';
import 'providers/daily_planner_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/tags_provider.dart';
import 'providers/tasks_provider.dart';
import 'services/interfaces/storage_service_interface.dart';
import 'services/storage/file_storage_service.dart';
import 'providers/provider_flush.dart';
import 'screen/lock/lock_screen.dart';
import 'services/lock_service.dart';
import 'services/media/image_cache_manager.dart';
import 'services/notification_service.dart';
import 'services/security/secure_screen_service.dart';
import 'utils/notification_service_v2.dart';
import 'widgets/app_control_gate.dart';
import 'widgets/update_policy_gate.dart';

/// Solid surface shown instead of the app while it is in the background and
/// `hideInMultitasking` is on. Without it the switch in Ajustes > Privacidad
/// saved a flag that nothing read, and the OS snapshot kept the content.
class _MultitaskingCover extends StatelessWidget {
  const _MultitaskingCover();

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return ColoredBox(
      color: colors.scaffoldBackground,
      child: Center(
        child: Icon(
          Icons.psychology_rounded,
          size: 64,
          color: colors.textTertiary,
        ),
      ),
    );
  }
}

class SecondBrainApp extends StatefulWidget {
  const SecondBrainApp({super.key});

  @override
  State<SecondBrainApp> createState() => _SecondBrainAppState();
}

class _SecondBrainAppState extends State<SecondBrainApp>
    with WidgetsBindingObserver {
  /// True while the app is not in the foreground and the user asked for the
  /// content to be hidden. The OS takes the app-switcher snapshot while the
  /// app is `inactive`, before it is `paused`, so the cover has to be up by
  /// then or the snapshot already contains the content.
  bool _obscured = false;
  Future<void>? _flushFuture;
  bool _flushRequested = false;
  bool? _exactAlarmsGranted;
  Timer? _dailyBackupTimer;
  late final SettingsProvider _settings;
  late final FloatingUiRouteObserver _floatingUiRouteObserver;

  @override
  void initState() {
    super.initState();
    GlobalExceptionManager.instance.install();
    WidgetsBinding.instance.addObserver(this);
    FloatingUiState.clear();
    _settings = context.read<SettingsProvider>()
      ..addListener(_applySecureScreen);
    _floatingUiRouteObserver = FloatingUiRouteObserver();
    _applySecureScreen();
    unawaited(SgiImageCache.enforceBudget());
    unawaited(_refreshExactAlarms());
    _scheduleDailyBackup();
  }

  @override
  void dispose() {
    _dailyBackupTimer?.cancel();
    _settings.removeListener(_applySecureScreen);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _applySecureScreen() {
    unawaited(SecureScreenService.apply(_settings.secureScreen));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    LogInterceptor.lifecycle('AppLifecycleState.${state.name}');
    final obscured = state != AppLifecycleState.resumed;
    if (obscured != _obscured && mounted) {
      setState(() => _obscured = obscured);
    }
    if (state == AppLifecycleState.resumed) {
      // The Android window may be new even when the Dart isolate survived.
      unawaited(SecureScreenService.apply(_settings.secureScreen, force: true));
      context.read<TasksProvider>().refreshDayIfNeeded();
      context.read<DailyPlannerProvider>().refreshDayIfNeeded();
      unawaited(context.read<FinanceProvider>().refreshRecurring());
      unawaited(_refreshExactAlarms());
      unawaited(_flushAllProviders());
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_flushAllProviders());
    }
  }

  /// Reschedules pending reminders when exact-alarm access appears, which can
  /// happen while the app is in the background. Without this, alarms that were
  /// already queued keep the inexact mode until their task changes.
  Future<void> _refreshExactAlarms() async {
    final granted = await NotificationService.canScheduleExactAlarms();
    if (!mounted) return;
    final wasGranted = _exactAlarmsGranted;
    _exactAlarmsGranted = granted;
    if (granted && wasGranted != true) {
      context.read<SettingsProvider>().rescheduleNotifications();
    }
  }

  Future<void> _flushAllProviders() {
    final inFlight = _flushFuture;
    if (inFlight != null) {
      // A pause can arrive while the previous flush (including the daily
      // backup) is still running. Run again after it instead of dropping the
      // newest debounced changes.
      _flushRequested = true;
      return inFlight;
    }

    late final Future<void> future;
    future = _flushAllProvidersInternal().whenComplete(() {
      if (!identical(_flushFuture, future)) return;
      _flushFuture = null;
      if (_flushRequested) {
        _flushRequested = false;
        unawaited(_flushAllProviders());
      }
    });
    _flushFuture = future;
    return future;
  }

  Future<void> _flushAllProvidersInternal() async {
    try {
      final tags = context.read<TagsProvider>();
      await flushAllProviders(context);
      await tags.flushPendingCleanup();
      AppLogger().info(
        'All providers flushed',
        category: LogCategory.lifecycle,
      );
    } catch (e, s) {
      AppLogger().error(
        'Flush providers failed',
        category: LogCategory.lifecycle,
        error: e,
        stack: s,
      );
    }
    // A failed flush must not cost the day's recovery point: documents are
    // written atomically and the index self-heals, so try the backup anyway.
    await _attemptDailyBackup();
  }

  /// Creates the daily recovery point after the caller flushed providers.
  /// `BackupManager` still skips the write when today's file already exists.
  Future<void> _attemptDailyBackup() async {
    if (!mounted) return;
    final storage = context.read<IStorageService>();
    if (storage is! FileStorageService) return;
    await storage.createDailyInternalBackup();
  }

  void _scheduleDailyBackup() {
    _dailyBackupTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _dailyBackupTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        unawaited(_flushAllProviders());
        _scheduleDailyBackup();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsProvider, ThemeMode>(
      (s) => s.themeMode,
    );
    final accentColor = context.select<SettingsProvider, Color>(
      (s) => s.accentColor,
    );
    final useDynamicColor = context.select<SettingsProvider, bool>(
      (s) => s.useDynamicColor,
    );
    final fontScale = context.select<SettingsProvider, double>(
      (s) => s.fontScale,
    );
    final compactMode = context.select<SettingsProvider, bool>(
      (s) => s.compactMode,
    );
    final reduceMotion = context.select<SettingsProvider, bool>(
      (s) => s.reduceMotion,
    );
    final locale = context.select<SettingsProvider, Locale>((s) => s.locale);
    // The rest of the appearance reaches the theme through static fields on
    // BrainTheme/BrainTypography. Their setters invalidate the theme cache, but
    // a cached value is only re-read when this widget rebuilds, and
    // `context.select` rebuilds on the values it names: changing the corner
    // radius, the animation speed, OLED black, reduced transparency or the font
    // used to leave MaterialApp holding the previous ThemeData until something
    // else happened to rebuild it (a theme toggle, a rotation). Reading them
    // here and applying them below makes that dependency explicit.
    final cornerRadius = context.select<SettingsProvider, double>(
      (s) => s.cornerRadius,
    );
    final animationSpeed = context.select<SettingsProvider, double>(
      (s) => s.animationSpeed,
    );
    final oledBlack = context.select<SettingsProvider, bool>(
      (s) => s.oledBlack,
    );
    final reduceTransparency = context.select<SettingsProvider, bool>(
      (s) => s.reduceTransparency,
    );
    final fontFamily = context.select<SettingsProvider, String>(
      (s) => s.fontFamily,
    );
    // Providers/services build user facing messages without a BuildContext.
    Intl.defaultLocale = locale.languageCode;
    final brightness = themeMode == ThemeMode.light
        ? Brightness.light
        : themeMode == ThemeMode.system
        ? WidgetsBinding.instance.platformDispatcher.platformBrightness
        : Brightness.dark;
    BrainTheme.updateBrightness(brightness);
    BrainTheme.updateAccentColor(accentColor);
    BrainTheme.updateCompactMode(compactMode);
    BrainTheme.updateReduceMotion(reduceMotion);
    BrainTheme.updateCornerRadius(cornerRadius);
    BrainTheme.updateAnimationSpeed(animationSpeed);
    BrainTheme.updateOledBlack(oledBlack);
    BrainTheme.updateReduceTransparency(reduceTransparency);
    BrainTheme.updateFontFamily(fontFamily);
    BrainTheme.tryUseDynamicColor(useDynamicColor);

    return LockGate(
      child: MaterialApp(
        // Keep the Navigator mounted while theme preferences change. A key tied
        // to themeMode recreated the entire route stack on every theme toggle.
        navigatorKey: appNavigatorKey,
        navigatorObservers: [appRouteObserver, _floatingUiRouteObserver],
        title: 'SGI',
        debugShowCheckedModeBanner: false,
        theme: BrainTheme.lightTheme,
        darkTheme: BrainTheme.darkTheme,
        themeMode: themeMode,
        initialRoute: AppRoutes.loading,
        routes: AppRoutes.routes,
        onGenerateRoute: AppRoutes.onGenerateRoute,
        localizationsDelegates: [
          ...AppLocalizations.localizationsDelegates,
          FlutterQuillLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          // The in-app preference is combined with the platform text scale so
          // the OS accessibility setting is honoured instead of ignored, while
          // staying inside a range the layouts are known to tolerate.
          final preferredScale = BrainFontScale.clamp(fontScale);
          final platformScale = mediaQuery.textScaler.scale(1.0);
          final scale = (preferredScale * platformScale).clamp(
            BrainFontScale.min,
            BrainFontScale.maxWithPlatformScale,
          );
          final locked = context.select<LockService, bool>((s) => s.isLocked);
          final hideInMultitasking = context.select<SettingsProvider, bool>(
            (s) => s.secureScreen,
          );
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduceMotion,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: NotificationWrapper(
                    child: ErrorBoundary(
                      child: locked
                          ? LockScreen(
                              onUnlocked: () =>
                                  context.read<LockService>().unlock(),
                            )
                          : AppControlGate(
                              child: UpdatePolicyGate(
                                child: child ?? const SizedBox.shrink(),
                              ),
                            ),
                    ),
                  ),
                ),
                // Covers the whole app (and therefore the snapshot the OS
                // keeps in the app switcher) while it is in the background.
                // It is drawn above the lock screen on purpose: the lock
                // screen still shows the PIN pad, which is content too.
                if (hideInMultitasking && _obscured)
                  const Positioned.fill(child: _MultitaskingCover()),
              ],
            ),
          );
        },
      ),
    );
  }
}
