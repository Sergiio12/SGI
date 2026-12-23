// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';

import '../../providers/books_provider.dart';
import '../../providers/diary_provider.dart';
import '../../providers/events_provider.dart';
import '../../providers/event_type_configs_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/gym_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/medications_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/parking_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tags_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../providers/trash_provider.dart';
import '../../providers/trips_provider.dart';
import '../home_screen.dart';

import '../../services/interfaces/storage_service_interface.dart';
import '../../services/notification_service.dart';
import '../../services/storage/file_storage_service.dart';

import '../../widgets/loading_animation.dart';
import '../../widgets/loading_glow_orb.dart';
import '../../widgets/loading_progress_footer.dart';

import '../../utils/localization.dart';
import '../../utils/logging.dart';
import '../../providers/provider_flush.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  // =========================================================
  // PROGRESO REAL
  // =========================================================

  double _targetProgress = 0;
  double _displayProgress = 0;

  String _statusText = '';
  String _appVersion = '';
  bool _failed = false;

  late final AnimationController _orbitalController;

  Timer? _progressTimer;

  final List<_InitStep> _steps = [];
  final DateTime _launchTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    unawaited(_loadVersion());

    _orbitalController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initialize());
    });

    _startSmoothProgressAnimation();
  }

  @override
  void dispose() {
    _orbitalController.dispose();
    _progressTimer?.cancel();
    super.dispose();
  }

  // =========================================================
  // ANIMACIÓN SUAVE DE PROGRESO
  // =========================================================

  void _startSmoothProgressAnimation() {
    _progressTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!mounted) return;

      if (_displayProgress == _targetProgress) return;

      setState(() {
        _displayProgress += (_targetProgress - _displayProgress) * 0.12;
      });
    });
  }

  void _updateProgress(double value, String status) {
    _targetProgress = value;

    if (mounted) {
      setState(() {
        _statusText = status;
      });
    }
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _appVersion = 'v${info.version}+${info.buildNumber}');
      }
    } catch (e) {
      logDebug('Could not read app version', e);
    }
  }

  // =========================================================
  // INICIALIZACIÓN
  // =========================================================

  Future<void> _initialize() async {
    final stopwatch = Stopwatch()..start();

    try {
      final tasksProvider = context.read<TasksProvider>();
      final projectsProvider = context.read<ProjectsProvider>();
      final notesProvider = context.read<NotesProvider>();
      final goalsProvider = context.read<GoalsProvider>();

      final l10n = AppLocalizations.of(context);
      // AppBootstrap already initialized storage and the daily planner. Doing
      // it again here scanned every encrypted file and reloaded the index twice.
      _steps.addAll([
        _InitStep(
          progress: 0.28,
          label: l10n.loadingTasks,
          action: () async {
            // HomeScreen does not render until these four lists are loaded, so
            // start them together and wait here instead of flashing a second
            // loading screen after the handover.
            final tasks = _tryLoad('tasks', tasksProvider.loadTasks);
            final projects = _tryLoad(
              'projects',
              projectsProvider.loadProjects,
            );
            final notes = _tryLoad('notes', notesProvider.loadNotes);
            final goals = _tryLoad('goals', goalsProvider.loadGoals);
            await tasks;
            _updateProgress(0.42, l10n.loadingProjects);
            await projects;
            _updateProgress(0.55, l10n.loadingSession);
            await notes;
            await goals;
          },
        ),
      ]);

      for (final step in _steps) {
        _updateProgress(step.progress, step.label);

        try {
          await step.action();
        } catch (e, st) {
          logError('Loading step failed: ${step.label}', e, st);
        }
      }

      // =====================================================
      // CARGA EN BACKGROUND
      // =====================================================

      unawaited(_loadSecondaryData(tasksProvider));

      // =====================================================
      // FINAL
      // =====================================================

      _updateProgress(0.92, l10n.loadingSession);

      // Small visual floor so a fast start does not flash the loading screen.
      final elapsed = stopwatch.elapsedMilliseconds;

      if (elapsed < 800) {
        await Future.delayed(Duration(milliseconds: 800 - elapsed));
      }

      _updateProgress(1.0, l10n.loadingReady);

      await Future.delayed(const Duration(milliseconds: 300));

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const HomeScreen(),
          transitionDuration: const Duration(milliseconds: 600),
          reverseTransitionDuration: const Duration(milliseconds: 400),
          transitionsBuilder: (_, animation, __, child) {
            return Stack(
              children: [
                FadeTransition(
                  opacity: Tween<double>(begin: 1, end: 0).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: const Interval(0, 0.4, curve: Curves.easeOut),
                    ),
                  ),
                  child: const SizedBox(),
                ),
                FadeTransition(
                  opacity: Tween<double>(begin: 0, end: 1).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: const Interval(0.2, 1, curve: Curves.easeOut),
                    ),
                  ),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 1.05, end: 1).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: const Interval(
                          0.2,
                          1,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    ),
                    child: child,
                  ),
                ),
              ],
            );
          },
        ),
      );
    } catch (e) {
      logError(
        'loading_screen.dart - initialization failed',
        e,
        StackTrace.current,
      );
      if (mounted) {
        setState(() => _failed = true);
      }
      _updateProgress(1, currentLocalizations().loadingInitFailed);
    }
  }

  /// Runs the initialization again after a failed attempt.
  void _retry() {
    _steps.clear();
    _displayProgress = 0;
    _targetProgress = 0;
    setState(() => _failed = false);
    unawaited(_initialize());
  }

  Future<void> _loadSecondaryData(TasksProvider tasksProvider) async {
    if (!mounted) return;
    try {
      final settings = context.read<SettingsProvider>();

      // load() no longer queries the platform channel, so resolve the device
      // zone here, before the first schedule: without it a missing stored zone
      // would schedule every reminder in UTC.
      await settings.syncDeviceTimezone();
      if (!mounted) return;

      NotificationService.configure(
        notificationsEnabled: settings.notificationsEnabled,
        remind24h: settings.remind24h,
        remind1h: settings.remind1h,
        defaultReminderMinutes: settings.defaultReminderMinutes,
        quietHoursEnabled: settings.quietHoursEnabled,
        quietStartHour: settings.quietStartHour,
        quietStartMinute: settings.quietStartMinute,
        quietEndHour: settings.quietEndHour,
        quietEndMinute: settings.quietEndMinute,
        timezone: settings.timezone,
        dailyNotificationEnabled: settings.dailyNotificationEnabled,
        portableBackupReminderEnabled:
            settings.portableBackupReminderEnabled,
        dailyNotificationHour: settings.dailyNotificationHour,
        dailyNotificationMinute: settings.dailyNotificationMinute,
        notifyOnOverdue: settings.notifyOnOverdue,
        content: settings.notificationContent,
      );

      await Future.wait([
        _tryLoad('trash', context.read<TrashProvider>().loadTrash),
        _tryLoad('diary', context.read<DiaryProvider>().loadEntries),
        _tryLoad('finance', context.read<FinanceProvider>().loadTransactions),
        _tryLoad('games', context.read<GameProvider>().loadItems),
        _tryLoad('tags', context.read<TagsProvider>().loadTags),
        _tryLoad('events', context.read<EventsProvider>().loadEvents),
        _tryLoad('trips', context.read<TripsProvider>().loadTrips),
        _tryLoad('parking', context.read<ParkingProvider>().loadRecords),
        _tryLoad('media', context.read<MediaProvider>().loadItems),
        _tryLoad('books', context.read<BooksProvider>().loadItems),
        _tryLoad('medications', context.read<MedicationsProvider>().loadItems),
        _tryLoad('gym', context.read<GymProvider>().loadEntries),
      ]);

      await _pruneUnreferencedAttachments();
      if (!mounted) return;
      // Create the daily recovery point only after every collection finished
      // loading and pending writes were flushed, so it captures one consistent
      // store. A failed flush must not cost the recovery point.
      try {
        await flushAllProviders(context);
      } catch (e, st) {
        logError(
          'loading_screen.dart - flush before daily backup failed',
          e,
          st,
        );
      }
      if (!mounted) return;
      final storage = context.read<IStorageService>();
      if (storage is FileStorageService) {
        await storage.createDailyInternalBackup();
      }
      if (!mounted) return;
      final eventsProvider = context.read<EventsProvider>();
      final configsProvider = context.read<EventTypeConfigsProvider>();
      // rescheduleAll starts with cancelAll(). If one collection failed to
      // load, its list is empty and cancelling would delete reminders that are
      // still valid on the device without scheduling replacements.
      if (!tasksProvider.isLoaded || !eventsProvider.isLoaded) {
        logDebug(
          'Skipped notification reschedule because a collection failed to load',
        );
        return;
      }
      await NotificationService.rescheduleAll(tasksProvider.tasks);
      await NotificationService.scheduleDailySummary(tasksProvider.tasks);
      await NotificationService.rescheduleAllEvents(
        eventsProvider.activeEvents,
        configsProvider.getConfigForEventType,
      );
      await NotificationService.schedulePortableBackupReminder(
        lastExportedAt: settings.lastPortableBackupAt,
      );
    } catch (e, st) {
      logError('loading_screen.dart - operation failed', e, st);
    }
  }

  /// Collects orphaned attachment bytes after the media providers have read
  /// their records. Passing the loaded paths avoids decrypting every note,
  /// diary entry and parking record a second time at startup.
  Future<void> _pruneUnreferencedAttachments() async {
    if (!mounted) return;
    final storage = context.read<IStorageService>();
    if (storage is! FileStorageService) return;
    final notes = context.read<NotesProvider>();
    final diary = context.read<DiaryProvider>();
    final parking = context.read<ParkingProvider>();
    if (!notes.isLoaded || !diary.isLoaded || !parking.isLoaded) return;
    final referenced = <String>{
      ...notes.notes
          .expand((note) => note.attachments)
          .map((attachment) => attachment.path),
      ...diary.entries.expand((entry) => entry.imagePaths),
      for (final record in parking.records)
        if (record.photoUrl != null && record.photoUrl!.startsWith('secure:'))
          record.photoUrl!,
    };
    try {
      await storage.pruneUnreferencedAttachments(
        liveReferencedPaths: referenced,
        createdBefore: _launchTime,
      );
    } catch (error, stack) {
      // Maintenance failure is not a startup failure; retry next launch.
      AppLogger().warning(
        'Could not prune unreferenced attachments',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> _tryLoad(String name, Future<void> Function() loader) async {
    try {
      await loader();
    } catch (e, st) {
      logError('load $name failed', e, st);
    }
  }

  // =========================================================
  // UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final colors = context.brainColors;
    return Scaffold(
      backgroundColor: const Color(0xFF09090B),
      body: Stack(
        children: [
          // =================================================
          // BACKGROUND
          // =================================================
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF111827), Color(0xFF09090B)],
                ),
              ),
            ),
          ),

          // Glow superior animado
          Positioned(
            top: -180,
            left: -120,
            child:
                LoadingGlowOrb(
                      size: 320,
                      color: colors.accent.withValues(alpha: 0.16),
                    )
                    .animate(
                      onPlay: (controller) => controller.repeat(reverse: true),
                    )
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.15, 1.15),
                      duration: 8.seconds,
                      curve: Curves.easeInOut,
                    )
                    .fade(
                      begin: 0.7,
                      end: 1.0,
                      duration: 8.seconds,
                      curve: Curves.easeInOut,
                    ),
          ),

          // Glow inferior animado
          Positioned(
            bottom: -220,
            right: -180,
            child:
                LoadingGlowOrb(
                      size: 420,
                      color: colors.blue.withValues(alpha: 0.12),
                    )
                    .animate(
                      onPlay: (controller) => controller.repeat(reverse: true),
                    )
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.12, 1.12),
                      duration: 10.seconds,
                      curve: Curves.easeInOut,
                    )
                    .fade(
                      begin: 0.6,
                      end: 1.0,
                      duration: 10.seconds,
                      curve: Curves.easeInOut,
                    ),
          ),

          // =================================================
          // CONTENIDO
          // =================================================
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
              child: Column(
                children: [
                  // =========================================
                  // HEADER
                  // =========================================
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'SGI${_appVersion.isNotEmpty ? ' $_appVersion' : ''}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  // =========================================
                  // CENTRO
                  // =========================================
                  Expanded(
                    child: LoadingAnimation(
                      controller: _orbitalController,
                      progress: _displayProgress,
                    ),
                  ),

                  // =========================================
                  // FOOTER
                  // =========================================
                  LoadingProgressFooter(
                    progress: _displayProgress,
                    statusText: _statusText,
                  ),

                  // The initialization can fail as a whole (for example when
                  // the storage cannot be opened). Without this the screen
                  // stays on the error text forever.
                  if (_failed) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(AppLocalizations.of(context).loadErrorRetry),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================
// STEP MODEL
// ===========================================================

class _InitStep {
  final double progress;
  final String label;
  final Future<void> Function() action;

  _InitStep({
    required this.progress,
    required this.label,
    required this.action,
  });
}
