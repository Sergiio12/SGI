// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/daily_planner_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/diary_provider.dart';
import 'providers/event_type_configs_provider.dart';
import 'providers/events_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/books_provider.dart';
import 'providers/goals_provider.dart';
import 'providers/gym_provider.dart';
import 'providers/holiday_provider.dart';
import 'providers/media_provider.dart';
import 'providers/game_provider.dart';
import 'providers/medications_provider.dart';
import 'providers/notes_provider.dart';
import 'providers/parking_provider.dart';
import 'providers/projects_provider.dart';
import 'providers/search_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/tags_provider.dart';
import 'providers/tasks_provider.dart';
import 'providers/trash_provider.dart';
import 'providers/trips_provider.dart';
import 'services/interfaces/storage_service_interface.dart';
import 'services/lock_service.dart';
import 'services/notification_service.dart';
import 'services/security/secure_screen_service.dart';
import 'services/security/secure_value_store.dart';
import 'services/storage/file_storage_service.dart';
import 'services/storage/settings_storage.dart';
import 'utils/global_settings.dart';
import 'utils/haptic_helper.dart';
import 'utils/logging.dart';
import 'utils/notification_service_v2.dart';

class AppBootstrap {
  /// Builds the rooted widget tree of the app.
  ///
  /// [injectedStorage] lets a test point the whole application at a storage
  /// service backed by a temporary directory, and [secureStore] at an
  /// in-memory verifier store, instead of the real device data.
  static Future<Widget> build({
    FileStorageService? injectedStorage,
    SecureValueStore? secureStore,
  }) async {
    final log = AppLogger();
    log.info(
      'AppBootstrap: starting provider initialization',
      category: LogCategory.lifecycle,
    );

    final stopwatch = Stopwatch()..start();
    final storageService = injectedStorage ?? FileStorageService();
    await storageService.init();
    log.info(
      'AppBootstrap: storageService initialized (${stopwatch.elapsedMilliseconds}ms)',
      category: LogCategory.lifecycle,
    );

    final settingsStorage = SettingsStorage(storageService.engine);
    final settingsProvider = SettingsProvider(
      storage: settingsStorage,
      secureStore: secureStore,
    );
    // No lock is enabled on most installations: do not touch the platform
    // secure store before the first frame, where a damaged Keystore entry
    // used to leave the app on the splash screen forever.
    await settingsProvider.load(verifySecureStore: false);
    // This runs before `runApp`, so the very first Flutter frame is already
    // covered by FLAG_SECURE when the user enabled it. The call is best effort
    // on platforms without the native bridge.
    await SecureScreenService.apply(settingsProvider.secureScreen);
    setHapticSettings(settingsProvider);
    setGlobalSettings(settingsProvider);
    log.info(
      'AppBootstrap: settings loaded (${stopwatch.elapsedMilliseconds}ms)',
      category: LogCategory.lifecycle,
    );
    final lockService = LockService();

    final tasksProvider = TasksProvider(storage: storageService);
    log.info(
      'AppBootstrap: tasksProvider created',
      category: LogCategory.lifecycle,
    );

    late final NotesProvider notesProvider;
    late final DiaryProvider diaryProvider;
    late final ParkingProvider parkingProvider;
    Set<String>? liveAttachmentPaths() {
      if (!notesProvider.isLoaded ||
          !diaryProvider.isLoaded ||
          !parkingProvider.isLoaded ||
          storageService.unreadableDocumentIds.isNotEmpty) {
        return null;
      }
      return <String>{
        ...notesProvider.notes
            .expand((note) => note.attachments)
            .map((attachment) => attachment.path),
        ...diaryProvider.entries.expand((entry) => entry.imagePaths),
        for (final record in parkingProvider.records)
          if (record.photoUrl != null && record.photoUrl!.startsWith('secure:'))
            record.photoUrl!,
      };
    }

    parkingProvider = ParkingProvider(
      storage: storageService,
      referencedAttachmentPaths: liveAttachmentPaths,
    );
    notesProvider = NotesProvider(
      storage: storageService,
      referencedAttachmentPaths: liveAttachmentPaths,
    );
    final projectsProvider = ProjectsProvider(
      storage: storageService,
      tasksProvider: tasksProvider,
      notesProvider: notesProvider,
    );
    final tagsProvider = TagsProvider(
      storage: storageService,
      seedSettings: settingsStorage,
    );
    final goalsProvider = GoalsProvider(storage: storageService);
    diaryProvider = DiaryProvider(
      storage: storageService,
      referencedAttachmentPaths: liveAttachmentPaths,
    );
    final trashProvider = TrashProvider(
      storage: storageService,
      forwardClockJump: () => settingsProvider.consumeForwardClockJump(),
      referencedAttachmentPaths: liveAttachmentPaths,
    );
    trashProvider.register();
    log.info(
      'AppBootstrap: core providers created (${stopwatch.elapsedMilliseconds}ms)',
      category: LogCategory.lifecycle,
    );

    final eventsProvider = EventsProvider(storage: storageService);
    final eventTypeConfigsProvider = EventTypeConfigsProvider(
      storage: storageService,
    );
    await eventTypeConfigsProvider.loadConfigs();
    eventsProvider.configsProvider = eventTypeConfigsProvider;
    eventTypeConfigsProvider.onConfigsChanged = () =>
        eventsProvider.rescheduleAllEventReminders();
    settingsProvider.onNotificationSettingsChanged = () {
      if (!tasksProvider.isLoaded || !eventsProvider.isLoaded) return;
      NotificationService.rescheduleAll(tasksProvider.tasks);
      NotificationService.scheduleDailySummary(tasksProvider.tasks);
      NotificationService.rescheduleAllEvents(
        eventsProvider.activeEvents,
        eventTypeConfigsProvider.getConfigForEventType,
      );
      NotificationService.schedulePortableBackupReminder(
        lastExportedAt: settingsProvider.lastPortableBackupAt,
      );
    };
    log.info(
      'AppBootstrap: event providers created (${stopwatch.elapsedMilliseconds}ms)',
      category: LogCategory.lifecycle,
    );

    final financeProvider = FinanceProvider(
      storage: storageService,
      // A recoverable internal backup is created before the versioned
      // categoryId migration writes anything. If it fails, the provider keeps
      // legacy documents untouched.
      beforeCategoryMigration: () =>
          storageService.backupManager.createInternalBackup(),
    );
    final tripsProvider = TripsProvider(storage: storageService);
    final mediaProvider = MediaProvider(storage: storageService);
    final gamesProvider = GameProvider(storage: storageService);
    final booksProvider = BooksProvider(storage: storageService);
    final medicationsProvider = MedicationsProvider(storage: storageService);
    final gymProvider = GymProvider(storage: storageService);
    final holidayProvider = HolidayProvider();
    tasksProvider.onPermanentlyDeleted = (taskId) async {
      await notesProvider.clearTaskLink(taskId);
      await projectsProvider.clearTaskLink(taskId);
      await diaryProvider.clearLinkedItem('task', taskId);
    };
    tasksProvider.onTaskLinkedToProject = (projectId, taskId) =>
        projectsProvider.syncItemLink(projectId: projectId, taskId: taskId);
    projectsProvider.onPermanentlyDeleted = (projectId) async {
      await goalsProvider.clearProjectLink(projectId);
      await diaryProvider.clearLinkedItem('project', projectId);
    };
    notesProvider.onPermanentlyDeleted = (noteId) async {
      await projectsProvider.clearNoteLink(noteId);
      await tasksProvider.clearNoteLink(noteId);
      await diaryProvider.clearLinkedItem('note', noteId);
    };
    goalsProvider.onPermanentlyDeleted = (goalId) async {
      await projectsProvider.clearGoalLink(goalId);
      await tasksProvider.clearGoalLink(goalId);
      await notesProvider.clearGoalLink(goalId);
      await diaryProvider.clearLinkedItem('goal', goalId);
    };
    tagsProvider.onPermanentlyDeleted = (tagId) async {
      await notesProvider.clearTag(tagId);
      await tasksProvider.clearTag(tagId);
      await projectsProvider.clearTag(tagId);
      await goalsProvider.clearTag(tagId);
    };
    trashProvider.onPermanentDelete = (type, id) async {
      final deleted = switch (type) {
        TrashItemType.task => await tasksProvider.permanentDeleteTask(id),
        TrashItemType.project => await projectsProvider.permanentDeleteProject(
          id,
        ),
        TrashItemType.note => await notesProvider.permanentDeleteNote(id),
        TrashItemType.goal => await goalsProvider.permanentDeleteGoal(id),
        TrashItemType.finance =>
          await financeProvider.permanentDeleteTransaction(id),
        TrashItemType.book => await booksProvider.permanentDeleteItem(id),
        TrashItemType.media => await mediaProvider.permanentDeleteItem(id),
        TrashItemType.game => await gamesProvider.permanentDeleteItem(id),
        TrashItemType.diary => await diaryProvider.permanentDeleteEntry(id),
      };
      if (!deleted) {
        throw StateError('Could not permanently delete expired $type $id.');
      }
    };
    log.info(
      'AppBootstrap: remaining providers created (${stopwatch.elapsedMilliseconds}ms)',
      category: LogCategory.lifecycle,
    );

    final dailyPlannerProvider = DailyPlannerProvider(
      tasksProvider: tasksProvider,
      storage: storageService,
    );
    await dailyPlannerProvider.load();

    log.info(
      'AppBootstrap: all providers ready (${stopwatch.elapsedMilliseconds}ms)',
      category: LogCategory.lifecycle,
    );
    stopwatch.stop();

    return MultiProvider(
      providers: [
        Provider<IStorageService>.value(value: storageService),
        ChangeNotifierProvider(create: (_) => settingsProvider),
        ChangeNotifierProvider(create: (_) => lockService),
        // `create` makes the root provider dispose the instance, which
        // cancels the midnight timer and the save debouncer when the app tree
        // goes away (also in widget tests).
        ChangeNotifierProvider(create: (_) => tasksProvider),
        ChangeNotifierProvider(create: (_) => projectsProvider),
        ChangeNotifierProvider(create: (_) => notesProvider),
        ChangeNotifierProvider(create: (_) => tagsProvider),
        ChangeNotifierProvider(create: (_) => goalsProvider),
        ChangeNotifierProvider(create: (_) => trashProvider),
        ChangeNotifierProvider(
          create: (_) {
            final controller = NotificationController();
            setGlobalNotificationController(controller);
            return controller;
          },
        ),
        ChangeNotifierProvider(create: (_) => SearchProvider()),
        ChangeNotifierProvider<DashboardProvider>(
          create: (context) => DashboardProvider(
            tasksProvider: context.read<TasksProvider>(),
            projectsProvider: context.read<ProjectsProvider>(),
            notesProvider: context.read<NotesProvider>(),
            goalsProvider: context.read<GoalsProvider>(),
          ),
        ),
        ChangeNotifierProvider(create: (_) => dailyPlannerProvider),
        ChangeNotifierProvider(create: (_) => diaryProvider),
        ChangeNotifierProvider(create: (_) => eventsProvider),
        ChangeNotifierProvider(create: (_) => eventTypeConfigsProvider),
        ChangeNotifierProvider(create: (_) => financeProvider),
        ChangeNotifierProvider(create: (_) => tripsProvider),
        ChangeNotifierProvider(create: (_) => parkingProvider),
        ChangeNotifierProvider(create: (_) => mediaProvider),
        ChangeNotifierProvider(create: (_) => gamesProvider),
        ChangeNotifierProvider(create: (_) => booksProvider),
        ChangeNotifierProvider(create: (_) => medicationsProvider),
        ChangeNotifierProvider(create: (_) => gymProvider),
        ChangeNotifierProvider(create: (_) => holidayProvider),
      ],
      child: const SecondBrainApp(),
    );
  }
}
