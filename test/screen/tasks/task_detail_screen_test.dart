// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/screen/tasks/task_detail_screen.dart';

import '../../helpers/mock_storage_service.dart';

void main() {
  testWidgets('saving a task keeps its recurrence weekdays', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final now = DateTime(2026, 10, 6, 9);
    await storage.saveTasks([
      Task(
        id: 'task-1',
        title: 'Weekly task',
        dueDate: now,
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          daysOfWeek: [DateTime.monday, DateTime.wednesday],
        ),
        recurrenceAnchor: now,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    await projects.loadProjects();
    final tags = TagsProvider(storage: storage);
    await tags.loadTags();
    final notes = NotesProvider(storage: storage);
    await notes.loadNotes();
    final goals = GoalsProvider(storage: storage);
    await goals.loadGoals();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TasksProvider>.value(value: tasks),
          ChangeNotifierProvider<ProjectsProvider>.value(value: projects),
          ChangeNotifierProvider<TagsProvider>.value(value: tags),
          ChangeNotifierProvider<NotesProvider>.value(value: notes),
          ChangeNotifierProvider<GoalsProvider>.value(value: goals),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: BrainTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const TaskDetailScreen(taskId: 'task-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(tasks.getTaskById('task-1')?.recurrence?.daysOfWeek, [
      DateTime.monday,
      DateTime.wednesday,
    ]);

    await tester.pumpWidget(const SizedBox.shrink());
    goals.dispose();
    notes.dispose();
    tags.dispose();
    projects.dispose();
    tasks.dispose();
  });
}
