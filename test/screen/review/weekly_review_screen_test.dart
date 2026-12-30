// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:nested/nested.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/events_provider.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/review/weekly_review_screen.dart';
import 'package:second_brain/utils/calendar_day.dart';
import 'package:second_brain/utils/notification_service_v2.dart';
import 'package:second_brain/widgets/pagination_bar.dart';
import 'package:second_brain/widgets/selection_header.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

Future<MockStorageService> _seedStorage() async {
  final now = DateTime.now();
  final storage = MockStorageService();
  await storage.saveTasks([
    Task(
      id: 'overdue',
      title: 'Revisar contrato',
      dueDate: addCalendarDays(now, -1),
      createdAt: now,
      updatedAt: now,
    ),
  ]);
  await storage.saveProjects([
    Project(
      id: 'project',
      title: 'Lanzamiento web',
      createdAt: now,
      updatedAt: now,
    ),
  ]);
  await storage.saveGoals([
    Goal(
      id: 'goal',
      title: 'Leer más',
      currentValue: 2,
      targetValue: 10,
      createdAt: now,
      updatedAt: now,
    ),
  ]);
  await storage.saveEvents([
    Event(
      id: 'event',
      title: 'Reunión semanal',
      startDate: now,
      createdAt: now,
      updatedAt: now,
    ),
  ]);
  await storage.saveNotes([
    Note(id: 'note', title: 'Ideas', createdAt: now, updatedAt: now),
  ]);
  await storage.saveFinanceTransactions([
    FinanceTransaction(
      id: 'tx',
      amount: 50,
      type: TransactionType.expense,
      date: now,
      createdAt: now,
      updatedAt: now,
    ),
  ]);
  return storage;
}

SingleChildWidget _provider<T extends ChangeNotifier>(T value) =>
    ChangeNotifierProvider<T>.value(value: value);

