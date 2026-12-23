// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/projects/projects_screen.dart';
import 'package:second_brain/screen/projects/widgets/projects_overview.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

Project _project(
  String id,
  String title, {
  String description = '',
  ProjectStatus status = ProjectStatus.active,
  String emoji = '📁',
  DateTime? deadline,
  TaskPriority priority = TaskPriority.medium,
  List<String> goalIds = const [],
  DateTime? startDate,
  int updatedDay = 1,
}) => Project(
  id: id,
  title: title,
  description: description,
  emoji: emoji,
  status: status,
  deadline: deadline,
  priority: priority,
  goalIds: goalIds,
  startDate: startDate,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 11, updatedDay),
);

Future<
  ({
    MockStorageService storage,
    ProjectsProvider projects,
    TasksProvider tasks,
    GoalsProvider goals,
    TagsProvider tags,
    SettingsProvider settings,
  })
>
_buildProviders({
  List<Project>? projects,
  List<Task>? tasks,
  List<Goal>? goals,
}) async {
  final storage = MockStorageService();
  await storage.saveProjects(projects ?? _defaultProjects());
  await storage.saveTasks(tasks ?? _defaultTasks());
  await storage.saveGoals(goals ?? _defaultGoals());
  await storage.saveTags([
    const Tag(
      id: 'work',
      name: 'Trabajo',
      color: Colors.blue,
      type: TagType.project,
    ),
  ]);
  final projectsProvider = ProjectsProvider(storage: storage);
  await projectsProvider.loadProjects();
  final tasksProvider = TasksProvider(storage: storage);
  await tasksProvider.loadTasks();
  final goalsProvider = GoalsProvider(storage: storage);
  await goalsProvider.loadGoals();
  final tagsProvider = TagsProvider(storage: storage);
  await tagsProvider.loadTags();
  final settings = SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );
  return (
    storage: storage,
    projects: projectsProvider,
    tasks: tasksProvider,
    goals: goalsProvider,
    tags: tagsProvider,
    settings: settings,
  );
}

List<Project> _defaultProjects() => [
  _project(
    'p1',
    'Segundo Cerebro',
    description: 'Mi proyecto estrella para crear la app definitiva',
    emoji: '🧠',
    deadline: DateTime(2027, 3, 31),
    priority: TaskPriority.high,
    goalIds: const ['g1'],
    updatedDay: 4,
  ),
  _project(
    'p2',
    'Aprender IA',
    description: 'Formación y desarrollo personal',
    emoji: '💻',
    updatedDay: 3,
  ),
  _project(
    'p3',
    'Vida Saludable',
    description: 'Mejorar mi condición física y mental',
    emoji: '💚',
    status: ProjectStatus.paused,
    updatedDay: 2,
  ),
  _project(
    'p4',
    'Estabilidad Financiera',
    description: 'Ahorro e inversión a largo plazo',
    emoji: '💰',
    startDate: DateTime(2027, 1, 1),
    updatedDay: 1,
  ),
];

List<Task> _defaultTasks() => [
  Task(
    id: 't1',
    title: 'Diseño',
    status: TaskStatus.completed,
    projectId: 'p1',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  ),
  Task(
    id: 't2',
    title: 'Desarrollo',
    status: TaskStatus.completed,
    projectId: 'p1',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  ),
  Task(
    id: 't3',
    title: 'Publicación',
    projectId: 'p1',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  ),
];

List<Goal> _defaultGoals() => [
  Goal(
    id: 'g1',
    title: 'Lanzar la app',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  ),
];

Future<void> _pump(
  WidgetTester tester,
  ({
    MockStorageService storage,
    ProjectsProvider projects,
    TasksProvider tasks,
    GoalsProvider goals,
    TagsProvider tags,
    SettingsProvider settings,
  })
  providers,
) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProjectsProvider>.value(
          value: providers.projects,
        ),
        ChangeNotifierProvider<TasksProvider>.value(value: providers.tasks),
        ChangeNotifierProvider<GoalsProvider>.value(value: providers.goals),
        ChangeNotifierProvider<TagsProvider>.value(value: providers.tags),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: providers.settings,
        ),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: ProjectsScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _dispose(
  ({
    MockStorageService storage,
    ProjectsProvider projects,
    TasksProvider tasks,
    GoalsProvider goals,
    TagsProvider tags,
    SettingsProvider settings,
  })
  providers,
) {
  providers.settings.dispose();
  providers.tags.dispose();
  providers.goals.dispose();
  providers.tasks.dispose();
  providers.projects.dispose();
}

void main() {
  testWidgets('the projects dashboard shows the carousel and status filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final providers = await _buildProviders();
    await _pump(tester, providers);

    expect(find.text('Tu progreso global'), findsOneWidget);
    expect(find.text('Segundo Cerebro'), findsWidgets);
    expect(
      find.text('Mi proyecto estrella para crear la app definitiva'),
      findsOneWidget,
    );
    expect(find.text('Lanzar la app'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Aprender IA'), findsWidgets);
    expect(find.text('Vida Saludable'), findsWidgets);
    expect(find.text('Estabilidad Financiera'), findsWidgets);
    expect(find.text('Planificado'), findsWidgets);

    final filters = find.byType(ProjectStatusFilters);
    await tester.tap(
      find.descendant(of: filters, matching: find.text('En pausa')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('project-card-p3')), findsOneWidget);
    expect(find.byKey(const ValueKey('project-card-p1')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    _dispose(providers);
  });

  testWidgets('the projects dashboard fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final providers = await _buildProviders();
    await _pump(tester, providers);

    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    _dispose(providers);
  });

  testWidgets('the advanced filter narrows projects by goal', (tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final providers = await _buildProviders();
    await _pump(tester, providers);

    await tester.tap(find.byIcon(Icons.filter_alt_outlined));
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    await tester.tap(
      find.descendant(of: sheet, matching: find.text('Lanzar la app')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('project-card-p1')), findsOneWidget);
    expect(find.byKey(const ValueKey('project-card-p2')), findsNothing);
    expect(find.byKey(const ValueKey('project-card-p3')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    _dispose(providers);
  });
}
