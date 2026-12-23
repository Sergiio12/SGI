// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations_es.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/project_template.dart';
import 'package:second_brain/models/tag.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/projects_provider.dart';
import 'package:second_brain/providers/tags_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';
import 'package:second_brain/services/project_template_service.dart';

import '../helpers/mock_storage_service.dart';

class _FailingBundleStorage extends MockStorageService {
  @override
  Future<void> saveProjectBundleAtomically(
    Project project,
    List<Task> tasks,
  ) async {
    throw StateError('disk full');
  }
}

void main() {
  test('template creation stores a stable tag id and resolves its catalog tag', () async {
    final l10n = AppLocalizationsEs();
    final storage = MockStorageService();
    await storage.saveTags([
      const Tag(
        id: 'note-tag',
        name: 'Nota',
        color: Colors.blue,
        type: TagType.note,
      ),
    ]);
    final projects = ProjectsProvider(storage: storage);
    final tasks = TasksProvider(storage: storage);
    final tags = TagsProvider(storage: storage);
    await projects.loadProjects();
    await tasks.loadTasks();
    await tags.loadTags();

    final template = builtInProjectTemplates.first;
    final created = await ProjectTemplateService(
      storage: storage,
      projects: projects,
      tasks: tasks,
      tagsProvider: tags,
    ).createProject(
      template: template,
      l10n: l10n,
      title: 'Lanzamiento',
      description: '',
      objective: template.localizedObjective(l10n),
      emoji: template.emoji,
      colorValue: template.colorValue,
      status: ProjectStatus.active,
      priority: TaskPriority.medium,
      startDate: DateTime(2026, 12, 16),
      deadline: null,
      goalIds: const [],
      linkedTaskIds: const [],
      noteIds: const [],
    );

    expect(created.tags, ['project_launch']);
    expect(tags.getById('project_launch')?.type, TagType.project);
    expect(tags.getById('project_launch')?.name, 'Lanzamiento');
    expect((await storage.loadProjects()).single.tags, ['project_launch']);
    expect((await storage.loadTags()).any((tag) => tag.id == 'project_launch'), isTrue);
  });

  test('template creation stays atomic when the bundle cannot be saved', () async {
    final l10n = AppLocalizationsEs();
    final storage = _FailingBundleStorage();
    final projects = ProjectsProvider(storage: storage);
    final tasks = TasksProvider(storage: storage);
    final tags = TagsProvider(storage: storage);
    await projects.loadProjects();
    await tasks.loadTasks();
    await tags.loadTags();

    final template = builtInProjectTemplates.first;
    await expectLater(
      ProjectTemplateService(
        storage: storage,
        projects: projects,
        tasks: tasks,
        tagsProvider: tags,
      ).createProject(
        template: template,
        l10n: l10n,
        title: 'No debe quedar',
        description: '',
        objective: template.localizedObjective(l10n),
        emoji: template.emoji,
        colorValue: template.colorValue,
        status: ProjectStatus.active,
        priority: TaskPriority.medium,
        startDate: DateTime(2026, 12, 16),
        deadline: null,
        goalIds: const [],
        linkedTaskIds: const [],
        noteIds: const [],
      ),
      throwsA(isA<StateError>()),
    );
    expect(projects.projects, isEmpty);
    expect(tasks.tasks, isEmpty);
    expect(await storage.loadProjects(), isEmpty);
    expect(await storage.loadTasks(), isEmpty);
  });
}
