// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/core/navigation.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/notes/note_detail_screen.dart';
import 'package:second_brain/screen/notes/note_editor_screen.dart';
import 'package:second_brain/screen/projects/project_detail_screen.dart';
import 'package:second_brain/screen/projects/projects_screen.dart';
import 'package:second_brain/screen/projects/widgets/projects_overview.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/project_card.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

class _RouteObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushed = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
    super.didPush(route, previousRoute);
  }
}

class _Bundle {
  final MockStorageService storage;
  final ProjectsProvider projects;
  final TasksProvider tasks;
  final NotesProvider notes;
  final GoalsProvider goals;
  final TagsProvider tags;
  final SettingsProvider settings;

  _Bundle({
    required this.storage,
    required this.projects,
    required this.tasks,
    required this.notes,
    required this.goals,
    required this.tags,
    required this.settings,
  });

  void dispose() {
    settings.dispose();
    tags.dispose();
    goals.dispose();
    notes.dispose();
    tasks.dispose();
    projects.dispose();
  }
}

Project _project(
  String id,
  String title, {
  String description = '',
  String objective = '',
  String emoji = '📁',
  int colorValue = 0xFF3B82F6,
  ProjectStatus status = ProjectStatus.active,
  TaskPriority priority = TaskPriority.medium,
  DateTime? startDate,
  DateTime? deadline,
  DateTime? updatedAt,
  List<String> goalIds = const [],
  List<String> taskIds = const [],
  List<String> noteIds = const [],
  List<String> tags = const [],
  List<String> areas = const [],
  bool isFavorite = false,
}) => Project(
  id: id,
  title: title,
  description: description,
  objective: objective,
  emoji: emoji,
  colorValue: colorValue,
  status: status,
  priority: priority,
  startDate: startDate ?? DateTime(2026, 1, 1),
  deadline: deadline,
  goalIds: goalIds,
  taskIds: taskIds,
  noteIds: noteIds,
  tags: tags,
  areas: areas,
  isFavorite: isFavorite,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: updatedAt ?? DateTime(2026, 12, 1),
);

