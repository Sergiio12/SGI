// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../models/recurrence_rule.dart';
import '../models/task.dart';
import '../services/notification_service.dart';
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/haptic_helper.dart';
import '../utils/localization.dart';
import '../utils/load_guard.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';

class TasksProvider extends ChangeNotifier with LoadGuard {
  final IStorageService _storage;
  final DateTime Function() _now;
  List<Task> _tasks = [];
  final _uuid = const Uuid();
  bool _isLoaded = false;
  bool _loadFailed = false;
  Future<void>? _loadInFlight;
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));

  /// Cleans reverse links after a task leaves the trash for good.
  Future<void> Function(String taskId)? onPermanentlyDeleted;

  /// Keeps the project's task id list in sync for every creation path.
  Future<void> Function(String projectId, String taskId)? onTaskLinkedToProject;

  TasksProvider({required IStorageService storage, DateTime Function()? clock})
    : _storage = storage,
      _now = clock ?? DateTime.now;

  List<Task>? __todoTasks;
  List<Task>? __inProgressTasks;
  List<Task>? __doneTasks;
  List<Task>? __urgentTasks;
  List<Task>? __todayTasks;
  List<Task>? __focusTasks;
  List<Task>? __cancelledTasks;
  Map<String, Task>? __byId;
  Map<String, ({int total, int completed})>? __projectTaskCounts;
  String? _cacheDayKey;
  Timer? _dayRolloverTimer;

  List<Task> get tasks => _tasks;
  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<Task> get todoTasks => __todoTasks ??= _tasks
      .where((t) => t.status == TaskStatus.pending)
      .toList();
  List<Task> get inProgressTasks => __inProgressTasks ??= _tasks
      .where((t) => t.status == TaskStatus.inProgress)
      .toList();
  List<Task> get doneTasks => __doneTasks ??= _tasks
      .where((t) => t.status == TaskStatus.completed)
      .toList();
  List<Task> get overdueTasks {
    _ensureDayCaches();
    // Do not cache this one: whether a task is overdue depends on the current
    // time, so a cache built at 09:59 would hide a 10:00 deadline until the
    // next mutation or the next calendar day.
    final now = _now();
    return _tasks.where((t) => t.isOverdueAt(now)).toList();
  }

  List<Task> get urgentTasks => __urgentTasks ??= _tasks
      .where((t) => t.priority == TaskPriority.urgent && t.isActive)
      .toList();

  List<Task> get todayTasks {
    _ensureDayCaches();
    if (__todayTasks != null) return __todayTasks!;
    final now = _now();
    __todayTasks = _tasks.where((t) {
      final dueDate = t.dueDate;
      return dueDate != null &&
          dueDate.year == now.year &&
          dueDate.month == now.month &&
          dueDate.day == now.day &&
          t.isActive;
    }).toList();
    return __todayTasks!;
  }

  List<Task> get focusTasks {
    _ensureDayCaches();
    if (__focusTasks != null) return __focusTasks!;
    final now = _now();
    final nextWeek = now.add(const Duration(days: 7));
    __focusTasks = _tasks.where((task) {
      if (!task.isActive) return false;
      if (task.status == TaskStatus.inProgress) return true;
      if (task.priority == TaskPriority.urgent) return true;
      if (task.priority == TaskPriority.high &&
          task.dueDate != null &&
          task.dueDate!.isBefore(nextWeek)) {
        return true;
      }
      return false;
    }).toList();
    __focusTasks!.sort((a, b) {
      final priorityCompare = b.priority.index.compareTo(a.priority.index);
      if (priorityCompare != 0) return priorityCompare;
      return (a.dueDate ?? DateTime(9999)).compareTo(
        b.dueDate ?? DateTime(9999),
      );
    });
    return __focusTasks!;
  }

  List<Task> get cancelledTasks => __cancelledTasks ??= _tasks
      .where((t) => t.status == TaskStatus.cancelled)
      .toList();

  Future<void> loadTasks({bool force = false}) {
    if (_isLoaded && !force) return Future<void>.value();
    if (!force) {
      final inFlight = _loadInFlight;
      if (inFlight != null) return inFlight;
    }
    final generation = beginLoad();
    late final Future<void> result;
    result = _loadTasksInternal(generation).whenComplete(() {
      if (identical(_loadInFlight, result)) _loadInFlight = null;
    });
    _loadInFlight = result;
    return result;
  }

  Future<void> _loadTasksInternal(int generation) async {
    try {
      final all = await _storage.loadTasks();
      if (!isCurrentLoad(generation)) return;
      // Archived tasks were saved by older builds but no screen ever listed
      // them. Load them as active so they are visible instead of lost.
      _tasks = all
          .map(
            (task) => task.isArchived ? task.copyWith(isArchived: false) : task,
          )
          .toList();
      _markDirty();
      _isLoaded = true;
      _loadFailed = false;
      _scheduleDayRollover();
      AppLogger().info(
        'TasksProvider: loaded ${_tasks.length} tasks',
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // A failed reload must not leave the previous list usable: the next
      // whole-list save would write it over the store that failed to load.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'TasksProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  void _markDirty() {
    __todoTasks = null;
    __inProgressTasks = null;
    __doneTasks = null;
    __urgentTasks = null;
    __todayTasks = null;
    __focusTasks = null;
    __cancelledTasks = null;
    __byId = null;
    __projectTaskCounts = null;
  }

  /// Drops the date-dependent caches when the calendar day changed since the
  /// last read, so "today" and "overdue" stay correct in a session that lives
  /// across midnight without any task mutation.
  bool _ensureDayCaches() {
    final now = _now();
    final key = '${now.year}-${now.month}-${now.day}';
    if (_cacheDayKey == key) return false;
    _cacheDayKey = key;
    _markDirty();
    return true;
  }

  /// Re-evaluates Today/Overdue after a resume or the midnight timer.
  void refreshDayIfNeeded() {
    if (_ensureDayCaches()) notifyListeners();
  }

  void _scheduleDayRollover() {
    _dayRolloverTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final delay = nextMidnight.difference(now) + const Duration(seconds: 1);
    _dayRolloverTimer = Timer(delay, () {
      refreshDayIfNeeded();
      _scheduleDayRollover();
    });
  }

  void _notifyAndScheduleSave() {
    _markDirty();
    notifyListeners();
    _saveDebouncer.call(() async {
      // The list is saved whole: persisting it before it was read would
      // delete every stored document of this type.
      if (!await maySave(who: 'TasksProvider', isLoaded: _isLoaded)) return;
      await _storage.saveTasks(_tasks);
    });
  }

  /// A failed trash write can leave some active documents already deleted.
  /// Restore the in-memory list and write it back so disk and UI agree.
  Future<void> _restoreTasksAfterFailedTrashSave(
    List<Task> previousTasks,
  ) async {
    _tasks = previousTasks;
    _markDirty();
    notifyListeners();
    try {
      await _storage.saveTasks(_tasks);
    } catch (error, stack) {
      AppLogger().warning(
        'TasksProvider: failed-delete rollback could not be persisted',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
    }
  }

  List<Task> getTasksByProject(String projectId) =>
      _tasks.where((t) => t.projectId == projectId).toList();

  /// One pass over the task list, shared by every project card.
  ({int total, int completed}) projectTaskCounts(String projectId) {
    final counts = __projectTaskCounts ??= () {
      final result = <String, ({int total, int completed})>{};
      for (final task in _tasks) {
        final id = task.projectId;
        if (id == null) continue;
        final current = result[id] ?? (total: 0, completed: 0);
        result[id] = (
          total: current.total + 1,
          completed:
              current.completed + (task.status == TaskStatus.completed ? 1 : 0),
        );
      }
      return result;
    }();
    return counts[projectId] ?? (total: 0, completed: 0);
  }

  Task? getTaskById(String id) {
    final byId = __byId ??= {for (final task in _tasks) task.id: task};
    return byId[id];
  }

  Future<Result<Task>> addTask({
    required String title,
    String description = '',
    TaskPriority priority = TaskPriority.medium,
    TaskStatus status = TaskStatus.pending,
    bool isMilestone = false,
    DateTime? dueDate,
    double estimatedHours = 1,
    double? actualHours,
    int? reminderMinutesBefore,
    String? projectId,
    List<String> tags = const [],
    List<SubTask> subtasks = const [],
    List<String> linkedNoteIds = const [],
    List<String> linkedGoalIds = const [],
    RecurrenceRule? recurrence,
    String? sourceTaskId,
    bool? dateOnlyDueOverride,
    int? colorValue,
  }) async {
    if (!_isLoaded) {
      final failure = AppException(
        message: currentLocalizations().notificationErrorTaskCreate,
        code: 'TASKS_NOT_LOADED',
      );
      failure.log();
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }

    Task? task;
    try {
      final now = DateTime.now();
      task = Task(
        id: _uuid.v4(),
        title: title,
        description: description,
        priority: priority,
        status: status,
        completedAt: status == TaskStatus.completed ? now : null,
        isMilestone: isMilestone,
        dueDate: dueDate,
        estimatedHours: estimatedHours,
        actualHours: actualHours,
        reminderMinutesBefore: reminderMinutesBefore,
        projectId: projectId,
        subtasks: subtasks,
        linkedNoteIds: linkedNoteIds,
        linkedGoalIds: linkedGoalIds,
        tags: tags,
        recurrence: recurrence,
        recurrenceAnchor: recurrence != null ? dueDate : null,
        sourceTaskId: sourceTaskId,
        dateOnlyDueOverride: dateOnlyDueOverride,
        colorValue: colorValue,
        createdAt: now,
        updatedAt: now,
      );
      _tasks.add(task);
      _notifyAndScheduleSave();
      // A task is not reported as created until its encrypted document and
      // index are safely persisted. Reminders are a separate best-effort effect.
      await _saveDebouncer.flush();
    } catch (error, stack) {
      if (task != null) {
        _tasks.removeWhere((item) => item.id == task!.id);
        // The failed full-list save may already have written this document and
        // indexed it before a later item failed. saveTasks does not delete
        // missing ids, so remove it explicitly or it reappears on next launch.
        try {
          await _storage.deleteActiveDocument(task.id);
        } catch (cleanupError, cleanupStack) {
          AppLogger().error(
            'Task creation rollback could not remove the persisted document',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: cleanupError,
            stack: cleanupStack,
          );
        }
        _markDirty();
        notifyListeners();
        _notifyAndScheduleSave();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'Task creation rollback could not be persisted',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: rollbackError,
            stack: rollbackStack,
          );
        }
      }
      final failure = AppException(
        message: currentLocalizations().notificationErrorTaskCreate,
        code: 'ADD_TASK',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'TasksProvider: task persistence failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }

    final createdTask = task;

    await _linkTaskToProject(projectId, createdTask.id);

    await _syncTaskRemindersSafely(createdTask);
    HapticHelper.light();
    AppLogger().info(
      'TasksProvider: task added: ${createdTask.id}',
      category: LogCategory.provider,
      zone: LogZone.tasks,
    );
    return Result.success(createdTask);
  }

  Future<void> _linkTaskToProject(String? projectId, String taskId) async {
    if (projectId == null) return;
    try {
      await onTaskLinkedToProject?.call(projectId, taskId);
    } catch (error, stack) {
      AppLogger().warning(
        'TasksProvider: could not add the task to its project',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> _syncTaskRemindersSafely(Task task) async {
    try {
      await NotificationService.scheduleTaskReminders(task);
      if (task.isActive &&
          !task.isArchived &&
          task.recurrence != null &&
          task.dueDate != null) {
        await NotificationService.scheduleRecurringReminders(
          task.recurrence!,
          task.id,
          task.title,
          task.dueDate!,
          anchor: task.recurrenceAnchor ?? task.dueDate,
          dateOnly: task.isDateOnlyDue,
        );
      } else {
        await NotificationService.cancelRecurringReminders(task.id);
      }
    } catch (error, stack) {
      AppLogger().warning(
        'Task was saved but reminder synchronization failed',
        category: LogCategory.notification,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showWarningDialog(currentLocalizations().taskSavedButReminderFailed);
    }
  }

  /// Reminder cancellation must never decide whether a task change is saved.
  Future<void> _cancelTaskRemindersSafely(String taskId) async {
    try {
      await NotificationService.cancelTaskReminders(taskId);
      await NotificationService.cancelRecurringReminders(taskId);
    } catch (error, stack) {
      AppLogger().warning(
        'Task was saved but reminders could not be cancelled',
        category: LogCategory.notification,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
    }
  }

  Future<Task?> _generateNextRecurrenceSafely(Task completedTask) async {
    try {
      return await _generateNextRecurrence(completedTask);
    } catch (error, stack) {
      AppLogger().warning(
        'Task was saved but the next recurrence could not be scheduled',
        category: LogCategory.notification,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      return null;
    }
  }

  Future<Result<Task>> duplicateTask(String taskId) async {
    final original = getTaskById(taskId);
    if (original == null) {
      return Result.failure(
        AppException(
          message: currentLocalizations().taskNotFound,
          code: 'DUPLICATE_TASK',
        ),
      );
    }
    final duplicate = await addTask(
      title: currentLocalizations().taskCopyTitle(original.title),
      description: original.description,
      priority: original.priority,
      isMilestone: original.isMilestone,
      dueDate: original.dueDate,
      estimatedHours: original.estimatedHours,
      actualHours: original.actualHours,
      reminderMinutesBefore: original.reminderMinutesBefore,
      projectId: original.projectId,
      subtasks: original.subtasks
          .map((s) => SubTask(id: _uuid.v4(), title: s.title))
          .toList(),
      linkedNoteIds: original.linkedNoteIds,
      linkedGoalIds: original.linkedGoalIds,
      tags: original.tags,
      recurrence: original.recurrence,
      dateOnlyDueOverride: original.dateOnlyDueOverride,
      colorValue: original.colorValue,
    );
    final copy = duplicate.valueOrNull;
    if (copy != null && original.isFavorite) {
      await toggleFavorite(copy.id);
      return Result.success(copy.copyWith(isFavorite: true));
    }
    return duplicate;
  }

  /// Applies several task edits and saves the collection once.
  Future<bool> updateTasks(Iterable<Task> updated) async {
    if (!_isLoaded) return false;
    final previous = List<Task>.from(_tasks);
    var changed = false;
    for (final task in updated) {
      final index = _tasks.indexWhere((item) => item.id == task.id);
      if (index == -1) continue;
      _tasks[index] = task;
      changed = true;
    }
    if (!changed) return true;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _tasks = previous;
      _notifyAndScheduleSave();
      AppLogger().error(
        'TasksProvider: batch update persistence failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  Future<bool> updateTask(Task task) async {
    final activeIndex = _tasks.indexWhere((item) => item.id == task.id);
    if (activeIndex == -1) return false;

    final previous = _tasks[activeIndex];
    _tasks[activeIndex] = task;
    _notifyAndScheduleSave();

    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _tasks[activeIndex] = previous;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'Task update rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.tasks,
          error: rollbackError,
          stack: rollbackStack,
        );
      }

      final failure = AppException(
        message: currentLocalizations().notificationErrorTaskUpdate,
        code: 'UPDATE_TASK',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'TasksProvider: task update persistence failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showErrorDialog(failure.message);
      return false;
    }

    await _syncTaskRemindersSafely(task);
    if (previous.status != TaskStatus.completed &&
        task.status == TaskStatus.completed) {
      // The detail form changes status through this generic update path, not
      // through toggleTaskStatus. Keep the recurrence contract here too.
      final generated = await _generateNextRecurrenceSafely(task);
      if (generated != null) {
        try {
          await _saveDebouncer.flush();
        } catch (error, stack) {
          AppLogger().warning(
            'Task update saved the completion but its next recurrence could not be persisted',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: error,
            stack: stack,
          );
        }
      }
    }
    AppLogger().info(
      'TasksProvider: task updated: ${task.id}',
      category: LogCategory.provider,
      zone: LogZone.tasks,
    );
    return true;
  }

  /// Confirms a toggle only when its save reached disk. A failed save must not
  /// leave memory and disk disagreeing (the same contract updateTask applies):
  /// the whole list is restored, so a recurrence generated during the toggle
  /// disappears with it, and the old state's reminders are re-synced.
  /// Returns false when the save failed and the caller must skip its success
  /// toast.
  Future<bool> _flushOrRollback(
    List<Task> previousTasks,
    Task taskBeforeToggle, {
    required String what,
    required String errorMessage,
    required String code,
    Task? generatedTask,
  }) async {
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _tasks = previousTasks;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TasksProvider: $what rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.tasks,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      if (generatedTask != null) {
        // The generated occurrence was removed with the rollback. Its
        // notifications, reverse links and document must go too, or the user
        // receives a reminder that opens a task which no longer exists.
        await _cancelTaskRemindersSafely(generatedTask.id);
        try {
          await onPermanentlyDeleted?.call(generatedTask.id);
        } catch (cleanupError, cleanupStack) {
          AppLogger().warning(
            'TasksProvider: could not clean a rolled-back occurrence',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: cleanupError,
            stack: cleanupStack,
          );
        }
        try {
          await _storage.deleteActiveDocument(generatedTask.id);
        } catch (cleanupError, cleanupStack) {
          AppLogger().warning(
            'TasksProvider: could not delete a rolled-back occurrence',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: cleanupError,
            stack: cleanupStack,
          );
        }
      }
      await _syncTaskRemindersSafely(taskBeforeToggle);
      AppLogger().error(
        'TasksProvider: $what persistence failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      final failure = AppException(
        message: errorMessage,
        code: code,
        stackTrace: stack,
      );
      failure.log();
      showErrorDialog(failure.message);
      return false;
    }
  }

  Future<void> toggleTaskStatus(String taskId) async {
    final index = _tasks.indexWhere((t) => t.id == taskId);
    if (index == -1) return;
    final task = _tasks[index];
    final previousTasks = List<Task>.from(_tasks);
    try {
      final newStatus = task.status == TaskStatus.completed
          ? TaskStatus.pending
          : TaskStatus.completed;
      final updated = task.copyWith(
        status: newStatus,
        lastActivityAt: DateTime.now(),
      );
      _tasks[index] = updated;
      _notifyAndScheduleSave();
      if (newStatus == TaskStatus.completed) {
        await _cancelTaskRemindersSafely(taskId);
        final generated = await _generateNextRecurrenceSafely(task);
        // Do not confirm the completion until the status and any generated
        // occurrence are actually on disk.
        final persisted = await _flushOrRollback(
          previousTasks,
          task,
          what: 'task toggle',
          errorMessage: currentLocalizations().notificationErrorTaskToggle,
          code: 'TOGGLE_TASK',
          generatedTask: generated,
        );
        if (!persisted) return;
        // Completing a non-recurring task is reversible from the global
        // notification, so a fast tap cannot turn into a lost state change.
        if (task.recurrence == null) {
          showSuccessNotification(
            currentLocalizations().taskCompleted,
            actionLabel: currentLocalizations().undo,
            onAction: () => restoreTaskStatus(taskId, task.status),
          );
        }
        HapticHelper.light();
      } else {
        await _syncTaskRemindersSafely(updated);
        final persisted = await _flushOrRollback(
          previousTasks,
          task,
          what: 'task toggle',
          errorMessage: currentLocalizations().notificationErrorTaskToggle,
          code: 'TOGGLE_TASK',
        );
        if (!persisted) return;
        HapticHelper.light();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTaskToggle,
        code: 'TOGGLE_TASK',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTaskToggle);
    }
  }

  /// Restores a task to the status it had immediately before a completion
  /// gesture. This deliberately does not create another recurring task.
  Future<void> restoreTaskStatus(String taskId, TaskStatus status) async {
    final index = _tasks.indexWhere((t) => t.id == taskId);
    if (index == -1) return;
    final previous = _tasks[index];
    final restored = previous.copyWith(
      status: status,
      lastActivityAt: DateTime.now(),
    );
    _tasks[index] = restored;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _tasks[index] = previous;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TasksProvider: restore-status rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.tasks,
        );
      }
      AppException(
        message: currentLocalizations().notificationErrorTaskUpdate,
        code: 'RESTORE_TASK_STATUS',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'TasksProvider: restore-status persistence failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorTaskUpdate);
      return;
    }

    if (restored.isActive) {
      await _syncTaskRemindersSafely(restored);
    } else {
      await _cancelTaskRemindersSafely(taskId);
    }
    HapticHelper.light();
  }

  Future<void> toggleFavorite(String taskId) async {
    try {
      final index = _tasks.indexWhere((t) => t.id == taskId);
      if (index != -1) {
        final task = _tasks[index];
        _tasks[index] = task.copyWith(isFavorite: !task.isFavorite);
        _notifyAndScheduleSave();
        // Best effort: no inline flush, and the debouncer re-queues a failed
        // action, so a save failure retries on the next change instead of
        // failing this toggle.
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTaskFavorite,
        code: 'TOGGLE_FAVORITE_TASK',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTaskFavorite);
    }
  }

  Future<void> moveTaskToStatus(String taskId, TaskStatus status) async {
    final index = _tasks.indexWhere((t) => t.id == taskId);
    if (index == -1) return;
    final task = _tasks[index];
    if (task.status == status) return;
    final previousTasks = List<Task>.from(_tasks);
    try {
      final isBeingCompleted =
          status == TaskStatus.completed && task.status != TaskStatus.completed;
      final updated = task.copyWith(
        status: status,
        lastActivityAt: DateTime.now(),
      );
      _tasks[index] = updated;
      _notifyAndScheduleSave();
      if (status == TaskStatus.completed || status == TaskStatus.cancelled) {
        await _cancelTaskRemindersSafely(taskId);
        if (isBeingCompleted) {
          final generated = await _generateNextRecurrenceSafely(task);
          final persisted = await _flushOrRollback(
            previousTasks,
            task,
            what: 'task move',
            errorMessage: currentLocalizations().notificationErrorTaskMove,
            code: 'MOVE_TASK',
            generatedTask: generated,
          );
          if (!persisted) return;
          if (task.recurrence == null) {
            showSuccessNotification(
              currentLocalizations().taskCompleted,
              actionLabel: currentLocalizations().undo,
              onAction: () => restoreTaskStatus(taskId, task.status),
            );
          }
        } else {
          final persisted = await _flushOrRollback(
            previousTasks,
            task,
            what: 'task move',
            errorMessage: currentLocalizations().notificationErrorTaskMove,
            code: 'MOVE_TASK',
          );
          if (!persisted) return;
        }
      } else {
        await _syncTaskRemindersSafely(updated);
        final persisted = await _flushOrRollback(
          previousTasks,
          task,
          what: 'task move',
          errorMessage: currentLocalizations().notificationErrorTaskMove,
          code: 'MOVE_TASK',
        );
        if (!persisted) return;
      }
      HapticHelper.light();
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTaskMove,
        code: 'MOVE_TASK',
        stackTrace: s,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTaskMove);
    }
  }

  Future<void> toggleSubtask(String taskId, String subtaskId) async {
    try {
      final index = _tasks.indexWhere((t) => t.id == taskId);
      if (index != -1) {
        final task = _tasks[index];
        final newSubtasks = task.subtasks.map((s) {
          if (s.id == subtaskId) return s.copyWith(isDone: !s.isDone);
          return s;
        }).toList();
        _tasks[index] = task.copyWith(
          subtasks: newSubtasks,
          lastActivityAt: DateTime.now(),
        );
        _notifyAndScheduleSave();
        // Best effort: no inline flush; the debouncer re-queues a failed save,
        // so it retries on the next change instead of failing this toggle.
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTaskSubtask,
        code: 'TOGGLE_SUBTASK',
        stackTrace: s,
      ).log();
    }
  }

  Future<void> addSubtask(String taskId, String subtaskTitle) async {
    try {
      final index = _tasks.indexWhere((t) => t.id == taskId);
      if (index != -1) {
        final task = _tasks[index];
        final newSubtasks = [
          ...task.subtasks,
          SubTask(id: _uuid.v4(), title: subtaskTitle),
        ];
        _tasks[index] = task.copyWith(
          subtasks: newSubtasks,
          lastActivityAt: DateTime.now(),
        );
        _notifyAndScheduleSave();
        // Best effort: no inline flush; the debouncer re-queues a failed save,
        // so it retries on the next change instead of failing this add.
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTaskSubtaskAdd,
        code: 'ADD_SUBTASK',
        stackTrace: s,
      ).log();
    }
  }

  Future<bool> batchDelete(List<String> taskIds) async {
    try {
      final ids = taskIds.toSet();
      final selected = _tasks.where((task) => ids.contains(task.id)).toList();
      if (selected.isEmpty) return false;

      final trash = await _storage.loadTrashTasks();
      for (final task in selected) {
        if (!trash.any((item) => item.id == task.id)) {
          trash.add(task.copyWith(lastActivityAt: DateTime.now()));
        }
      }
      // A pending full-list save must reach disk before the live entries leave
      // memory: otherwise it can delete their active documents before the trash
      // copy exists.
      await _saveDebouncer.flush();
      final previousTasks = List<Task>.from(_tasks);
      // Remove the live entries before the trash write so a queued full-list
      // save cannot recreate them while they are being moved.
      _tasks.removeWhere((task) => ids.contains(task.id));
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashTasks(trash);
      } catch (_) {
        await _restoreTasksAfterFailedTrashSave(previousTasks);
        rethrow;
      }
      for (final task in selected) {
        try {
          await NotificationService.cancelTaskReminders(task.id);
          await NotificationService.cancelRecurringReminders(task.id);
        } catch (error, stack) {
          AppLogger().warning(
            'Deleted task reminders could not be cancelled',
            category: LogCategory.notification,
            zone: LogZone.tasks,
            error: error,
            stack: stack,
          );
        }
      }
      HapticHelper.medium();
      AppLogger().info(
        'TasksProvider: moved ${selected.length} task(s) to trash',
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorTaskBatchDelete,
        code: 'BATCH_DELETE_TASKS',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'TasksProvider: batch deletion failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorTaskBatchDelete);
      return false;
    }
  }

  Future<void> batchComplete(List<String> taskIds) async {
    final previousTasks = List<Task>.from(_tasks);
    final generatedTasks = <Task>[];
    try {
      for (final taskId in taskIds) {
        final index = _tasks.indexWhere((t) => t.id == taskId);
        if (index == -1) continue;
        final task = _tasks[index];
        if (task.status == TaskStatus.completed) continue;
        final updated = task.copyWith(
          status: TaskStatus.completed,
          lastActivityAt: DateTime.now(),
        );
        _tasks[index] = updated;
        await _cancelTaskRemindersSafely(taskId);
        final generated = await _generateNextRecurrenceSafely(task);
        if (generated != null) generatedTasks.add(generated);
      }
      _notifyAndScheduleSave();
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _tasks = previousTasks;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TasksProvider: batch completion rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.tasks,
        );
      }
      for (final generated in generatedTasks) {
        await _cancelTaskRemindersSafely(generated.id);
        try {
          await onPermanentlyDeleted?.call(generated.id);
        } catch (cleanupError, cleanupStack) {
          AppLogger().warning(
            'TasksProvider: could not clean a rolled-back batch occurrence',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: cleanupError,
            stack: cleanupStack,
          );
        }
        try {
          await _storage.deleteActiveDocument(generated.id);
        } catch (cleanupError, cleanupStack) {
          AppLogger().warning(
            'TasksProvider: could not delete a rolled-back batch occurrence',
            category: LogCategory.provider,
            zone: LogZone.tasks,
            error: cleanupError,
            stack: cleanupStack,
          );
        }
      }
      AppException(
        message: currentLocalizations().notificationErrorTaskBatchComplete,
        code: 'BATCH_COMPLETE_TASKS',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'TasksProvider: batch completion could not be persisted',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
      showErrorDialog(
        currentLocalizations().notificationErrorTaskBatchComplete,
      );
      return;
    }
    HapticHelper.light();
  }

  Future<bool> deleteTask(String taskId) async {
    try {
      final index = _tasks.indexWhere((task) => task.id == taskId);
      if (index == -1) return false;
      final task = _tasks[index];
      final trash = List<Task>.from(await _storage.loadTrashTasks());
      if (!trash.any((item) => item.id == taskId)) {
        trash.add(task.copyWith(lastActivityAt: DateTime.now()));
      }
      // A pending full-list save must reach disk before the live entry leaves
      // memory: otherwise it can delete the active document before the trash
      // copy exists.
      await _saveDebouncer.flush();

      final previousTasks = List<Task>.from(_tasks);
      // Remove the live entry before the trash write so a queued full-list save
      // cannot recreate it while it is being moved.
      _tasks.removeWhere((item) => item.id == taskId);
      _markDirty();
      notifyListeners();
      try {
        await _storage.saveTrashTasks(trash);
      } catch (_) {
        await _restoreTasksAfterFailedTrashSave(previousTasks);
        rethrow;
      }

      try {
        await NotificationService.cancelTaskReminders(taskId);
        await NotificationService.cancelRecurringReminders(taskId);
      } catch (error, stack) {
        AppLogger().warning(
          'Deleted task reminders could not be cancelled',
          category: LogCategory.notification,
          zone: LogZone.tasks,
          error: error,
          stack: stack,
        );
      }
      HapticHelper.medium();
      AppLogger().info(
        'TasksProvider: task moved to trash: $taskId',
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorTaskDelete,
        code: 'DELETE_TASK',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'TasksProvider: task deletion failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorTaskDelete);
      return false;
    }
  }

  Future<bool> restoreTask(String taskId) async {
    try {
      final trash = await _storage.loadTrashTasks();
      final task = trash.where((item) => item.id == taskId).firstOrNull;
      if (task == null) return false;

      // The storage transaction commits the active-path ciphertext and index
      // before deleting the trash copy. A failed restore therefore stays
      // recoverable and is safe to retry.
      await _storage.restoreDocumentFromTrash(taskId, expectedType: 'task');
      if (!_tasks.any((item) => item.id == taskId)) _tasks.add(task);
      _markDirty();
      notifyListeners();
      await _syncTaskRemindersSafely(task);
      HapticHelper.light();
      AppLogger().info(
        'TasksProvider: task restored: $taskId',
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
      return true;
    } catch (error, stack) {
      AppException(
        message: currentLocalizations().notificationErrorTaskRestore,
        code: 'RESTORE_TASK',
        stackTrace: stack,
      ).log();
      AppLogger().error(
        'TasksProvider: task restore failed',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorTaskRestore);
      return false;
    }
  }

  Future<bool> permanentDeleteTask(String taskId) async {
    try {
      await _storage.deleteTrashDocument(taskId);
      try {
        await onPermanentlyDeleted?.call(taskId);
      } catch (error, stack) {
        AppLogger().warning(
          'TasksProvider: permanent-delete link cleanup failed',
          category: LogCategory.provider,
          zone: LogZone.tasks,
          error: error,
          stack: stack,
        );
      }
      return true;
    } catch (_, stack) {
      AppException(
        message: currentLocalizations().notificationErrorTaskPermanentDelete,
        code: 'PERM_DELETE_TASK',
        stackTrace: stack,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTaskDelete);
      return false;
    }
  }

  Future<Task?> _generateNextRecurrence(Task completedTask) async {
    final rule = completedTask.recurrence;
    if (rule == null) return null;
    if (completedTask.dueDate == null) return null;

    // The anchor is the first due date of the series, not the occurrence just
    // completed. Resetting it makes a finite `count` endless and slides a
    // monthly series off its original day.
    final anchor = completedTask.recurrenceAnchor ?? completedTask.dueDate!;
    final nextDue = rule.nextOccurrence(completedTask.dueDate!, anchor: anchor);
    if (nextDue == null) return null;

    // `batchComplete` and a retried completion can reach the same series twice.
    // Generating a second task for the same due date duplicates the occurrence.
    final seriesRoot = completedTask.sourceTaskId ?? completedTask.id;
    bool matchesOccurrence(Task task) =>
        (task.sourceTaskId ?? task.id) == seriesRoot &&
        (task.dueDate?.isAtSameMomentAs(nextDue) ?? false);
    var alreadyGenerated = _tasks.any(matchesOccurrence);
    if (!alreadyGenerated) {
      // A generated occurrence may have been deleted by the user. It still
      // exists in the trash, and recreating it would bring back something the
      // user removed.
      try {
        alreadyGenerated = (await _storage.loadTrashTasks()).any(
          matchesOccurrence,
        );
      } catch (error, stack) {
        AppLogger().warning(
          'Could not check the trash before generating a recurrence',
          category: LogCategory.provider,
          zone: LogZone.tasks,
          error: error,
          stack: stack,
        );
      }
    }
    if (alreadyGenerated) return null;

    final nextTask = Task(
      id: _uuid.v4(),
      title: completedTask.title,
      description: completedTask.description,
      priority: completedTask.priority,
      status: TaskStatus.pending,
      isMilestone: completedTask.isMilestone,
      dueDate: nextDue,
      estimatedHours: completedTask.estimatedHours,
      reminderMinutesBefore: completedTask.reminderMinutesBefore,
      projectId: completedTask.projectId,
      subtasks: completedTask.subtasks
          .map((subtask) => SubTask(id: _uuid.v4(), title: subtask.title))
          .toList(),
      linkedNoteIds: completedTask.linkedNoteIds,
      linkedGoalIds: completedTask.linkedGoalIds,
      tags: completedTask.tags,
      recurrence: rule,
      dateOnlyDueOverride: completedTask.dateOnlyDueOverride,
      colorValue: completedTask.colorValue,
      recurrenceAnchor: anchor,
      sourceTaskId: completedTask.sourceTaskId ?? completedTask.id,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _tasks.add(nextTask);
    _notifyAndScheduleSave();
    await _linkTaskToProject(nextTask.projectId, nextTask.id);
    await NotificationService.scheduleTaskReminders(nextTask);
    if (nextTask.recurrence != null && nextTask.dueDate != null) {
      await NotificationService.scheduleRecurringReminders(
        nextTask.recurrence!,
        nextTask.id,
        nextTask.title,
        nextTask.dueDate!,
        anchor: nextTask.recurrenceAnchor ?? nextTask.dueDate,
        dateOnly: nextTask.isDateOnlyDue,
      );
    }
    return nextTask;
  }

  /// Adds tasks that were persisted together with their project by the storage
  /// transaction. No separate save is scheduled for the committed bundle.
  void addPersistedTasks(List<Task> tasks) {
    if (!_isLoaded) {
      throw StateError('Tasks must be loaded before adding persisted tasks.');
    }
    final incomingIds = tasks.map((task) => task.id).toSet();
    final existingIds = <String>{for (final task in _tasks) task.id};
    if (incomingIds.length != tasks.length ||
        incomingIds.any(existingIds.contains)) {
      throw StateError('A persisted task already exists in provider state.');
    }
    _tasks.addAll(tasks);
    _markDirty();
    notifyListeners();
  }

  Future<void> flush() async {
    await _saveDebouncer.flush();
    // The daily summary body is fixed when the notification is scheduled. On
    // every app pause, refresh the next days with the current task list.
    // Never replace it with an empty list before the tasks were read.
    if (_isLoaded) {
      unawaited(NotificationService.scheduleDailySummary(_tasks));
    }
  }

  @override
  void dispose() {
    _dayRolloverTimer?.cancel();
    _saveDebouncer.dispose();
    super.dispose();
  }

  int get totalTasks => _tasks.length;
  int get completedToday {
    final now = _now();
    return _tasks.where((t) {
      final completedAt = t.completedAt ?? t.updatedAt;
      return t.status == TaskStatus.completed &&
          completedAt.day == now.day &&
          completedAt.month == now.month &&
          completedAt.year == now.year;
    }).length;
  }

  double get completionRate {
    if (_tasks.isEmpty) return 0;
    return doneTasks.length / _tasks.length;
  }

  // â”€â”€â”€ Archivado â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  /// Detaches tasks from a project before that project is permanently removed.
  /// Returns original snapshots for rollback; null means the collection could
  /// not be safely persisted.
  Future<List<Task>?> detachTasksFromProject(String projectId) async {
    if (!_isLoaded) return null;
    final affected = _tasks
        .where((task) => task.projectId == projectId)
        .toList();
    if (affected.isEmpty) return const [];

    final previousTasks = List<Task>.from(_tasks);
    _tasks = _tasks
        .map(
          (task) => task.projectId == projectId
              ? task.copyWith(clearProjectId: true)
              : task,
        )
        .toList();
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      return affected;
    } catch (error, stack) {
      _tasks = previousTasks;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TasksProvider: project unlink rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.tasks,
        );
      }
      AppLogger().error(
        'TasksProvider: could not detach project tasks',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
      AppException(
        message: currentLocalizations().notificationErrorTaskUpdate,
        code: 'DETACH_PROJECT_TASKS',
        stackTrace: stack,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTaskUpdate);
      return null;
    }
  }

  /// Restores only project references from [snapshots], leaving unrelated task
  /// edits made after detaching intact.
  Future<bool> restoreProjectTaskAssociations(List<Task> snapshots) async {
    if (!_isLoaded) return false;
    final originals = {for (final task in snapshots) task.id: task};
    final previousTasks = List<Task>.from(_tasks);
    var changed = false;

    _tasks = _tasks.map((current) {
      final original = originals[current.id];
      if (original == null || current.projectId != null) return current;
      changed = true;
      return current.copyWith(projectId: original.projectId);
    }).toList();
    if (!changed) return true;

    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _tasks = previousTasks;
      _notifyAndScheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'TasksProvider: project association restore rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.tasks,
        );
      }
      AppLogger().error(
        'TasksProvider: could not restore project task associations',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.tasks,
      );
      AppException(
        message: currentLocalizations().notificationErrorTaskUpdate,
        code: 'RESTORE_PROJECT_TASK_ASSOCIATIONS',
        stackTrace: stack,
      ).log();
      showErrorDialog(currentLocalizations().notificationErrorTaskUpdate);
      return false;
    }
  }

  Future<void> clearGoalLink(String goalId) => _clearListLink(
    id: goalId,
    links: (task) => task.linkedGoalIds,
    replace: (task, ids) => task.copyWith(linkedGoalIds: ids),
  );

  Future<void> clearNoteLink(String noteId) => _clearListLink(
    id: noteId,
    links: (task) => task.linkedNoteIds,
    replace: (task, ids) => task.copyWith(linkedNoteIds: ids),
  );

  Future<void> clearTag(String tagId) => _clearListLink(
    id: tagId,
    links: (task) => task.tags,
    replace: (task, ids) => task.copyWith(tags: ids),
  );

  Future<void> _clearListLink({
    required String id,
    required List<String> Function(Task) links,
    required Task Function(Task, List<String>) replace,
  }) async {
    if (!_isLoaded) return;
    var changed = false;
    List<Task> update(List<Task> tasks) => tasks.map((task) {
      final current = links(task);
      if (!current.contains(id)) return task;
      changed = true;
      return replace(task, List<String>.from(current)..remove(id));
    }).toList();
    _tasks = update(_tasks);
    if (!changed) return;
    _notifyAndScheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      AppLogger().warning(
        'TasksProvider: could not persist a deleted-record link cleanup',
        category: LogCategory.provider,
        zone: LogZone.tasks,
        error: error,
        stack: stack,
      );
    }
  }
}
