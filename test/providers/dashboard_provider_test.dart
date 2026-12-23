// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/dashboard_provider.dart';
import 'package:second_brain/providers/goals_provider.dart';
import 'package:second_brain/providers/notes_provider.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import '../helpers/mock_storage_service.dart';

void main() {
  test('daily completion counts stay correct with a single pass', () async {
    final now = DateTime.now();
    final storage = MockStorageService();
    await storage.saveTasks([
      Task(
        id: 'today',
        title: 'Today',
        status: TaskStatus.completed,
        completedAt: now,
        dueDate: now,
        createdAt: now,
        updatedAt: now,
      ),
      Task(
        id: 'three-days-ago',
        title: 'Three days ago',
        status: TaskStatus.completed,
        completedAt: DateTime(now.year, now.month, now.day - 3, 12),
        createdAt: now,
        updatedAt: now,
      ),
      Task(
        id: 'too-old',
        title: 'Too old',
        status: TaskStatus.completed,
        completedAt: DateTime(now.year, now.month, now.day - 40, 12),
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    final tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    final projects = ProjectsProvider(storage: storage);
    final notes = NotesProvider(storage: storage);
    final goals = GoalsProvider(storage: storage);
    final dashboard = DashboardProvider(
      tasksProvider: tasks,
      projectsProvider: projects,
      notesProvider: notes,
      goalsProvider: goals,
    );
    addTearDown(dashboard.dispose);
    addTearDown(tasks.dispose);
    addTearDown(projects.dispose);
    addTearDown(notes.dispose);
    addTearDown(goals.dispose);

    final data = dashboard.data;

    expect(data.last28Counts.last, 1);
    expect(data.last28Counts[24], 1);
    expect(data.last28Counts.reduce((a, b) => a + b), 2);
    expect(data.completedUpcomingTasks, 1);
    expect(data.totalUpcomingTasks, 1);
  });
}