Task _task(
  String id,
  String title, {
  String? projectId,
  TaskStatus status = TaskStatus.pending,
}) => Task(
  id: id,
  title: title,
  status: status,
  projectId: projectId,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

Goal _goal(String id, String title, {List<String> projectIds = const []}) =>
    Goal(
      id: id,
      title: title,
      projectIds: projectIds,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Future<_Bundle> _bundle({
  List<Project>? projects,
  List<Task>? tasks,
  List<Note>? notes,
  List<Goal>? goals,
  List<Tag>? tags,
}) async {
  final storage = MockStorageService();
  if (projects != null) await storage.saveProjects(projects);
  if (tasks != null) await storage.saveTasks(tasks);
  if (notes != null) await storage.saveNotes(notes);
  if (goals != null) await storage.saveGoals(goals);
  if (tags != null) await storage.saveTags(tags);
  final tasksProvider = TasksProvider(storage: storage);
  await tasksProvider.loadTasks();
  final notesProvider = NotesProvider(storage: storage);
  await notesProvider.loadNotes();
  final goalsProvider = GoalsProvider(storage: storage);
  await goalsProvider.loadGoals();
  final tagsProvider = TagsProvider(storage: storage);
  await tagsProvider.loadTags();
  final projectsProvider = ProjectsProvider(
    storage: storage,
    tasksProvider: tasksProvider,
    notesProvider: notesProvider,
  );
  await projectsProvider.loadProjects();
  final settings = SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );
  return _Bundle(
    storage: storage,
    projects: projectsProvider,
    tasks: tasksProvider,
    notes: notesProvider,
    goals: goalsProvider,
    tags: tagsProvider,
    settings: settings,
  );
}

Future<void> _pump(
  WidgetTester tester,
  _Bundle bundle,
  Widget home, {
  Size size = const Size(430, 1800),
  NavigatorObserver? observer,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<IStorageService>.value(value: bundle.storage),
        ChangeNotifierProvider<ProjectsProvider>.value(value: bundle.projects),
        ChangeNotifierProvider<TasksProvider>.value(value: bundle.tasks),
        ChangeNotifierProvider<NotesProvider>.value(value: bundle.notes),
        ChangeNotifierProvider<GoalsProvider>.value(value: bundle.goals),
        ChangeNotifierProvider<TagsProvider>.value(value: bundle.tags),
        ChangeNotifierProvider<SettingsProvider>.value(value: bundle.settings),
      ],
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [?observer],
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: NotificationHost(child: home),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('selection is cleared by filters and select-all only uses visible projects', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Activo', updatedAt: DateTime(2026, 12, 2)),
        _project(
          'p2',
          'Pausado',
          status: ProjectStatus.paused,
          updatedAt: DateTime(2026, 12, 1),
        ),
        _project(
          'p3',
          'Pausado 2',
          status: ProjectStatus.paused,
          updatedAt: DateTime(2026, 11, 30),
        ),
      ],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));

    await tester.longPress(find.byKey(const ValueKey('project-card-p1')));
    await tester.pumpAndSettle();
    expect(find.text('1 seleccionado'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(ProjectStatusFilters),
        matching: find.text('En pausa'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 seleccionado'), findsNothing);
    expect(find.byKey(const ValueKey('project-card-p1')), findsNothing);

    await tester.longPress(find.byKey(const ValueKey('project-card-p2')));
    await tester.pumpAndSettle();
    expect(find.text('1 seleccionado'), findsOneWidget);
    await tester.tap(find.text('Seleccionar todo'));
    await tester.pumpAndSettle();
    expect(find.text('2 seleccionados'), findsOneWidget);

    await tester.tap(find.text('Eliminar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();

    expect(b.projects.getProjectById('p1'), isNotNull);
    expect(b.projects.getProjectById('p2'), isNull);
    expect(b.projects.getProjectById('p3'), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('view all never repeats the featured project in the secondary list', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Uno', updatedAt: DateTime(2026, 12, 5)),
        _project('p2', 'Dos', updatedAt: DateTime(2026, 12, 4)),
        _project('p3', 'Tres', updatedAt: DateTime(2026, 12, 3)),
        _project('p4', 'Cuatro', updatedAt: DateTime(2026, 12, 2)),
        _project('p5', 'Cinco', updatedAt: DateTime(2026, 12, 1)),
      ],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));

    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();

    final rows = tester
        .widgetList<ProjectCompactTile>(find.byType(ProjectCompactTile))
        .map((tile) => tile.project.id)
        .toList();
    expect(rows, ['p2', 'p3', 'p4', 'p5']);
    expect(rows, isNot(contains('p1')));
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('board keeps the status filter visible as a removable active chip', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Activo', updatedAt: DateTime(2026, 12, 2)),
        _project(
          'p2',
          'Pausado',
          status: ProjectStatus.paused,
          updatedAt: DateTime(2026, 12, 1),
        ),
      ],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));

    await tester.tap(
      find.descendant(
        of: find.byType(ProjectStatusFilters),
        matching: find.text('En pausa'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.view_kanban_outlined));
    await tester.pumpAndSettle();

    final chip = find.byKey(const ValueKey('project-active-status-chip'));
    expect(chip, findsOneWidget);
    expect(find.text('Estado: En pausa'), findsOneWidget);

    await tester.tap(
      find.descendant(of: chip, matching: find.byIcon(Icons.close)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('project-active-status-chip')), findsNothing);
    expect(find.byType(ProjectCard), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('board empty state reuses the status-filter empty message', (tester) async {
    final b = await _bundle(
      projects: [_project('p1', 'Activo')],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));

    await tester.tap(
      find.descendant(
        of: find.byType(ProjectStatusFilters),
        matching: find.text('En pausa'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No hay proyectos en este estado'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.view_kanban_outlined));
    await tester.pumpAndSettle();
    expect(find.text('No hay proyectos en este estado'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('context menu has no ink assertions and duplicate copies metadata but not exclusive links', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Original',
          description: 'Descripción',
          objective: 'Objetivo',
          emoji: '🧠',
          colorValue: 0xFF9D4EDD,
          priority: TaskPriority.high,
          deadline: DateTime(2027, 1, 15),
          updatedAt: DateTime(2026, 12, 2),
          goalIds: const ['g1'],
          taskIds: const ['t1'],
          noteIds: const ['n1'],
          tags: const ['project_launch'],
          areas: const ['Área A'],
        ),
        _project('p2', 'Otro', updatedAt: DateTime(2026, 12, 1)),
      ],
      tasks: [_task('t1', 'Tarea', projectId: 'p1')],
      notes: [
        Note(
          id: 'n1',
          title: 'Nota',
          projectId: 'p1',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
      ],
      goals: [_goal('g1', 'Meta', projectIds: const ['p1'])],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));

    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Duplicar'));
    await tester.pumpAndSettle();
    expect(find.text('Duplicar proyecto'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Duplicar'));
    await tester.pumpAndSettle();

    final copy = b.projects.projects.firstWhere(
      (project) => project.title == 'Original (copia)',
    );
    expect(copy.description, 'Descripción');
    expect(copy.objective, 'Objetivo');
    expect(copy.emoji, '🧠');
    expect(copy.colorValue, 0xFF9D4EDD);
    expect(copy.priority, TaskPriority.high);
    expect(copy.deadline, DateTime(2027, 1, 15));
    expect(copy.goalIds, ['g1']);
    expect(copy.tags, ['project_launch']);
    expect(copy.areas, ['Área A']);
    expect(copy.taskIds, isEmpty);
    expect(copy.noteIds, isEmpty);
    final original = b.projects.getProjectById('p1')!;
    expect(original.taskIds, ['t1']);
    expect(original.noteIds, ['n1']);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('favorite is visible in cards and detail and toggling preserves updatedAt', (tester) async {
    final favoriteUpdatedAt = DateTime(2026, 11, 20);
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Favorito',
          isFavorite: true,
          updatedAt: favoriteUpdatedAt,
        ),
      ],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));
    expect(find.byIcon(Icons.star_rounded), findsWidgets);
    expect(find.byTooltip('Favorita'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(
      tester,
      b,
      const ProjectDetailScreen(projectId: 'p1'),
      size: const Size(430, 1200),
    );
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
    await tester.tap(find.byTooltip('Quitar de favoritos'));
    await tester.pump();
    expect(b.projects.getProjectById('p1')?.isFavorite, isFalse);
    expect(b.projects.getProjectById('p1')?.updatedAt, favoriteUpdatedAt);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('project form save badge distinguishes empty, dirty and validation error states', (tester) async {
    final b = await _bundle();
    await _pump(tester, b, const ProjectDetailScreen(), size: const Size(430, 1400));
    expect(find.text('Sin cambios'), findsOneWidget);
    expect(find.text('Guardado'), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, 'Guardar'));
    await tester.pump();
    expect(find.text('Error al guardar'), findsOneWidget);
    expect(find.text('El título es obligatorio'), findsOneWidget);
    expect(find.byType(ProjectDetailScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Nuevo proyecto');
    await tester.pump();
    expect(find.text('Sin guardar'), findsOneWidget);
    expect(find.text('Error al guardar'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('completed project quick actions show Reopen once and no duplicate Activate', (tester) async {
    final b = await _bundle(
      projects: [
        _project('done', 'Hecho', status: ProjectStatus.completed),
      ],
    );
    await _pump(tester, b, const ProjectDetailScreen(projectId: 'done'), size: const Size(430, 1200));
    expect(find.text('Reabrir'), findsOneWidget);
    expect(find.text('Activar'), findsNothing);
    expect(find.text('Pausar'), findsNothing);
    expect(find.text('Nueva tarea'), findsOneWidget);
    expect(find.text('100%'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('applying a template over written content asks first and cancel keeps the form', (tester) async {
    final b = await _bundle();
    await _pump(tester, b, const ProjectDetailScreen(), size: const Size(430, 1600));
    await tester.enterText(find.byType(TextField).first, 'Título propio');
    await tester.tap(find.text('Ver plantillas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan de lanzamiento').last);
    await tester.pumpAndSettle();
    expect(find.text('Aplicar plantilla'), findsOneWidget);
    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'Título propio',
    );

    await tester.tap(find.text('Ver plantillas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan de lanzamiento').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'Plan de lanzamiento',
    );
    expect(find.text('Lanzamiento'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('empty task and notes tabs do not overflow and expose the CTAs', (tester) async {
    for (final size in const [
      Size(320, 800),
      Size(390, 844),
      Size(390, 950),
    ]) {
      final b = await _bundle(projects: [_project('p1', 'Vacío')]);
      await _pump(tester, b, const ProjectDetailScreen(projectId: 'p1'), size: size);
      await tester.pumpWidget(const SizedBox.shrink());
      // The detail was already pumped; re-pump with the requested size.
      await _pump(tester, b, const ProjectDetailScreen(projectId: 'p1'), size: size);

      await tester.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text('Tareas')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final taskCta = find.byKey(const ValueKey('project-tasks-empty-create'));
      expect(taskCta, findsOneWidget);
      await tester.ensureVisible(taskCta);
      await tester.pumpAndSettle();
      expect(taskCta.hitTestable(), findsOneWidget);

      await tester.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text('Notas')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final noteCta = find.byKey(const ValueKey('project-notes-empty-create'));
      expect(noteCta, findsOneWidget);
      await tester.ensureVisible(noteCta);
      await tester.pumpAndSettle();
      expect(noteCta.hitTestable(), findsOneWidget);

      await tester.tap(noteCta);
      await tester.pumpAndSettle();
      final editor = tester.widget<NoteEditorScreen>(find.byType(NoteEditorScreen));
      expect(editor.initialProjectId, 'p1');

      await tester.pumpWidget(const SizedBox.shrink());
      b.dispose();
    }
  });

  testWidgets('recent notes open their detail and info tab uses Not completed', (tester) async {
    final observer = _RouteObserver();
    final b = await _bundle(
      projects: [
        _project('p1', 'Con nota', noteIds: const ['n1']),
      ],
      notes: [
        Note(
          id: 'n1',
          title: 'Nota reciente',
          projectId: 'p1',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      ],
    );
    await _pump(
      tester,
      b,
      const ProjectDetailScreen(projectId: 'p1'),
      size: const Size(430, 1400),
      observer: observer,
    );
    await tester.ensureVisible(find.text('No completadas'));
    expect(find.text('No completadas'), findsOneWidget);
    await tester.ensureVisible(find.text('Nota reciente').first);
    await tester.tap(find.text('Nota reciente').first);
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailScreen), findsOneWidget);
    expect(observer.pushed.length, greaterThan(1));
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('search includes tag names, areas, goals and folds accents', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Maratón',
          areas: const ['Cocina'],
          goalIds: const ['g1'],
          tags: const ['tag-health'],
          updatedAt: DateTime(2026, 12, 2),
        ),
        _project('p2', 'Otro', updatedAt: DateTime(2026, 12, 1)),
      ],
      goals: [_goal('g1', 'Lanzar la app')],
      tags: const [
        Tag(id: 'tag-health', name: 'Salud', color: Colors.green, type: TagType.project),
      ],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));

    for (final query in ['Salud', 'Cocina', 'Lanzar', 'maraton']) {
      await tester.enterText(find.byType(TextField).first, query);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('project-card-p1')), findsOneWidget);
      expect(find.byKey(const ValueKey('project-card-p2')), findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('settings changes refresh cached view and sort and clear filters restores preference', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'alpha',
          'Alpha',
          deadline: DateTime(2027, 2, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
        _project(
          'bravo',
          'Bravo',
          deadline: DateTime(2027, 1, 1),
          updatedAt: DateTime(2026, 12, 2),
        ),
      ],
    );
    await _pump(tester, b, const Scaffold(body: ProjectsScreen()));
    expect(
      tester.widget<ProjectCompactTile>(find.byType(ProjectCompactTile)).project.title,
      'Alpha',
    );

    await tester.runAsync(() => b.settings.setScreenDefault('projects_sort', 'title'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ProjectCompactTile>(find.byType(ProjectCompactTile)).project.title,
      'Bravo',
    );

    await tester.tap(find.byIcon(Icons.filter_alt_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fecha de vencimiento').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<ProjectCompactTile>(find.byType(ProjectCompactTile)).project.title,
      'Alpha',
    );

    await tester.tap(
      find.descendant(
        of: find.byType(ProjectStatusFilters),
        matching: find.text('En pausa'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No hay proyectos en este estado'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Limpiar filtros'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ProjectCompactTile>(find.byType(ProjectCompactTile)).project.title,
      'Bravo',
    );

    await tester.runAsync(() => b.settings.setScreenDefault('projects_view', 'board'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectCard), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('form rejects a deadline before the start date and shows error state', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Fechas heredadas',
          startDate: DateTime(2027, 1, 10),
          deadline: DateTime(2027, 1, 5),
        ),
      ],
    );
    await _pump(
      tester,
      b,
      const ProjectDetailScreen(projectId: 'p1'),
      size: const Size(430, 1600),
    );
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Guardar'));
    await tester.pump();
    expect(
      find.text('La fecha límite no puede ser anterior a la fecha de inicio'),
      findsOneWidget,
    );
    expect(find.text('Error al guardar'), findsOneWidget);
    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    expect(b.projects.getProjectById('p1')?.title, 'Fechas heredadas');
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('failed relation sync keeps the form open with an error and recoverable project', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Original', taskIds: const ['t1']),
        _project('p2', 'Proyecto anterior'),
      ],
      tasks: [_task('t1', 'Tarea pendiente', projectId: 'p2')],
    );
    await _pump(
      tester,
      b,
      const ProjectDetailScreen(projectId: 'p1'),
      size: const Size(430, 1800),
    );
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Hay tareas o notas de otro proyecto que se reasignarán al guardar.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, 'Editado');
    b.storage.taskSaveError = StateError('disk full');
    await tester.tap(find.widgetWithText(TextButton, 'Guardar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(
      find.text('El proyecto se guardó, pero no se pudieron sincronizar sus vínculos. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('app-message-dialog')), findsNothing);
    expect(find.text('Aceptar'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(find.byType(ProjectDetailScreen), findsOneWidget);
    expect(find.text('Error al guardar'), findsOneWidget);
    expect(b.projects.getProjectById('p1')?.title, 'Editado');
    expect(b.tasks.getTaskById('t1')?.projectId, 'p2');
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('dashboard and board fit phone, tablet and desktop without overflow', (tester) async {
    for (final size in const [
      Size(390, 844),
      Size(800, 1000),
      Size(1360, 900),
    ]) {
      final b = await _bundle(
        projects: [
          _project(
            'p1',
            'Rediseño de SGI',
            description: 'Descripción amplia del proyecto',
            objective: 'Mejorar la experiencia',
            deadline: DateTime(2027, 1, 15),
            priority: TaskPriority.urgent,
            updatedAt: DateTime(2026, 12, 3),
            areas: const ['Producto'],
            tags: const ['project_launch'],
          ),
          _project(
            'p2',
            'Plan de lanzamiento con un título bastante largo',
            status: ProjectStatus.paused,
            deadline: DateTime(2027, 2, 1),
            updatedAt: DateTime(2026, 12, 2),
          ),
          _project(
            'p3',
            'Completado',
            status: ProjectStatus.completed,
            updatedAt: DateTime(2026, 12, 1),
          ),
        ],
        tasks: [
          _task('t1', 'Tarea', projectId: 'p1', status: TaskStatus.completed),
          _task('t2', 'Otra', projectId: 'p1'),
        ],
      );
      await _pump(tester, b, const Scaffold(body: ProjectsScreen()), size: size);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.view_kanban_outlined));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ProjectCard), findsWidgets);
      expect(find.byTooltip('Más opciones'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      b.dispose();
    }
  });

  testWidgets('project animations respect disableAnimations', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Proyecto', updatedAt: DateTime(2026, 12, 1)),
      ],
    );
    await _pump(
      tester,
      b,
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Scaffold(body: ProjectsScreen()),
      ),
    );
    final tweens = tester.widgetList<TweenAnimationBuilder<double>>(
      find.byType(TweenAnimationBuilder<double>),
    );
    expect(tweens, isNotEmpty);
    expect(tweens.every((tween) => tween.duration == Duration.zero), isTrue);
    await tester.tap(find.byIcon(Icons.view_kanban_outlined));
    await tester.pumpAndSettle();
    final cardTweens = tester.widgetList<TweenAnimationBuilder<double>>(
      find.byType(TweenAnimationBuilder<double>),
    );
    expect(cardTweens.every((tween) => tween.duration == Duration.zero), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('project edit form fits a narrow phone with tags and areas', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Proyecto con un título largo para comprobar el encabezado',
          tags: const ['project_launch'],
          areas: const ['Producto', 'Operaciones'],
          objective: 'Objetivo amplio del proyecto',
        ),
      ],
    );
    await _pump(
      tester,
      b,
      const ProjectDetailScreen(projectId: 'p1'),
      size: const Size(320, 800),
    );
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(TextButton, 'Guardar'), findsOneWidget);
    expect(find.byTooltip('Cerrar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('form tags and areas are visible and areas can be edited', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Clasificado',
          tags: const ['tag-health'],
          areas: const ['Área A'],
        ),
      ],
      tags: const [
        Tag(id: 'tag-health', name: 'Salud', color: Colors.green, type: TagType.project),
      ],
    );
    await _pump(tester, b, const ProjectDetailScreen(projectId: 'p1'), size: const Size(430, 1800));
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Salud'), findsOneWidget);
    expect(find.text('Área A'), findsOneWidget);

    await tester.tap(find.text('Área A'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Área A, Área B');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Área A, Área B'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(b.projects.getProjectById('p1')?.areas, ['Área A', 'Área B']);
    expect(b.projects.getProjectById('p1')?.tags, ['tag-health']);
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });
}
