// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/goals/goals_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('the goals dashboard shows the featured goal and its tasks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveGoals([
      Goal(
        id: 'g1',
        title: 'Terminar el módulo de proyectos',
        description: 'Avanzar en el curso y completar los ejercicios.',
        horizon: GoalHorizon.quarterly,
        currentValue: 80,
        targetValue: 100,
        tags: const ['health'],
        isFavorite: true,
        createdAt: now,
        updatedAt: now,
      ),
      Goal(
        id: 'g2',
        title: 'Leer 30 minutos',
        horizon: GoalHorizon.quarterly,
        currentValue: 20,
        targetValue: 100,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    await storage.saveTags([
      Tag(id: 'health', name: 'Salud', color: Colors.green, type: TagType.goal),
    ]);
    await storage.saveTasks([
      Task(
        id: 't1',
        title: 'Ver el vídeo introductorio',
        status: TaskStatus.completed,
        linkedGoalIds: const ['g1'],
        createdAt: now,
        updatedAt: now,
      ),
      Task(
        id: 't2',
        title: 'Realizar el examen final',
        linkedGoalIds: const ['g1'],
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final tags = TagsProvider(storage: storage);
    await tags.loadTags();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GoalsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Objetivo principal'), findsOneWidget);
    expect(find.text('Terminar el módulo de proyectos'), findsOneWidget);
    expect(find.text('Leer 30 minutos'), findsOneWidget);
    expect(find.text('Salud'), findsOneWidget);
    expect(find.text('Ver el vídeo introductorio'), findsOneWidget);
    expect(find.text('Realizar el examen final'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('goal-task-toggle-t2')));
    await tester.pumpAndSettle();

    expect(tasks.getTaskById('t2')?.status, TaskStatus.completed);

    await tester.tap(find.text('Mensual'));
    await tester.pumpAndSettle();

    expect(find.text('Aún no hay objetivos en este periodo'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    settings.dispose();
    tags.dispose();
    tasks.dispose();
    projects.dispose();
    goals.dispose();
  });
}
