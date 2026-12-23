// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../models/project.dart';
import '../models/project_template.dart';
import '../models/tag.dart';
import '../models/task.dart';
import '../providers/projects_provider.dart';
import '../providers/tags_provider.dart';
import '../providers/tasks_provider.dart';
import 'interfaces/storage_service_interface.dart';

/// Coordinates creation of a project template with its initial task bundle.
/// Existing provider saves are flushed before the transaction, then the
/// providers are updated only after storage reports a complete commit.
class ProjectTemplateService {
  ProjectTemplateService({
    required IStorageService storage,
    required ProjectsProvider projects,
    required TasksProvider tasks,
    TagsProvider? tagsProvider,
  })  : _storage = storage,
        _projects = projects,
        _tasks = tasks,
        _tagsProvider = tagsProvider;

  final IStorageService _storage;
  final ProjectsProvider _projects;
  final TasksProvider _tasks;
  final TagsProvider? _tagsProvider;
  final Uuid _uuid = const Uuid();

  Future<Project> createProject({
    required ProjectTemplate template,
    required AppLocalizations l10n,
    required String title,
    required String description,
    required String objective,
    required String emoji,
    required int colorValue,
    required ProjectStatus status,
    required TaskPriority priority,
    required DateTime startDate,
    required DateTime? deadline,
    required List<String> goalIds,
    required List<String> linkedTaskIds,
    required List<String> noteIds,
    List<String> tags = const [],
  }) async {
    if (!_projects.isLoaded || !_tasks.isLoaded) {
      throw StateError('Project and task data must be loaded before creation.');
    }
    if (title.trim().isEmpty || template.tasks.isEmpty) {
      throw ArgumentError('A project template requires a title and tasks.');
    }

    final tagIds = tags.isEmpty ? template.stableTagIds : tags;
    final tagsProvider = _tagsProvider;
    if (tagsProvider != null) {
      if (!tagsProvider.isLoaded) await tagsProvider.loadTags();
      if (!tagsProvider.isLoaded) {
        throw StateError('Tags must be loaded before creating a project.');
      }
      await tagsProvider.ensureTag(
        id: template.tagId,
        name: template.localizedTagName(l10n),
        colorValue: template.colorValue,
        type: TagType.project,
      );
    }

    await _projects.flush();
    await _tasks.flush();

    final now = DateTime.now();
    final projectId = _uuid.v4();
    final initialTasks = template.tasks
        .map((definition) => Task(
              id: _uuid.v4(),
              title: definition.localizedTitle(l10n),
              priority: priority,
              status: TaskStatus.pending,
              projectId: projectId,
              isMilestone: definition.isMilestone,
              createdAt: now,
              updatedAt: now,
            ))
        .toList(growable: false);
    final taskIds = <String>{
      ...linkedTaskIds,
      ...initialTasks.map((task) => task.id),
    };
    if (taskIds.length != linkedTaskIds.length + initialTasks.length) {
      throw ArgumentError('Project task links must be unique.');
    }
    if (_projects.getProjectById(projectId) != null ||
        initialTasks.any((task) => _tasks.getTaskById(task.id) != null)) {
      throw StateError('Generated project bundle identifiers already exist.');
    }

    final project = Project(
      id: projectId,
      title: title.trim(),
      description: description.trim(),
      objective: objective.trim(),
      emoji: emoji,
      colorValue: colorValue,
      status: status,
      priority: priority,
      startDate: startDate,
      deadline: deadline,
      goalIds: List.unmodifiable(goalIds),
      taskIds: List.unmodifiable(taskIds),
      noteIds: List.unmodifiable(noteIds),
      tags: List.unmodifiable(tagIds),
      createdAt: now,
      updatedAt: now,
    );

    await _storage.saveProjectBundleAtomically(project, initialTasks);
    _tasks.addPersistedTasks(initialTasks);
    _projects.addPersistedProject(project);
    return project;
  }
}
