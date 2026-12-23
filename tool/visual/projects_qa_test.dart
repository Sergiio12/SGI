// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
//
// Exploratory QA checks for the Projects section. Each check exercises the
// real widgets/providers against an in-memory encrypted storage double and
// writes its observation to `temp/projects_qa_results.txt`.
//
// Run with:
//   flutter test tool/visual/projects_qa_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/project_template.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/projects/project_detail_screen.dart';
import 'package:second_brain/screen/projects/projects_screen.dart';
import 'package:second_brain/screen/projects/widgets/projects_overview.dart';
import 'package:second_brain/services/project_template_service.dart';
import 'package:second_brain/widgets/project_card.dart';

import '../../test/helpers/in_memory_settings_storage.dart';
import '../../test/helpers/memory_secure_value_store.dart';
import '../../test/helpers/mock_storage_service.dart';

const String kOut = 'temp/projects_qa_results.txt';

void _log(String line) {
  File(kOut).writeAsStringSync('$line\n', mode: FileMode.append);
}

void _check(String name, bool condition, String detail) {
  _log('${condition ? 'PASS' : 'FAIL'} | $name | $detail');
}

Project _project(
  String id,
  String title, {
  String description = '',
  String objective = '',
  ProjectStatus status = ProjectStatus.active,
  TaskPriority priority = TaskPriority.medium,
  DateTime? deadline,
  DateTime? startDate,
  DateTime? updatedAt,
  List<String> goalIds = const [],
  List<String> taskIds = const [],
  List<String> noteIds = const [],
  List<String> tags = const [],
  List<String> areas = const [],
  bool isFavorite = false,
  int colorValue = 0xFF3B82F6,
  String emoji = '📁',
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
  updatedAt: updatedAt ?? DateTime(2026, 11, 1),
);

class _Bundle {
  final MockStorageService storage;
  final ProjectsProvider projects;
  final TasksProvider tasks;
  final GoalsProvider goals;
  final NotesProvider notes;
  final TagsProvider tags;
  final SettingsProvider settings;

  _Bundle({
    required this.storage,
    required this.projects,
    required this.tasks,
    required this.goals,
    required this.notes,
    required this.tags,
    required this.settings,
  });

  void dispose() {
    settings.dispose();
    tags.dispose();
    notes.dispose();
    goals.dispose();
    tasks.dispose();
    projects.dispose();
  }
}

Future<_Bundle> _bundle({
  List<Project>? projects,
  List<Task>? tasks,
  List<Goal>? goals,
  List<Note>? notes,
  List<Tag>? tags,
}) async {
  final storage = MockStorageService();
  if (projects != null) await storage.saveProjects(projects);
  if (tasks != null) await storage.saveTasks(tasks);
  if (goals != null) await storage.saveGoals(goals);
  if (notes != null) await storage.saveNotes(notes);
  if (tags != null) await storage.saveTags(tags);
  final tasksP = TasksProvider(storage: storage);
  await tasksP.loadTasks();
  final notesP = NotesProvider(storage: storage);
  await notesP.loadNotes();
  final projectsP = ProjectsProvider(
    storage: storage,
    tasksProvider: tasksP,
    notesProvider: notesP,
  );
  await projectsP.loadProjects();
  final goalsP = GoalsProvider(storage: storage);
  await goalsP.loadGoals();
  final tagsP = TagsProvider(storage: storage);
  await tagsP.loadTags();
  final settings = SettingsProvider(
    storage: InMemorySettingsStorage(),
    secureStore: MemorySecureValueStore(),
  );
  return _Bundle(
    storage: storage,
    projects: projectsP,
    tasks: tasksP,
    goals: goalsP,
    notes: notesP,
    tags: tagsP,
    settings: settings,
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  _Bundle b,
  Widget home, {
  Size size = const Size(430, 2200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProjectsProvider>.value(value: b.projects),
        ChangeNotifierProvider<TasksProvider>.value(value: b.tasks),
        ChangeNotifierProvider<GoalsProvider>.value(value: b.goals),
        ChangeNotifierProvider<NotesProvider>.value(value: b.notes),
        ChangeNotifierProvider<TagsProvider>.value(value: b.tags),
        ChangeNotifierProvider<SettingsProvider>.value(value: b.settings),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _frames(WidgetTester tester, [int count = 12]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _loadAssetFont(String family, List<String> assets) async {
  final loader = FontLoader(family);
  for (final asset in assets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadAssetFont('Inter', const ['assets/fonts/Inter.ttf']);
    await _loadAssetFont('Roboto', const ['assets/fonts/Roboto.ttf']);
    await _loadAssetFont('Poppins', const [
      'assets/fonts/Poppins-Regular.ttf',
      'assets/fonts/Poppins-SemiBold.ttf',
      'assets/fonts/Poppins-Bold.ttf',
    ]);
    await _loadAssetFont('Nunito', const ['assets/fonts/Nunito.ttf']);
    await _loadAssetFont('Lora', const ['assets/fonts/Lora.ttf']);
    final icons = File(
      r'C:\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
    );
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.sublistView(icons.readAsBytesSync()),
        ));
      await loader.load();
    }
    final file = File(kOut);
    if (file.existsSync()) file.deleteSync();
    file.writeAsStringSync('');
  });

  testWidgets('sort title and deadline ascending', (tester) async {
    final b = await _bundle(
      projects: [
        _project('a', 'Alpha', updatedAt: DateTime(2026, 11, 1), deadline: DateTime(2026, 3, 10)),
        _project('b', 'Beta', updatedAt: DateTime(2026, 11, 3), deadline: DateTime(2026, 1, 5)),
        _project('c', 'Gamma', updatedAt: DateTime(2026, 11, 2), deadline: DateTime(2026, 2, 1)),
        _project('d', 'Delta', updatedAt: DateTime(2026, 11, 4)),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));

    await tester.tap(find.byIcon(Icons.filter_alt_outlined).first);
    await _frames(tester);
    await tester.tap(find.text('Título').last);
    await _frames(tester, 4);
    await tester.tap(find.text('Ascendente').last);
    await _frames(tester, 4);
    await tester.tap(find.text('Aplicar').last);
    await _frames(tester, 15);
    await tester.tap(find.text('Ver todos').first);
    await _frames(tester, 10);
    var titles = tester
        .widgetList<ProjectCompactTile>(find.byType(ProjectCompactTile))
        .map((tile) => tile.project.title)
        .toList();
    // True A-Z order is Alpha, Beta, Delta, Gamma.
    _check(
      'sort title ascending',
      titles.join(',') == 'Gamma,Delta,Beta,Alpha',
      'expected Alpha,Beta,Delta,Gamma; observed ${_currentAndOthers(tester, titles)}',
    );

    await tester.tap(find.byIcon(Icons.filter_alt_outlined).first);
    await _frames(tester);
    await tester.tap(find.text('Fecha de vencimiento').last);
    await _frames(tester, 4);
    await tester.tap(find.text('Aplicar').last);
    await _frames(tester, 15);
    titles = tester
        .widgetList<ProjectCompactTile>(find.byType(ProjectCompactTile))
        .map((tile) => tile.project.title)
        .toList();
    // True ascending deadline: Beta(Jan5), Gamma(Feb1), Alpha(Mar10), Delta(none).
    _check(
      'sort deadline ascending',
      titles.join(',') == 'Delta,Alpha,Gamma,Beta',
      'expected Beta,Gamma,Alpha,Delta(none); observed ${_currentAndOthers(tester, titles)}',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('selection survives a filter and deletes the hidden project', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Activo'),
        _project('p2', 'Pausado', status: ProjectStatus.paused),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));
    await tester.longPress(find.byKey(const ValueKey('project-card-p1')));
    await _frames(tester);
    final pausedPill = find.descendant(
      of: find.byType(ProjectStatusFilters),
      matching: find.text('En pausa'),
    );
    await tester.tap(pausedPill);
    await _frames(tester);
    final hidden = find.byKey(const ValueKey('project-card-p1')).evaluate().isEmpty;
    final headerVisible = find.text('1 elemento').evaluate().isNotEmpty;
    _check(
      'selection persists across filter',
      hidden && headerVisible,
      'p1 hidden=$hidden, selection header visible=$headerVisible',
    );
    await tester.tap(find.text('Eliminar').first);
    await _frames(tester);
    await tester.tap(find.text('Eliminar').last);
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    _check(
      'hidden selected project deleted',
      b.projects.getProjectById('p1') == null && b.projects.getProjectById('p2') != null,
      'p1 exists=${b.projects.getProjectById('p1') != null}, p2 exists=${b.projects.getProjectById('p2') != null}',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('duplicate keeps basic fields but drops links, tags and areas', (tester) async {
    final b = await _bundle(
      projects: [
        _project(
          'p1',
          'Original',
          description: 'Desc',
          objective: 'Obj',
          deadline: DateTime(2026, 12, 30),
          priority: TaskPriority.high,
          colorValue: 0xFF9D4EDD,
          emoji: '🧠',
          goalIds: const ['g1'],
          taskIds: const ['t1'],
          noteIds: const ['n1'],
          tags: const ['tag1'],
          areas: const ['Área A'],
        ),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await _frames(tester);
    while (tester.takeException() != null) {}
    await tester.tap(find.text('Duplicar').first);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    final copy = b.projects.projects.firstWhere((p) => p.title == 'Original (copia)');
    final kept = copy.description == 'Desc' &&
        copy.objective == 'Obj' &&
        copy.priority == TaskPriority.high &&
        copy.colorValue == 0xFF9D4EDD &&
        copy.emoji == '🧠' &&
        copy.deadline == DateTime(2026, 12, 30);
    final dropped = copy.goalIds.isEmpty &&
        copy.taskIds.isEmpty &&
        copy.noteIds.isEmpty &&
        copy.tags.isEmpty &&
        copy.areas.isEmpty;
    _check(
      'duplicate basic fields kept / links dropped',
      kept && dropped,
      'basic fields kept=$kept, links+tags+areas dropped=$dropped',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('template tag is stored as text and not resolvable as a tag', (tester) async {
    final b = await _bundle();
    final created = await ProjectTemplateService(
      storage: b.storage,
      projects: b.projects,
      tasks: b.tasks,
    ).createProject(
      template: builtInProjectTemplates.first,
      l10n: lookupAppLocalizations(const Locale('es')),
      title: 'Lanzamiento Q1',
      description: '',
      objective: builtInProjectTemplates.first.localizedObjective(lookupAppLocalizations(const Locale('es'))),
      emoji: builtInProjectTemplates.first.emoji,
      colorValue: builtInProjectTemplates.first.colorValue,
      status: ProjectStatus.active,
      priority: TaskPriority.medium,
      startDate: DateTime(2026, 12, 16),
      deadline: null,
      goalIds: const [],
      linkedTaskIds: const [],
      noteIds: const [],
    );
    final tagId = created.tags.single;
    final resolved = b.tags.getById(tagId);
    final projectTagNames = b.tags
        .getTags(TagType.project)
        .map((t) => '${t.id}=${t.name}')
        .join(',');
    _check(
      'template tag unresolved',
      resolved == null,
      'stored tagId="$tagId", resolved=$resolved, project tag catalog=[$projectTagNames]',
    );
    _check(
      'template tasks and milestone',
      b.tasks.getTasksByProject(created.id).length == 3 &&
          b.tasks.getTasksByProject(created.id).where((t) => t.isMilestone).length == 1,
      'tasks=${b.tasks.getTasksByProject(created.id).length}, milestones=${b.tasks.getTasksByProject(created.id).where((t) => t.isMilestone).length}',
    );
    b.dispose();
  });

  testWidgets('completed project progress differs between list, board and detail', (tester) async {
    final b = await _bundle(
      projects: [
        _project('done', 'Hecho', status: ProjectStatus.completed, priority: TaskPriority.medium),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));
    final list100 = find.text('100%').evaluate().isNotEmpty;
    await tester.tap(find.byIcon(Icons.view_kanban_outlined).first);
    await _frames(tester, 15);
    final board0 = find.text('0%').evaluate().isNotEmpty;
    _check(
      'completed project progress mismatch',
      list100 && board0,
      'list/feature card shows 100%=$list100, board card shows 0%=$board0',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
    final b2 = await _bundle(
      projects: [
        _project('done', 'Hecho', status: ProjectStatus.completed),
      ],
    );
    await _pumpScreen(tester, b2, const Scaffold(body: ProjectDetailScreen(projectId: 'done')));
    final detail0 = find.text('0%').evaluate().isNotEmpty;
    final reopen = find.text('Reabrir').evaluate().isNotEmpty;
    final activate = find.text('Activar').evaluate().isNotEmpty;
    _check(
      'completed detail progress and quick actions',
      detail0 && reopen && activate,
      'detail shows 0%=$detail0, Reabrir=$reopen, Activar=$activate',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b2.dispose();
  });

  testWidgets('empty tasks tab has create button, empty notes tab does not', (tester) async {
    final b = await _bundle(
      projects: [_project('p1', 'Sin nada')],
    );
    await _pumpScreen(
      tester,
      b,
      const Scaffold(body: ProjectDetailScreen(projectId: 'p1')),
      size: const Size(430, 1200),
    );
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Tareas')));
    await _frames(tester, 15);
    final taskCta = find.text('Nueva tarea').evaluate().isNotEmpty;
    await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Notas')));
    await _frames(tester, 15);
    final noteCtas = find.byType(FilledButton).evaluate().length;
    _check(
      'empty tabs CTA difference',
      taskCta && noteCtas == 0,
      'tasks CTA present=$taskCta, FilledButtons in empty notes tab=$noteCtas',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('screen search ignores tag names', (tester) async {
    final b = await _bundle(
      tags: const [
        Tag(id: 'tag-health', name: 'Salud', color: Colors.green, type: TagType.project),
      ],
      projects: [
        _project('m', 'Maratón', tags: const ['tag-health']),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));
    await tester.enterText(find.byType(TextField).first, 'Salud');
    await _frames(tester, 10);
    final noResults = find.text('Sin resultados para "Salud"').evaluate().isNotEmpty;
    _check(
      'screen search ignores tag names',
      noResults,
      'searching tag name "Salud" returned empty state=$noResults',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('board view hides status filter pills', (tester) async {
    final b = await _bundle(
      projects: [
        _project('p1', 'Activo'),
        _project('p2', 'Pausado', status: ProjectStatus.paused),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));
    final pillsInList = find.byType(ProjectStatusFilters).evaluate().isNotEmpty;
    await tester.tap(find.byIcon(Icons.view_kanban_outlined).first);
    await _frames(tester, 12);
    final pillsInBoard = find.byType(ProjectStatusFilters).evaluate().isNotEmpty;
    final cardsInBoard = find.byType(ProjectCard).evaluate().length;
    _check(
      'status pills only in list view',
      pillsInList && !pillsInBoard && cardsInBoard == 2,
      'pills in list=$pillsInList, pills in board=$pillsInBoard, board cards=$cardsInBoard',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });

  testWidgets('favorite has no marker on cards', (tester) async {
    final b = await _bundle(
      projects: [
        _project('f', 'Favorito', isFavorite: true),
        _project('o', 'Otro'),
      ],
    );
    await _pumpScreen(tester, b, const Scaffold(body: ProjectsScreen()));
    final favIcons = find.byIcon(Icons.favorite_rounded).evaluate().length +
        find.byIcon(Icons.favorite_outline_rounded).evaluate().length +
        find.byIcon(Icons.favorite).evaluate().length +
        find.byIcon(Icons.favorite_border).evaluate().length;
    _check(
      'favorite marker absent',
      favIcons == 0,
      'favorite icons rendered in list dashboard=$favIcons',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    b.dispose();
  });
}

String _currentAndOthers(WidgetTester tester, List<String> others) {
  final feature = tester.widgetList<ProjectFeatureCard>(find.byType(ProjectFeatureCard)).toList();
  final current = feature.isEmpty ? '?' : feature.first.project.title;
  return '$current -> ${others.join(',')}';
}
