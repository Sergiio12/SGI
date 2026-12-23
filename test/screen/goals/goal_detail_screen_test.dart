// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/goals/goal_detail_screen.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('the goal tag combo creates and selects goal tags', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    await storage.saveTags([
      const Tag(
        id: 'health',
        name: 'Salud',
        color: Colors.green,
        type: TagType.goal,
      ),
      const Tag(
        id: 'ideas',
        name: 'Ideas',
        color: Colors.amber,
        type: TagType.note,
      ),
    ]);
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final tags = TagsProvider(storage: storage);
    await tags.loadTags();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const GoalDetailScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final combo = find.byKey(const ValueKey('goal-tags-combo'));
    expect(combo, findsOneWidget);
    expect(
      find.descendant(of: combo, matching: find.text('Añadir etiqueta...')),
      findsOneWidget,
    );

    await tester.tap(combo);
    await tester.pumpAndSettle();

    expect(find.text('Salud'), findsOneWidget);
    expect(find.text('Ideas'), findsNothing);

    await tester.tap(find.text('Salud'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();

    expect(find.text('Salud'), findsOneWidget);

    await tester.tap(combo);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Bienestar');
    await tester.tap(find.bySemanticsLabel('Añadir etiqueta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Bienestar'), findsOneWidget);
    expect(
      tags.tags.any(
        (tag) => tag.name == 'Bienestar' && tag.type == TagType.goal,
      ),
      isTrue,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    tags.dispose();
    projects.dispose();
    goals.dispose();
  });

  testWidgets('the progress sheet saves an exact value', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveGoals([
      Goal(
        id: 'g1',
        title: 'Publicar la versión',
        horizon: GoalHorizon.quarterly,
        metricLabel: 'Capítulos',
        targetValue: 100,
        currentValue: 40,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final tags = TagsProvider(storage: storage);
    await tags.loadTags();
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final notes = NotesProvider(storage: storage);
    await notes.loadNotes();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<NotesProvider>.value(value: notes),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const GoalDetailScreen(goalId: 'g1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Periodo actual'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Actualizar progreso'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    expect(goals.getGoalById('g1')?.currentValue, 100);

    await tester.pumpWidget(const SizedBox.shrink());
    notes.dispose();
    tasks.dispose();
    tags.dispose();
    projects.dispose();
    goals.dispose();
  });
}
