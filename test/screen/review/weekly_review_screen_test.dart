// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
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

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('weekly review summarises overdue work and linked modules', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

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

    addTearDown(() {
      tasks.dispose();
      projects.dispose();
      goals.dispose();
      events.dispose();
      notes.dispose();
      finance.dispose();
      settings.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<EventsProvider>.value(value: events),
          ChangeNotifierProvider<NotesProvider>.value(value: notes),
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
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
    expect(find.text('Finanzas del mes'), findsOneWidget);
    expect(find.text('Notas recientes'), findsOneWidget);
  });
}
