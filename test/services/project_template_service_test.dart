// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations_en.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/project_template.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/services/project_template_service.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  test('built-in templates contain unique projects, tags, tasks and milestones', () {
    final l10n = AppLocalizationsEn();
    final ids = builtInProjectTemplates.map((template) => template.id).toSet();

    expect(ids, hasLength(builtInProjectTemplates.length));
    for (final template in builtInProjectTemplates) {
      expect(template.localizedName(l10n), isNotEmpty);
      expect(template.localizedObjective(l10n), isNotEmpty);
      expect(template.localizedTagName(l10n), isNotEmpty);
      expect(template.stableTagIds, isNotEmpty);
      expect(template.tasks, isNotEmpty);
      expect(
        template.tasks.where((task) => task.isMilestone),
        hasLength(1),
      );
    }
  });

  test('creates a localized project with tagged tasks and a milestone', () async {
    final l10n = AppLocalizationsEn();
    final storage = MockStorageService();
    final projects = ProjectsProvider(storage: storage);
    final tasks = TasksProvider(storage: storage);
    await projects.loadProjects();
    await tasks.loadTasks();

    final created = await ProjectTemplateService(
      storage: storage,
      projects: projects,
      tasks: tasks,
    ).createProject(
      template: builtInProjectTemplates.first,
      l10n: l10n,
      title: 'Launch Q4',
      description: 'Release the new product.',
      objective: builtInProjectTemplates.first.localizedObjective(l10n),
      emoji: builtInProjectTemplates.first.emoji,
      colorValue: builtInProjectTemplates.first.colorValue,
      status: ProjectStatus.active,
      priority: TaskPriority.high,
      startDate: DateTime(2026, 10, 6),
      deadline: null,
      goalIds: const ['goal-1'],
      linkedTaskIds: const [],
      noteIds: const [],
    );

    final persistedProject = (await storage.loadProjects()).single;
    final persistedTasks = await storage.loadTasks();
    expect(persistedProject.id, created.id);
    expect(persistedProject.goalIds, ['goal-1']);
    expect(persistedProject.tags, ['project_launch']);
    expect(persistedProject.taskIds, hasLength(3));
    expect(persistedTasks, hasLength(3));
    expect(persistedTasks.every((task) => task.projectId == created.id), isTrue);
    expect(persistedTasks.where((task) => task.isMilestone), hasLength(1));
    expect(projects.getProjectById(created.id), isNotNull);
    expect(tasks.tasks, hasLength(3));
  });
}
