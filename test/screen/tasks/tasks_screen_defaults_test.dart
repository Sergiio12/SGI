// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/daily_planner_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/tasks/tasks_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

Task _task(
  String id,
  String title, {
  TaskPriority priority = TaskPriority.medium,
  TaskStatus status = TaskStatus.pending,
  DateTime? dueDate,
}) => Task(
  id: id,
  title: title,
  priority: priority,
  status: status,
  dueDate: dueDate,
  createdAt: DateTime(2026, 10, 6),
  updatedAt: DateTime(2026, 10, 6),
);

void main() {
  late MockStorageService storage;
  late TasksProvider tasks;
  late DailyPlannerProvider planner;
  late ProjectsProvider projects;
  late SettingsProvider settings;

  Future<void> pumpTasks(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<DailyPlannerProvider>.value(value: planner),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TasksScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> buildProviders(List<Task> seeded) async {
    storage = MockStorageService();
    await storage.saveTasks(seeded);
    tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    planner = DailyPlannerProvider(tasksProvider: tasks, storage: storage);
    await planner.load();
    projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
  }

  Future<void> cleanup(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await planner.flush();
    settings.dispose();
    planner.dispose();
    tasks.dispose();
    projects.dispose();
  }

  testWidgets('tasks open in the agenda view by default', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    await buildProviders([
      _task(
        't1',
        'Default agenda task',
        dueDate: DateTime(now.year, now.month, now.day, 9),
      ),
    ]);

    await pumpTasks(tester);

    expect(find.byKey(const ValueKey('tasks-agenda')), findsOneWidget);
    expect(find.text('Default agenda task'), findsOneWidget);

    await cleanup(tester);
  });

  testWidgets('tasks open in the agenda view configured as default', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    await buildProviders([
      _task('t1', 'Alpha', dueDate: DateTime(now.year, now.month, now.day, 9)),
    ]);
    await settings.setScreenDefault('tasks_view', 'agenda');

    await pumpTasks(tester);

    expect(find.byKey(const ValueKey('tasks-agenda')), findsOneWidget);
    expect(find.text('Semana'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Planificar mi día'), findsNothing);

    await cleanup(tester);
  });

  testWidgets('tasks open with the default sort preference applied', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await buildProviders([
      _task('t1', 'Charlie', priority: TaskPriority.high),
      _task('t2', 'Alpha', priority: TaskPriority.low),
      _task('t3', 'Bravo', priority: TaskPriority.medium),
    ]);
    await settings.setScreenDefault('tasks_view', 'list');
    await settings.setScreenDefault('tasks_sort', 'title');

    await pumpTasks(tester);

    final alpha = tester.getTopLeft(find.text('Alpha'));
    final bravo = tester.getTopLeft(find.text('Bravo'));
    final charlie = tester.getTopLeft(find.text('Charlie'));
    expect(alpha.dy, lessThan(bravo.dy));
    expect(bravo.dy, lessThan(charlie.dy));

    await cleanup(tester);
  });
}
