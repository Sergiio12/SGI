// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/project_rules.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';
import 'notes_provider.dart';
import 'tasks_provider.dart';

class ProjectsProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  final TasksProvider? _tasksProvider;
  final NotesProvider? _notesProvider;
  List<Project> _projects = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;

  /// Cleans links that live on records owned by other providers.
  Future<void> Function(String projectId)? onPermanentlyDeleted;
  bool _loadFailed = false;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  ProjectsProvider({
    required IStorageService storage,
    TasksProvider? tasksProvider,
    NotesProvider? notesProvider,
  }) : _storage = storage,
       _tasksProvider = tasksProvider,
       _notesProvider = notesProvider;

  List<Project>? __activeProjects;
  List<Project>? __pausedProjects;
  List<Project>? __completedProjects;
  List<Project>? __abandonedProjects;
  Map<String, Project>? __byId;

  List<Project> get projects => _projects;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Project> get activeProjects => __activeProjects ??= _projects
      .where((p) => p.status == ProjectStatus.active)
      .toList();
  List<Project> get pausedProjects => __pausedProjects ??= _projects
      .where((p) => p.status == ProjectStatus.paused)
      .toList();
  List<Project> get completedProjects => __completedProjects ??= _projects
      .where((p) => p.status == ProjectStatus.completed)
      .toList();
  List<Project> get abandonedProjects => __abandonedProjects ??= _projects
      .where((p) => p.status == ProjectStatus.abandoned)
      .toList();

  List<Project> getProjectsByGoal(String goalId) =>
      _projects.where((p) => p.goalIds.contains(goalId)).toList();

  Project? getProjectById(String id) {
    final byId = __byId ??= {
      for (final project in _projects) project.id: project,
    };
    return byId[id];
  }

  Future<void> loadProjects({bool force = false}) => runLoad(
    force: force,
    isLoaded: _isLoaded,
    load: () async {
      final generation = beginLoad();
      try {
        final projects = await _storage.loadProjects();
        if (!isCurrentLoad(generation)) return;
        var tagsMigrated = false;
        _projects = projects.map((project) {
          final migrated = migrateProjectTagIds(project.tags);
          if (listEquals(migrated, project.tags)) return project;
          tagsMigrated = true;
          return project.copyWith(tags: migrated, updatedAt: project.updatedAt);
        }).toList();
        if (tagsMigrated) {
          try {
            await _storage.saveProjects(_projects);
          } catch (error, stack) {
            // Keep the migrated ids in memory; the next normal save retries.
            AppLogger().warning(
              'ProjectsProvider: migrated project tags could not be persisted',
              error: error,
              stack: stack,
              category: LogCategory.provider,
              zone: LogZone.projects,
            );
          }
          if (!isCurrentLoad(generation)) return;
        }
        _markDirty();
        _isLoaded = true;
        _loadFailed = false;
        AppLogger().info(
          'ProjectsProvider: loaded ${_projects.length} projects',
          category: LogCategory.provider,
          zone: LogZone.projects,
        );
      } catch (e, st) {
        if (!isCurrentLoad(generation)) return;
        _isLoaded = false;
        _loadFailed = true;
        AppLogger().error(
          'ProjectsProvider: load failed',
          error: e,
          stack: st,
          category: LogCategory.provider,
          zone: LogZone.projects,
        );
      }
      if (isCurrentLoad(generation)) notifyListeners();
    },
  );

  void _markDirty() {
    __activeProjects = null;
    __pausedProjects = null;
    __completedProjects = null;
    __abandonedProjects = null;
    __byId = null;
  }

  void _notifyAndScheduleSave() {
    _markDirty();
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: 'ProjectsProvider', isLoaded: _isLoaded)) return;
      await _storage.saveProjects(_projects);
    });
  }

  Future<Result<Project>> addProject({
    required String title,
    String description = '',
    String emoji = '📁',
    int colorValue = 0xFF2196F3,
    ProjectStatus status = ProjectStatus.active,
    DateTime? startDate,
    DateTime? deadline,
    TaskPriority priority = TaskPriority.medium,
    String objective = '',
    List<String> goalIds = const [],
    List<String> taskIds = const [],
    List<String> noteIds = const [],
    List<String> tags = const [],
    List<String> areas = const [],
  }) async {
    if (!ensureLoaded(who: 'ProjectsProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'PROJECTS_NOT_LOADED',
        ),
      );
    }
    Project? project;
    try {
      final now = DateTime.now();
      project = Project(
        id: _uuid.v4(),
        title: title,
        description: description,
        emoji: emoji,
        colorValue: colorValue,
        status: status,
        startDate: startDate ?? now,
        deadline: deadline,
        priority: priority,
        objective: objective,
        goalIds: goalIds,
        taskIds: taskIds,
        noteIds: noteIds,
        tags: tags,
        areas: areas,
        createdAt: now,
        updatedAt: now,
      );
      _projects.add(project);
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(project);
    } catch (e, s) {
      if (project != null) {
        _projects.removeWhere((item) => item.id == project!.id);
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ProjectsProvider: create rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
        }
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorProjectCreate,
        code: 'ADD_PROJECT',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<bool> updateProject(Project project) async {
    try {
      final index = _projects.indexWhere((p) => p.id == project.id);
      if (index == -1) return false;
      final previous = _projects[index];
      _projects[index] = project;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (error, stack) {
        _projects[index] = previous;
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ProjectsProvider: update rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
        }
        AppLogger().error(
          'ProjectsProvider: project update persistence failed',
          error: error,
          stack: stack,
          category: LogCategory.provider,
          zone: LogZone.projects,
        );
        showErrorDialog(currentLocalizations().notificationErrorProjectUpdate);
        return false;
      }
      AppLogger().info(
        'ProjectsProvider: project updated: ${project.id}',
        category: LogCategory.provider,
        zone: LogZone.projects,
      );
      return true;
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorProjectUpdate,
        code: 'UPDATE_PROJECT',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorProjectUpdate);
      return false;
    }
  }

  /// Keeps every project's task/note list in sync when a task or note moves.
  ///
  /// A task or note belongs to at most one project, so linking it to
  /// [projectId] also removes its id from every other project's list. The
  /// whole change is saved once; a failure leaves all lists untouched.
  Future<void> syncItemLink({
    required String projectId,
    String? taskId,
    String? noteId,
    bool linked = true,
  }) async {
    if (!_isLoaded) return;
    if (taskId == null && noteId == null) return;

    final previous = List<Project>.from(_projects);
    var changed = false;
    _projects = _projects.map((project) {
      final taskIds = List<String>.from(project.taskIds);
      final noteIds = List<String>.from(project.noteIds);
      var projectChanged = false;

      if (taskId != null) {
        final shouldContain = linked && project.id == projectId;
        final contains = taskIds.contains(taskId);
        if (shouldContain && !contains) {
          taskIds.add(taskId);
          projectChanged = true;
        } else if (!shouldContain && contains) {
          taskIds.remove(taskId);
          projectChanged = true;
        }
      }
      if (noteId != null) {
        final shouldContain = linked && project.id == projectId;
        final contains = noteIds.contains(noteId);
        if (shouldContain && !contains) {
          noteIds.add(noteId);
          projectChanged = true;
        } else if (!shouldContain && contains) {
          noteIds.remove(noteId);
          projectChanged = true;
        }
      }
      if (!projectChanged) return project;
      changed = true;
      return project.copyWith(taskIds: taskIds, noteIds: noteIds);
    }).toList();

    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _projects = previous;
      _notifyAndScheduleSave();
      AppLogger().error(
        'ProjectsProvider: item link update could not be persisted',
        category: LogCategory.provider,
        zone: LogZone.projects,
        error: error,
        stack: stack,
      );
      rethrow;
    }
  }

  /// Moves several task/note ids into or out of projects in one save.
  ///
  /// [linked*] ids are added to [projectId] and removed from every other
  /// project; [unlinked*] ids are removed from every project. Kept separate
  /// from [syncItemLink] because project-detail saves can change many items.
  Future<bool> applyItemLinkChanges({
    required String projectId,
    Iterable<String> linkedTaskIds = const [],
    Iterable<String> unlinkedTaskIds = const [],
    Iterable<String> linkedNoteIds = const [],
    Iterable<String> unlinkedNoteIds = const [],
  }) async {
    if (!_isLoaded) return false;
    final linkedTasks = linkedTaskIds.toSet();
    final unlinkedTasks = unlinkedTaskIds.toSet();
    final linkedNotes = linkedNoteIds.toSet();
    final unlinkedNotes = unlinkedNoteIds.toSet();
    if (linkedTasks.isEmpty &&
        unlinkedTasks.isEmpty &&
        linkedNotes.isEmpty &&
        unlinkedNotes.isEmpty) {
      return true;
    }

    final previous = List<Project>.from(_projects);
    var changed = false;
    _projects = _projects.map((project) {
      final taskIds = List<String>.from(project.taskIds);
      final noteIds = List<String>.from(project.noteIds);
      taskIds.removeWhere(unlinkedTasks.contains);
      noteIds.removeWhere(unlinkedNotes.contains);
      if (project.id == projectId) {
        for (final id in linkedTasks) {
          if (!taskIds.contains(id)) taskIds.add(id);
        }
        for (final id in linkedNotes) {
          if (!noteIds.contains(id)) noteIds.add(id);
        }
      } else {
        taskIds.removeWhere(linkedTasks.contains);
        noteIds.removeWhere(linkedNotes.contains);
      }
      if (listEquals(taskIds, project.taskIds) &&
          listEquals(noteIds, project.noteIds)) {
        return project;
      }
      changed = true;
      return project.copyWith(taskIds: taskIds, noteIds: noteIds);
    }).toList();

    if (!changed) return true;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _projects = previous;
      _notifyAndScheduleSave();
      AppLogger().error(
        'ProjectsProvider: batch link update could not be persisted',
        category: LogCategory.provider,
        zone: LogZone.projects,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  /// Adds or removes a goal id on one project. Goals may belong to several
  /// projects, so unlike tasks and notes this never touches other projects.
  Future<void> syncGoalLink({
    required String projectId,
    required String goalId,
    bool linked = true,
  }) async {
    final project = getProjectById(projectId);
    if (project == null) return;
    final goalIds = List<String>.from(project.goalIds);
    final contains = goalIds.contains(goalId);
    if (linked == contains) return;
    if (linked) {
      goalIds.add(goalId);
    } else {
      goalIds.remove(goalId);
    }
    await updateProject(project.copyWith(goalIds: goalIds));
  }

  /// Removes a reverse link after the other record was permanently deleted.
  Future<void> clearTaskLink(String taskId) => _clearLink(
    id: taskId,
    links: (project) => project.taskIds,
    replace: (project, ids) => project.copyWith(taskIds: ids),
  );

  Future<void> clearNoteLink(String noteId) => _clearLink(
    id: noteId,
    links: (project) => project.noteIds,
    replace: (project, ids) => project.copyWith(noteIds: ids),
  );

  Future<void> clearGoalLink(String goalId) => _clearLink(
    id: goalId,
    links: (project) => project.goalIds,
    replace: (project, ids) => project.copyWith(goalIds: ids),
  );

  Future<void> clearTag(String tagId) => _clearLink(
    id: tagId,
    links: (project) => project.tags,
    replace: (project, ids) => project.copyWith(tags: ids),
  );

  Future<void> _clearLink({
    required String id,
    required List<String> Function(Project) links,
    required Project Function(Project, List<String>) replace,
  }) async {
    if (!_isLoaded) return;
    var changed = false;
    _projects = _projects.map((project) {
      final current = links(project);
      if (!current.contains(id)) return project;
      changed = true;
      return replace(
        project,
        List<String>.from(current)..remove(id),
      ).copyWith(updatedAt: project.updatedAt);
    }).toList();
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'ProjectsProvider: could not persist a deleted-record link cleanup',
        category: LogCategory.provider,
        zone: LogZone.projects,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> toggleFavorite(String projectId) async {
    try {
      final index = _projects.indexWhere((p) => p.id == projectId);
      if (index != -1) {
        final project = _projects[index];
        _projects[index] = project.copyWith(
          isFavorite: !project.isFavorite,
          // Favouriting is metadata; it must not reorder "Updated".
          updatedAt: project.updatedAt,
        );
        _notifyAndScheduleSave();
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorProjectFavorite,
        code: 'TOGGLE_FAVORITE_PROJECT',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorProjectFavorite);
    }
  }

  Future<bool> batchDelete(List<String> projectIds) async {
    try {
      final ids = projectIds.toSet();
      final selected = _projects
          .where((project) => ids.contains(project.id))
          .toList();
      if (selected.isEmpty) return false;

      final trash = await _storage.loadTrashProjects();
      for (final project in selected) {
        if (!trash.any((item) => item.id == project.id)) {
          trash.add(
            project.copyWith(
              updatedAt: project.updatedAt,
              deletedAt: DateTime.now(),
            ),
          );
        }
      }
      // Pending edits must reach disk before the move: the full-list save
      // deletes documents missing from its list, so if it ran during the trash
      // write it would destroy the active document before the recoverable
      // copy exists.
      await _saveDebouncer.flush();
      final previousProjects = List<Project>.from(_projects);
      // Remove the live entries before the trash write so a queued full-list
      // save cannot recreate them while they are being moved.
      _projects.removeWhere((project) => ids.contains(project.id));
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashProjects(trash);
      } catch (_) {
        _projects = previousProjects;
        _markDirty();
        notifyListeners();
        try {
          await _storage.saveProjects(_projects);
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ProjectsProvider: batch delete rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
        }
        rethrow;
      }
      HapticHelper.medium();
      AppLogger().info(
        'ProjectsProvider: moved ${selected.length} project(s) to trash',
        category: LogCategory.provider,
        zone: LogZone.projects,
      );
      return true;
    } catch (error, stack) {
      AppLogger().error(
        'ProjectsProvider: batch deletion failed',
        category: LogCategory.provider,
        zone: LogZone.projects,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorProjectDelete);
      return false;
    }
  }

  Future<bool> deleteProject(String projectId) async {
    try {
      final index = _projects.indexWhere((project) => project.id == projectId);
      if (index == -1) return false;
      final project = _projects[index];
      final trash = await _storage.loadTrashProjects();
      if (!trash.any((item) => item.id == projectId)) {
        trash.add(
          project.copyWith(
            updatedAt: project.updatedAt,
            deletedAt: DateTime.now(),
          ),
        );
      }
      // Pending edits must reach disk before the move: the full-list save
      // deletes documents missing from its list, so if it ran during the trash
      // write it would destroy the active document before the recoverable
      // copy exists.
      await _saveDebouncer.flush();

      final previousProjects = List<Project>.from(_projects);
      // Remove the live entry before the trash write so a queued full-list save
      // cannot recreate it while it is being moved.
      _projects.removeWhere((item) => item.id == projectId);
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashProjects(trash);
      } catch (_) {
        _projects = previousProjects;
        _markDirty();
        notifyListeners();
        try {
          await _storage.saveProjects(_projects);
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ProjectsProvider: delete rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
        }
        rethrow;
      }
      HapticHelper.medium();
      AppLogger().info(
        'ProjectsProvider: project moved to trash: $projectId',
        category: LogCategory.provider,
        zone: LogZone.projects,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorProjectDelete,
        code: 'DELETE_PROJECT',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'ProjectsProvider: project deletion failed',
        category: LogCategory.provider,
        zone: LogZone.projects,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorProjectDelete);
      return false;
    }
  }

  Future<bool> restoreProject(String projectId) async {
    try {
      final trash = await _storage.loadTrashProjects();
      final index = trash.indexWhere((project) => project.id == projectId);
      if (index == -1) return false;

      final project = trash[index];
      await _storage.restoreDocumentFromTrash(
        projectId,
        expectedType: 'project',
      );
      if (!_projects.any((item) => item.id == projectId)) {
        _projects.add(
          project.copyWith(updatedAt: project.updatedAt, clearDeletedAt: true),
        );
      }
      _markDirty();
      notifyListeners();
      HapticHelper.light();
      AppLogger().info(
        'ProjectsProvider: project restored: $projectId',
        category: LogCategory.provider,
        zone: LogZone.projects,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorProjectRestore,
        code: 'RESTORE_PROJECT',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'ProjectsProvider: project restore failed',
        category: LogCategory.provider,
        zone: LogZone.projects,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorProjectRestore);
      return false;
    }
  }

  Future<bool> permanentDeleteProject(String projectId) async {
    List<Task>? taskTrashSnapshot;
    List<Task> detachedActiveTasks = const [];
    var taskTrashWriteAttempted = false;

    try {
      final projectTrash = await _storage.loadTrashProjects();
      if (!projectTrash.any((project) => project.id == projectId)) return false;

      final tasksProvider = _tasksProvider;
      if (tasksProvider != null) {
        final detached = await tasksProvider.detachTasksFromProject(projectId);
        if (detached == null) return false;
        detachedActiveTasks = detached;
      } else {
        final storedTasks = await _storage.loadTasks();
        if (storedTasks.any((task) => task.projectId == projectId)) {
          AppLogger().warning(
            'ProjectsProvider: cannot permanently delete a project with linked tasks until TasksProvider is bound',
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
          showErrorDialog(
            currentLocalizations().notificationErrorProjectPermanentDelete,
          );
          return false;
        }
      }

      final trashTasks = await _storage.loadTrashTasks();
      if (trashTasks.any((task) => task.projectId == projectId)) {
        taskTrashSnapshot = List<Task>.from(trashTasks);
        final detachedTrashTasks = trashTasks
            .map(
              (task) => task.projectId == projectId
                  ? task.copyWith(clearProjectId: true)
                  : task,
            )
            .toList();
        taskTrashWriteAttempted = true;
        await _storage.saveTrashTasks(detachedTrashTasks);
      }

      await _storage.deleteTrashDocument(projectId);
      await _notesProvider?.clearProjectLinks(projectId);
      try {
        await onPermanentlyDeleted?.call(projectId);
      } catch (error, stack) {
        AppLogger().warning(
          'ProjectsProvider: permanent-delete link cleanup failed',
          category: LogCategory.provider,
          zone: LogZone.projects,
          error: error,
          stack: stack,
        );
      }
      return true;
    } catch (error, stack) {
      if (taskTrashWriteAttempted && taskTrashSnapshot != null) {
        try {
          await _storage.saveTrashTasks(taskTrashSnapshot);
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'ProjectsProvider: trashed-task unlink rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
        }
      }

      if (detachedActiveTasks.isNotEmpty) {
        final tasksProvider = _tasksProvider;
        final restored =
            tasksProvider != null &&
            await tasksProvider.restoreProjectTaskAssociations(
              detachedActiveTasks,
            );
        if (!restored) {
          AppLogger().error(
            'ProjectsProvider: active-task project associations could not be restored',
            category: LogCategory.provider,
            zone: LogZone.projects,
          );
        }
      }

      AppException(
        message: currentLocalizations().notificationErrorProjectPermanentDelete,
        code: 'PERM_DELETE_PROJECT',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'ProjectsProvider: permanent project deletion failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.projects,
      );
      showErrorDialog(
        currentLocalizations().notificationErrorProjectPermanentDelete,
      );
      return false;
    }
  }

  /// Adds a project whose complete document bundle has already been committed
  /// by the storage transaction. This deliberately does not schedule another
  /// persistence pass that could race against the transaction.
  void addPersistedProject(Project project) {
    if (!_isLoaded) {
      throw StateError(
        'Projects must be loaded before adding a persisted project.',
      );
    }
    if (_projects.any((existing) => existing.id == project.id)) {
      throw StateError('Project already exists in provider state.');
    }
    _projects.add(project);
    _markDirty();
    notifyListeners();
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _saveDebouncer.dispose();
    super.dispose();
  }
}