Future<void> _pumpReview(
  WidgetTester tester,
  List<SingleChildWidget> providers,
) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: providers,
      child: MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const WeeklyReviewScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('weekly review summarises overdue work and linked modules', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();

    final providers = <SingleChildWidget>[
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(notes),
      _provider(finance),
      _provider(settings),
    ];
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      notes.dispose();
      finance.dispose();
      settings.dispose();
    });

    await _pumpReview(tester, providers);

    expect(find.text('Revisión semanal'), findsWidgets);
    expect(find.text('Tareas vencidas'), findsOneWidget);
    expect(find.text('Revisar contrato'), findsOneWidget);
    expect(find.text('Proyectos activos'), findsOneWidget);
    expect(find.textContaining('Lanzamiento web'), findsOneWidget);
    expect(find.textContaining('no tienen tareas pendientes'), findsOneWidget);
    expect(find.text('Metas en curso'), findsOneWidget);
    expect(find.text('Leer más'), findsOneWidget);
    expect(find.text('Eventos de la semana'), findsOneWidget);
    expect(find.text('Reunión semanal'), findsOneWidget);
    expect(find.textContaining('Tomar acción'), findsOneWidget);
    expect(find.textContaining('Gestionar'), findsWidgets);
    expect(find.text('Finanzas del mes'), findsNothing);
    expect(find.text('Notas recientes'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.info_outline_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tomar acción postpones overdue tasks by one week', (tester) async {
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final dueBefore = tasks.tasks.single.dueDate!;
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    final providers = <SingleChildWidget>[
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ];
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });

    await _pumpReview(tester, providers);

    await tester.tap(find.textContaining('Tomar acción'));
    await tester.pumpAndSettle();
    expect(find.text('Se aplicará a las 1 tareas de esta sección.'), findsOneWidget);
    expect(find.text('Completar ahora'), findsOneWidget);
    expect(find.text('Reprogramar para mañana'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Aplazar 1 semana'));
    await tester.pumpAndSettle();

    expect(
      tasks.tasks.single.dueDate!.difference(dueBefore).inDays,
      7,
    );
    expect(tasks.overdueTasks, isEmpty);
  });

  testWidgets('Tomar acción closes overdue tasks', (tester) async {
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    final providers = <SingleChildWidget>[
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ];
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });

    await _pumpReview(tester, providers);

    await tester.tap(find.textContaining('Tomar acción'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar / cerrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancelar / cerrar'));
    await tester.pumpAndSettle();

    expect(tasks.overdueTasks, isEmpty);
    expect(tasks.tasks.single.status, TaskStatus.cancelled);
  });

  testWidgets('Tomar acción completes overdue tasks', (tester) async {
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    await tester.tap(find.textContaining('Tomar acción'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completar ahora'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Completar ahora'));
    await tester.pumpAndSettle();

    expect(tasks.overdueTasks, isEmpty);
    expect(tasks.tasks.single.status, TaskStatus.completed);
    expect(tasks.tasks.single.completedAt, isNotNull);
  });

  testWidgets('Tomar acción reschedules overdue tasks for tomorrow', (
    tester,
  ) async {
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final dueBefore = tasks.tasks.single.dueDate!;
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    await tester.tap(find.textContaining('Tomar acción'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reprogramar para mañana'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Reprogramar para mañana'),
    );
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final tomorrow = DateTime(
      now.year,
      now.month,
      now.day + 1,
      dueBefore.hour,
      dueBefore.minute,
    );
    expect(tasks.overdueTasks, isEmpty);
    expect(tasks.tasks.single.dueDate, tomorrow);
  });

  testWidgets('projects without next step show a standard warning without an action',
      (tester) async {
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    expect(find.byType(SystemMessageCard), findsOneWidget);
    expect(
      tester.widget<SystemMessageCard>(find.byType(SystemMessageCard)).type,
      NotificationType.warning,
    );
    expect(find.text('+ Añadir paso'), findsNothing);
  });

  testWidgets('long press selects individual tasks and applies actions only to them',
      (tester) async {
    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(id: 't1', title: 'Primera', dueDate: addCalendarDays(now, -1), createdAt: now, updatedAt: now),
      Task(id: 't2', title: 'Segunda', dueDate: addCalendarDays(now, 1), createdAt: now, updatedAt: now),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    // Enter selection mode from the first task only.
    await tester.longPress(find.text('Primera'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.task_alt_rounded), findsOneWidget);

    // Apply "Completar ahora" to the single selected task.
    await tester.tap(find.byIcon(Icons.task_alt_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completar ahora'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Completar ahora'));
    await tester.pumpAndSettle();

    final first = tasks.tasks.firstWhere((t) => t.id == 't1');
    final second = tasks.tasks.firstWhere((t) => t.id == 't2');
    expect(first.status, TaskStatus.completed);
    expect(second.status, TaskStatus.pending);
  });

  testWidgets('selecting a project offers only the actions valid for projects',
      (tester) async {
    final now = DateTime.now();
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    await tester.scrollUntilVisible(find.text('Lanzamiento web'), 200);
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Lanzamiento web'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.task_alt_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Aplazar 1 semana'), findsWidgets);
    expect(find.text('Cancelar / cerrar'), findsOneWidget);
    expect(find.text('Completar ahora'), findsNothing);
    expect(find.text('Reprogramar para mañana'), findsNothing);

    await tester.tap(find.text('Aplazar 1 semana').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Aplazar 1 semana'));
    await tester.pumpAndSettle();

    final deadline = projects.activeProjects.single.deadline!;
    final daysAhead =
        DateTime(deadline.year, deadline.month, deadline.day)
            .difference(DateTime(now.year, now.month, now.day))
            .inDays;
    expect(daysAhead, 7);
  });

  testWidgets('due-this-week rows show warning icons and paginate by page',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      for (var i = 1; i <= 12; i++)
        Task(
          id: 't$i',
          title: 'Tarea $i',
          dueDate: DateTime(now.year, now.month, now.day + (i % 3), 23, 59),
          createdAt: now,
          updatedAt: now,
        ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    // Warning symbols on rows that need immediate attention.
    expect(find.byIcon(Icons.hourglass_bottom_rounded), findsWidgets);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNothing);    final todayChip = tester.widget<Container>(
      find.ancestor(
        of: find.text('Hoy'),
        matching: find.byType(Container),
      ).first,
    );
    expect(
      (todayChip.decoration! as BoxDecoration).color,
      BrainColors.of(tester.element(find.byType(WeeklyReviewScreen))).yellow
          .withValues(alpha: 0.14),
    );


    // Only one page of rows is built at a time.
    expect(find.text('Tarea 3'), findsOneWidget);
    expect(find.text('Tarea 1'), findsOneWidget);
    expect(find.text('Tarea 4'), findsNothing);
    expect(find.byType(PaginationControls), findsWidgets);

    // Move to the next page of the due-this-week section.
    final duePager = find.byType(PaginationControls);
    final nextTooltip = AppLocalizations.of(
      tester.element(duePager),
    ).nextPage;
    await tester.scrollUntilVisible(find.byTooltip(nextTooltip), 200);
    await tester.tap(find.byTooltip(nextTooltip));
    await tester.pumpAndSettle();

    expect(find.text('Tarea 4'), findsOneWidget);
    expect(find.text('Tarea 5'), findsOneWidget);
    expect(find.text('Tarea 3'), findsNothing);
  });

  testWidgets('overdue tasks sort oldest first and the sort button reverses it',
      (tester) async {
    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(id: 'recent', title: 'Reciente', dueDate: addCalendarDays(now, -2), createdAt: now, updatedAt: now),
      Task(id: 'oldest', title: 'Mas antigua', dueDate: addCalendarDays(now, -10), createdAt: now, updatedAt: now),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    final oldestTop = tester.getTopLeft(find.text('Mas antigua')).dy;
    final recentTop = tester.getTopLeft(find.text('Reciente')).dy;
    expect(oldestTop, lessThan(recentTop));

    final sortTooltip = AppLocalizations.of(
      tester.element(find.byType(WeeklyReviewScreen)),
    ).weeklyReviewSortNewestFirst;
    await tester.tap(find.byTooltip(sortTooltip));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Reciente')).dy,
      lessThan(tester.getTopLeft(find.text('Mas antigua')).dy),
    );
  });

  testWidgets('selection header sits below the app bar', (tester) async {
    final storage = await _seedStorage();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final events = EventsProvider(storage: storage);
    await events.loadEvents();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();
    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      settings.dispose();
    });
    await _pumpReview(tester, [
      _provider(tasks),
      _provider(projects),
      _provider(goals),
      _provider(events),
      _provider(settings),
    ]);

    await tester.longPress(find.text('Revisar contrato'));
    await tester.pumpAndSettle();

    expect(find.byType(SelectionHeader), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(AppBar)).dy,
      lessThan(tester.getTopLeft(find.byType(SelectionHeader)).dy),
    );
  });
}
