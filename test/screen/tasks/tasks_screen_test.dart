// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/core/floating_ui_state.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/daily_planner_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/services/app_permissions.dart';
import 'package:second_brain/screen/tasks/tasks_filter_sheet.dart';
import 'package:second_brain/screen/tasks/tasks_screen.dart';
import 'package:second_brain/widgets/collection_header_visibility.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  test('a custom date range includes both ends and skips missing dates', () {
    final range = DateTimeRange(
      start: DateTime(2026, 1, 10),
      end: DateTime(2026, 1, 20),
    );
    expect(matchesDateRange(DateTime(2026, 1, 9, 23), range), isFalse);
    expect(matchesDateRange(DateTime(2026, 1, 10, 23), range), isTrue);
    expect(matchesDateRange(DateTime(2026, 1, 20, 23), range), isTrue);
    expect(matchesDateRange(DateTime(2026, 1, 21), range), isFalse);
    expect(matchesDateRange(null, range), isFalse);
    expect(matchesDateRange(DateTime(2026, 1, 15), null), isTrue);
  });

  testWidgets('a deleted task disappears from the agenda', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final storage = MockStorageService();
    final task = Task(
      id: 'task-1',
      title: 'Delete from agenda',
      dueDate: DateTime(now.year, now.month, now.day, 9),
      createdAt: now,
      updatedAt: now,
    );
    await storage.saveTasks([task]);

    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');
    await settings.setScreenDefault('tasks_view', 'agenda');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Delete from agenda'), findsOneWidget);
    expect(find.byKey(const ValueKey('tasks-agenda')), findsOneWidget);

    await tasks.deleteTask(task.id);
    await tester.pumpAndSettle();

    expect(find.text('Delete from agenda'), findsNothing);
    expect(find.byKey(const ValueKey('agenda-task-task-1')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    settings.dispose();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
  });

  testWidgets('task cards do not show a completion control', (tester) async {
    final storage = MockStorageService();
    final task = Task(
      id: 'task-1',
      title: 'Finish from the list',
      createdAt: DateTime(2026, 10, 6),
      updatedAt: DateTime(2026, 10, 6),
    );
    await storage.saveTasks([task]);

    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Finish from the list'), findsWidgets);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNothing);
    expect(tasks.getTaskById(task.id)?.status, TaskStatus.pending);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    settings.dispose();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
  });

  testWidgets('dragging a task onto the My Day target plans it', (
    tester,
  ) async {
    final storage = MockStorageService();
    final task = Task(
      id: 'task-1',
      title: 'Plan this task',
      createdAt: DateTime(2026, 10, 6),
      updatedAt: DateTime(2026, 10, 6),
    );
    await storage.saveTasks([task]);

    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dragHandle = find.byIcon(Icons.drag_indicator_rounded);
    final list = find.byKey(const ValueKey('tasks-list'));
    expect(dragHandle, findsOneWidget);
    expect(list, findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(dragHandle));
    await gesture.moveTo(tester.getCenter(list));
    await tester.pump();
    expect(find.text('Drop to add to My Day'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    await planner.flush();

    expect(planner.isTaskPlanned(task.id), isTrue);
    final storedPlans = await storage.loadDailyPlans();
    final dateKey =
        '${planner.selectedDate.year}-${planner.selectedDate.month.toString().padLeft(2, '0')}-${planner.selectedDate.day.toString().padLeft(2, '0')}';
    expect(storedPlans[dateKey], contains(task.id));

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
  });

  testWidgets('selection bar exposes bulk PDF export on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final task = Task(
      id: 'task-1',
      title: 'Plan this task',
      createdAt: DateTime(2026, 10, 6),
      updatedAt: DateTime(2026, 10, 6),
    );
    await storage.saveTasks([task]);

    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Plan this task').first);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.picture_as_pdf_outlined), findsWidgets);
    expect(find.text('Share PDF'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
  });

  testWidgets('agenda fits a phone-sized screen', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    collectionHeaderCollapsed.value = false;
    addTearDown(() => collectionHeaderCollapsed.value = false);

    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'task-1',
        title: 'Phone-sized task',
        dueDate: DateTime(now.year, now.month, now.day, 9),
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tasks-agenda')), findsOneWidget);
    expect(find.text('Phone-sized task'), findsOneWidget);
    expect(find.text('All day'), findsNothing);
    expect(tester.takeException(), isNull);

    // Collapsing hides search and the view selector but never the app bar.
    await tester.tap(find.byTooltip('Hide header'));
    await tester.pumpAndSettle();
    expect(find.text('Search tasks...'), findsNothing);
    expect(find.text('Agenda'), findsNothing);
    expect(find.byKey(const ValueKey('tasks-agenda')), findsOneWidget);
    expect(find.byTooltip('Show header'), findsOneWidget);

    await tester.tap(find.byTooltip('Show header'));
    await tester.pumpAndSettle();
    expect(find.text('Search tasks...'), findsOneWidget);
    expect(find.text('Agenda'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
    settings.dispose();
  });

  testWidgets('collapsing the search header reflows the task list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    collectionHeaderCollapsed.value = false;
    addTearDown(() => collectionHeaderCollapsed.value = false);

    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'task-1',
        title: 'Header reflow task',
        dueDate: DateTime.now(),
        createdAt: DateTime(2026, 10, 6),
        updatedAt: DateTime(2026, 10, 6),
      ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final expandedTop = tester.getTopLeft(find.text('Header reflow task')).dy;
    expect(find.text('Search tasks...'), findsOneWidget);

    await tester.tap(find.byTooltip('Hide header'));
    await tester.pumpAndSettle();

    final collapsedTop = tester.getTopLeft(find.text('Header reflow task')).dy;
    expect(find.text('Search tasks...'), findsNothing);
    expect(collapsedTop, lessThan(expandedTop));
    expect(
      tester.getBottomLeft(find.byTooltip('Show header')).dy,
      lessThanOrEqualTo(collapsedTop),
    );

    await tester.tap(find.byTooltip('Show header'));
    await tester.pumpAndSettle();

    expect(find.text('Search tasks...'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Header reflow task')).dy,
      greaterThan(collapsedTop),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
    settings.dispose();
  });

  testWidgets('the selection bar hides the fixed permission warning', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    collectionHeaderCollapsed.value = false;
    addTearDown(() {
      collectionHeaderCollapsed.value = false;
      AppPermissions.status.value = AppPermissionStatus.ready;
      FloatingUiState.resetForTest();
    });

    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'task-1',
        title: 'Warning and selection',
        createdAt: DateTime(2026, 10, 6),
        updatedAt: DateTime(2026, 10, 6),
      ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    AppPermissions.status.value = const AppPermissionStatus(
      notifications: false,
      exactAlarms: true,
      location: true,
    );
    await tester.pumpAndSettle();
    expect(find.text('Permissions needed'), findsOneWidget);

    await tester.longPress(find.text('Warning and selection').first);
    await tester.pumpAndSettle();
    expect(FloatingUiState.active.value, isTrue);
    expect(find.text('Permissions needed'), findsNothing);

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    expect(FloatingUiState.active.value, isFalse);
    expect(find.text('Permissions needed'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
    settings.dispose();
  });

  testWidgets('tapping a task opens its information popup', (tester) async {
    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'task-1',
        title: 'Prepare report',
        description: 'Review the quarterly numbers',
        dueDate: DateTime(now.year, now.month, now.day, 16, 30),
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Prepare report'));
    await tester.pumpAndSettle();

    expect(find.text('Review the quarterly numbers'), findsWidgets);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
    settings.dispose();
  });

  testWidgets('task filters apply and clear from the filter sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'favorite',
        title: 'Favorite task',
        isFavorite: true,
        createdAt: now,
        updatedAt: now,
      ),
      Task(
        id: 'completed',
        title: 'Completed task',
        status: TaskStatus.completed,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final planner = DailyPlannerProvider(
      tasksProvider: tasks,
      storage: storage,
    );
    await planner.load();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.setScreenDefault('tasks_view', 'list');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites only'));
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Favorite task'), findsOneWidget);
    expect(find.text('Completed task'), findsNothing);

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();

    expect(find.text('Favorite task'), findsOneWidget);
    expect(find.text('Completed task'), findsOneWidget);

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed').last);
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Favorite task'), findsNothing);
    expect(find.text('Completed task'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
    settings.dispose();
  });
}
