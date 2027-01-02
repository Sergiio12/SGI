// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/providers/tasks_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late TasksProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = TasksProvider(storage: storage);
    await provider.loadTasks();
  });

  group('TasksProvider - CRUD', () {
    test('loadTasks loads empty list by default', () {
      expect(provider.tasks, isEmpty);
      expect(provider.isLoaded, isTrue);
    });

    test('addTask creates and returns a task', () async {
      final result = await provider.addTask(title: 'Test task');
      expect(result.isSuccess, isTrue);
      final task = result.unwrap();
      expect(task.title, 'Test task');
      expect(provider.tasks.length, 1);
      expect(provider.todoTasks.length, 1);
    });

    test('a normal load does not replace a newer in-memory edit', () async {
      final created = (await provider.addTask(title: 'Favorite me')).unwrap();
      await provider.toggleFavorite(created.id);
      expect(provider.getTaskById(created.id)!.isFavorite, isTrue);

      await provider.loadTasks();

      expect(
        provider.getTaskById(created.id)!.isFavorite,
        isTrue,
        reason: 'a refresh must not overwrite pending provider state',
      );
    });

    test(
      'addTask links the task to its project through the callback',
      () async {
        String? linkedProject;
        String? linkedTask;
        provider.onTaskLinkedToProject = (projectId, taskId) async {
          linkedProject = projectId;
          linkedTask = taskId;
        };

        final result = await provider.addTask(
          title: 'Project task',
          projectId: 'project-1',
        );

        expect(result.isSuccess, isTrue);
        expect(linkedProject, 'project-1');
        expect(linkedTask, result.unwrap().id);
      },
    );

    test('addTask persists the task before reporting success', () async {
      final result = await provider.addTask(title: 'Persisted task');
      expect(result.isSuccess, isTrue);
      expect(
        storage.savedTasks.map((task) => task.id),
        contains(result.unwrap().id),
      );
    });

    test(
      'addTask returns a failure and rolls back state when storage fails',
      () async {
        storage.taskSaveError = StateError('synthetic storage failure');

        final result = await provider.addTask(title: 'Must not be lost');

        expect(result.isFailure, isTrue);
        expect(provider.tasks, isEmpty);
        expect(storage.savedTasks, isEmpty);
        expect(storage.deletedActiveIds, hasLength(1));
      },
    );

    test('addTask can start in the requested status', () async {
      final result = await provider.addTask(
        title: 'Started task',
        status: TaskStatus.inProgress,
      );

      expect(result.unwrap().status, TaskStatus.inProgress);
      expect(provider.inProgressTasks, hasLength(1));
    });

    test('addTask with all fields', () async {
      final now = DateTime.now();
      final dueDate = now.add(const Duration(days: 1));
      final result = await provider.addTask(
        title: 'Full task',
        description: 'Description',
        priority: TaskPriority.high,
        dueDate: dueDate,
        estimatedHours: 2.5,
        projectId: 'proj-1',
        tags: ['urgent'],
      );
      expect(result.isSuccess, isTrue);
      final task = result.unwrap();
      expect(task.title, 'Full task');
      expect(task.description, 'Description');
      expect(task.priority, TaskPriority.high);
      expect(task.dueDate, dueDate);
      expect(task.projectId, 'proj-1');
      expect(task.tags, ['urgent']);
    });

    test('updateTask modifies task in list', () async {
      final result = await provider.addTask(title: 'Original');
      final task = result.unwrap();
      final updated = task.copyWith(title: 'Updated');
      expect(await provider.updateTask(updated), isTrue);
      expect(provider.getTaskById(task.id)?.title, 'Updated');
    });

    test('updateTask does nothing for non-existent task', () async {
      final now = DateTime.now();
      final task = Task(
        id: 'nonexistent',
        title: 'Ghost',
        createdAt: now,
        updatedAt: now,
      );
      expect(await provider.updateTask(task), isFalse);
      expect(provider.tasks, isEmpty);
    });

    test('getTaskById returns null for missing id', () {
      expect(provider.getTaskById('missing'), isNull);
    });
  });

  group('TasksProvider - Status Management', () {
    test('toggleTaskStatus toggles between pending and completed', () async {
      final result = await provider.addTask(title: 'Toggle me');
      final task = result.unwrap();
      expect(task.status, TaskStatus.pending);

      await provider.toggleTaskStatus(task.id);
      expect(provider.getTaskById(task.id)?.status, TaskStatus.completed);

      await provider.toggleTaskStatus(task.id);
      expect(provider.getTaskById(task.id)?.status, TaskStatus.pending);
    });

    test('moveTaskToStatus changes status', () async {
      final result = await provider.addTask(title: 'Move me');
      final task = result.unwrap();
      await provider.moveTaskToStatus(task.id, TaskStatus.inProgress);
      expect(provider.getTaskById(task.id)?.status, TaskStatus.inProgress);
    });

    test(
      'completing a recurring task creates a linked next occurrence',
      () async {
        final dueDate = DateTime.now();
        final result = await provider.addTask(
          title: 'Weekly review',
          dueDate: dueDate,
          recurrence: const RecurrenceRule(
            frequency: RecurrenceFrequency.weekly,
          ),
        );
        final task = result.unwrap();

        await provider.toggleTaskStatus(task.id);

        final nextTask = provider.tasks.singleWhere(
          (item) => item.id != task.id,
        );
        expect(nextTask.recurrence?.frequency, RecurrenceFrequency.weekly);
        expect(nextTask.dueDate!.isAfter(dueDate), isTrue);
      },
    );

    test('updateTask to completed also creates the next occurrence', () async {
      final dueDate = DateTime.now();
      final result = await provider.addTask(
        title: 'Weekly update',
        dueDate: dueDate,
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly),
      );
      final task = result.unwrap();

      expect(
        await provider.updateTask(task.copyWith(status: TaskStatus.completed)),
        isTrue,
      );

      expect(provider.tasks, hasLength(2));
      final nextTask = provider.tasks.singleWhere((item) => item.id != task.id);
      expect(nextTask.status, TaskStatus.pending);
      expect(nextTask.dueDate!.isAfter(dueDate), isTrue);
      expect(nextTask.sourceTaskId, task.id);
    });

    test('moveTaskToStatus same status does nothing', () async {
      final result = await provider.addTask(title: 'Stay');
      final task = result.unwrap();
      await provider.moveTaskToStatus(task.id, TaskStatus.pending);
      expect(provider.getTaskById(task.id)?.status, TaskStatus.pending);
    });

    test('moveTaskToStatus to cancelled does not duplicate task', () async {
      final result = await provider.addTask(title: 'Cancel me');
      final task = result.unwrap();
      expect(provider.tasks.length, 1);
      expect(provider.todoTasks.length, 1);

      await provider.moveTaskToStatus(task.id, TaskStatus.cancelled);

      expect(provider.getTaskById(task.id)?.status, TaskStatus.cancelled);
      expect(provider.tasks.length, 1);
      expect(provider.todoTasks.length, 0);
      expect(provider.cancelledTasks.length, 1);
    });

    test(
      'moveTaskToStatus to cancelled for recurring task does not duplicate task',
      () async {
        final result = await provider.addTask(
          title: 'Cancel recurring',
          dueDate: DateTime.now(),
          recurrence: const RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
            interval: 1,
          ),
        );
        final task = result.unwrap();
        expect(provider.tasks.length, 1);

        await provider.moveTaskToStatus(task.id, TaskStatus.cancelled);

        expect(provider.getTaskById(task.id)?.status, TaskStatus.cancelled);
        expect(provider.tasks.length, 1);
      },
    );

    test('monthly recurrence keeps its anchor after a short month', () async {
      final result = await provider.addTask(
        title: 'Monthly report',
        dueDate: DateTime(2026, 1, 31),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.monthly,
        ),
      );
      final january = result.unwrap();
      expect(january.recurrenceAnchor, DateTime(2026, 1, 31));

      await provider.toggleTaskStatus(january.id);
      final february = provider.tasks.singleWhere(
        (task) => task.id != january.id,
      );
      expect(february.dueDate, DateTime(2026, 2, 28));
      expect(february.recurrenceAnchor, DateTime(2026, 1, 31));

      await provider.toggleTaskStatus(february.id);
      final march = provider.tasks.singleWhere(
        (task) => task.id != january.id && task.id != february.id,
      );
      expect(march.dueDate, DateTime(2026, 3, 31));
      expect(march.recurrenceAnchor, DateTime(2026, 1, 31));
    });

    test('a finite count does not generate an endless series', () async {
      final result = await provider.addTask(
        title: 'Two occurrences',
        dueDate: DateTime(2026, 1, 1),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.daily,
          count: 2,
        ),
      );
      final first = result.unwrap();

      await provider.toggleTaskStatus(first.id);
      final second = provider.tasks.singleWhere((task) => task.id != first.id);
      expect(second.dueDate, DateTime(2026, 1, 2));
      expect(second.recurrenceAnchor, DateTime(2026, 1, 1));

      await provider.toggleTaskStatus(second.id);
      expect(provider.tasks.length, 2);
    });

    test('next occurrence resets subtasks and keeps goal links', () async {
      final result = await provider.addTask(
        title: 'Routine',
        dueDate: DateTime(2026, 1, 1),
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
        subtasks: const [SubTask(id: 'sub-1', title: 'Prepare')],
        linkedGoalIds: const ['goal-1'],
      );
      final first = result.unwrap();
      await provider.toggleSubtask(first.id, 'sub-1');
      expect(provider.getTaskById(first.id)!.subtasks.single.isDone, isTrue);

      await provider.toggleTaskStatus(first.id);
      final next = provider.tasks.singleWhere((task) => task.id != first.id);

      expect(next.subtasks.single.title, 'Prepare');
      expect(next.subtasks.single.isDone, isFalse);
      expect(next.subtasks.single.id, isNot('sub-1'));
      expect(next.linkedGoalIds, ['goal-1']);
    });

    test(
      're-completing a series does not duplicate the next occurrence',
      () async {
        final result = await provider.addTask(
          title: 'Daily standup',
          dueDate: DateTime(2026, 1, 1),
          recurrence: const RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
          ),
        );
        final first = result.unwrap();

        await provider.toggleTaskStatus(first.id);
        expect(provider.tasks.length, 2);
        final nextDueDate = provider.tasks
            .singleWhere((task) => task.id != first.id)
            .dueDate;

        // Completing the occurrence again must reuse the already generated one.
        await provider.toggleTaskStatus(first.id);
        await provider.toggleTaskStatus(first.id);

        expect(provider.tasks.length, 2);
        expect(
          provider.tasks.where((task) => task.dueDate == nextDueDate).length,
          1,
        );
      },
    );

    test('a generated recurrence keeps an explicit midnight time', () async {
      final task = (await provider.addTask(
        title: 'Midnight report',
        dueDate: DateTime(2026, 1, 1),
        dateOnlyDueOverride: false,
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      )).unwrap();

      await provider.toggleTaskStatus(task.id);
      final next = provider.tasks.singleWhere((item) => item.id != task.id);

      expect(next.dueDate, DateTime(2026, 1, 2));
      expect(next.isDateOnlyDue, isFalse);
    });

    test('a deleted next occurrence is not recreated from the trash', () async {
      final result = await provider.addTask(
        title: 'Daily review',
        dueDate: DateTime(2026, 1, 1),
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      );
      final first = result.unwrap();
      await provider.toggleTaskStatus(first.id);
      final next = provider.tasks.singleWhere((task) => task.id != first.id);
      expect(await provider.deleteTask(next.id), isTrue);

      await provider.restoreTaskStatus(first.id, TaskStatus.pending);
      await provider.toggleTaskStatus(first.id);

      expect(provider.tasks, hasLength(1));
      expect(provider.tasks.where((task) => task.id != first.id), isEmpty);
    });

    test(
      'batchComplete rolls back when the collection cannot be persisted',
      () async {
        final task = (await provider.addTask(title: 'Batch')).unwrap();
        storage.taskSaveError = StateError('disk full');

        await provider.batchComplete([task.id]);

        expect(provider.getTaskById(task.id)?.status, TaskStatus.pending);
        expect(provider.tasks, hasLength(1));
      },
    );

    test('batchComplete skips tasks that are already completed', () async {
      final result = await provider.addTask(
        title: 'Weekly report',
        dueDate: DateTime(2026, 1, 1),
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly),
      );
      final task = result.unwrap();

      await provider.batchComplete([task.id]);
      expect(provider.tasks.length, 2);
      final nextId = provider.tasks.singleWhere((t) => t.id != task.id).id;
      // The generated occurrence is pending; re-sending the original id must
      // not generate a second occurrence for the same due date.
      await provider.batchComplete([task.id, nextId]);
      expect(provider.tasks.length, 3);

      await provider.batchComplete([task.id, nextId, task.id]);
      expect(provider.tasks.length, 3);
    });
  });

  group('TasksProvider - Subtasks', () {
    test('addSubtask adds a subtask to a task', () async {
      final result = await provider.addTask(title: 'With subtasks');
      final task = result.unwrap();
      await provider.addSubtask(task.id, 'Step 1');
      final updated = provider.getTaskById(task.id)!;
      expect(updated.subtasks.length, 1);
      expect(updated.subtasks.first.title, 'Step 1');
      expect(updated.subtasks.first.isDone, isFalse);
    });

    test('toggleSubtask toggles subtask completion', () async {
      final result = await provider.addTask(title: 'Subtasks');
      final task = result.unwrap();
      await provider.addSubtask(task.id, 'Step 1');
      final subtaskId = provider.getTaskById(task.id)!.subtasks.first.id;

      await provider.toggleSubtask(task.id, subtaskId);
      expect(provider.getTaskById(task.id)!.subtasks.first.isDone, isTrue);

      await provider.toggleSubtask(task.id, subtaskId);
      expect(provider.getTaskById(task.id)!.subtasks.first.isDone, isFalse);
    });
  });

  group('TasksProvider - Computed Lists', () {
    test('todoTasks returns pending tasks only', () async {
      await provider.addTask(title: 'Pending 1');
      await provider.addTask(title: 'Pending 2');
      final result = await provider.addTask(title: 'In Progress');
      final inProgress = result.unwrap();
      await provider.moveTaskToStatus(inProgress.id, TaskStatus.inProgress);

      expect(provider.todoTasks.length, 2);
      expect(provider.inProgressTasks.length, 1);
    });

    test('doneTasks returns completed tasks', () async {
      final result = await provider.addTask(title: 'Will complete');
      final task = result.unwrap();
      await provider.toggleTaskStatus(task.id);
      expect(provider.doneTasks.length, 1);
    });

    test('overdueTasks returns tasks past due', () async {
      final pastDate = DateTime.now().subtract(const Duration(days: 2));
      await provider.addTask(title: 'Overdue', dueDate: pastDate);
      expect(provider.overdueTasks.length, 1);
    });

    test('todayTasks returns tasks due today', () async {
      final today = DateTime.now();
      await provider.addTask(title: 'Due today', dueDate: today);
      await provider.addTask(
        title: 'Due tomorrow',
        dueDate: today.add(const Duration(days: 1)),
      );
      expect(provider.todayTasks.length, 1);
    });
  });

  group('TasksProvider - Trash Lifecycle', () {
    test('deleteTask moves task to trash', () async {
      final result = await provider.addTask(title: 'Delete me');
      final task = result.unwrap();
      expect(await provider.deleteTask(task.id), isTrue);
      expect(provider.tasks, isEmpty);
      expect(storage.trashTasks.length, 1);
      expect(storage.trashTasks.first.title, 'Delete me');
    });

    test('restoreTask retrieves task from trash', () async {
      final result = await provider.addTask(title: 'Restore me');
      final task = result.unwrap();
      await provider.deleteTask(task.id);
      expect(await provider.restoreTask(task.id), isTrue);
      expect(await provider.restoreTask(task.id), isFalse);
      expect(provider.tasks.length, 1);
      expect(storage.trashTasks, isEmpty);
    });

    test('deleteTask keeps active state when saving to trash fails', () async {
      final result = await provider.addTask(title: 'Keep me');
      final task = result.unwrap();
      storage.trashSaveError = StateError('synthetic trash failure');

      expect(await provider.deleteTask(task.id), isFalse);
      expect(provider.tasks.map((item) => item.id), contains(task.id));
      expect(storage.trashTasks, isEmpty);
    });

    test('permanentDeleteTask removes from trash', () async {
      final result = await provider.addTask(title: 'Delete forever');
      final task = result.unwrap();
      await provider.deleteTask(task.id);
      expect(await provider.permanentDeleteTask(task.id), isTrue);
      expect(storage.trashTasks, isEmpty);
    });
  });

  group('TasksProvider - Aggregates', () {
    test('totalTasks returns correct count', () async {
      await provider.addTask(title: 'A');
      await provider.addTask(title: 'B');
      await provider.addTask(title: 'C');
      expect(provider.totalTasks, 3);
    });

    test('completionRate returns ratio', () async {
      expect(provider.completionRate, 0);
      await provider.addTask(title: 'A');
      await provider.addTask(title: 'B');
      await provider.addTask(title: 'C');
      await provider.toggleTaskStatus(provider.tasks.first.id);
      expect(provider.completionRate, 1 / 3);
    });
  });

  group('TasksProvider - Regression: no auto-archive', () {
    test(
      'old overdue, completed and cancelled tasks survive loadTasks',
      () async {
        final now = DateTime.now();
        final overdue = Task(
          id: 'overdue-old',
          title: 'Muy vencida',
          createdAt: now.subtract(const Duration(days: 30)),
          updatedAt: now.subtract(const Duration(days: 30)),
          dueDate: now.subtract(const Duration(days: 10)),
        );
        final completed = Task(
          id: 'completed-old',
          title: 'Completada antigua',
          createdAt: now.subtract(const Duration(days: 30)),
          updatedAt: now.subtract(const Duration(days: 10)),
          status: TaskStatus.completed,
        );
        final cancelled = Task(
          id: 'cancelled-old',
          title: 'Cancelada antigua',
          createdAt: now.subtract(const Duration(days: 30)),
          updatedAt: now.subtract(const Duration(days: 10)),
          status: TaskStatus.cancelled,
        );
        await storage.saveTasks([overdue, completed, cancelled]);

        final reloaded = TasksProvider(storage: storage);
        await reloaded.loadTasks();

        expect(
          reloaded.tasks.map((t) => t.id),
          containsAll(['overdue-old', 'completed-old', 'cancelled-old']),
        );
        expect(storage.trashTasks, isEmpty);
      },
    );

    test('legacy archived tasks load as active tasks', () async {
      final now = DateTime.now();
      await storage.saveTasks([
        Task(
          id: 'legacy-archived',
          title: 'Guardada antigua',
          createdAt: now,
          updatedAt: now,
          isArchived: true,
        ),
      ]);

      final reloaded = TasksProvider(storage: storage);
      await reloaded.loadTasks();

      expect(reloaded.tasks.length, 1);
      expect(reloaded.tasks.first.title, 'Guardada antigua');
      expect(reloaded.tasks.first.isArchived, isFalse);
    });
  });

  group('TasksProvider - derived lists', () {
    test('focusTasks reflects changes made during the session', () async {
      final result = await provider.addTask(
        title: 'Urgent thing',
        priority: TaskPriority.urgent,
      );
      final task = result.unwrap();
      expect(provider.focusTasks.map((t) => t.id), contains(task.id));

      await provider.toggleTaskStatus(task.id);

      // `_markDirty` must invalidate the cached focus list, otherwise the
      // metrics screen keeps showing the task as a focus item.
      expect(provider.focusTasks.map((t) => t.id), isNot(contains(task.id)));
    });

    test(
      'focusTasks invalidates when a task is moved to in progress',
      () async {
        final result = await provider.addTask(title: 'Plain task');
        final task = result.unwrap();
        expect(provider.focusTasks, isEmpty);

        await provider.moveTaskToStatus(task.id, TaskStatus.inProgress);

        expect(provider.focusTasks.map((t) => t.id), contains(task.id));
      },
    );
  });

  group('TasksProvider - day rollover', () {
    test(
      'today, overdue and completedToday follow the calendar day without any mutation',
      () async {
        var now = DateTime(2026, 10, 16, 10);
        final clockProvider = TasksProvider(storage: storage, clock: () => now);

        final dueToday = Task(
          id: 'due-today',
          title: 'Vence hoy',
          dueDate: DateTime(2026, 10, 16, 18),
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 1),
        );
        final doneToday = Task(
          id: 'done-today',
          title: 'Completada hoy',
          status: TaskStatus.completed,
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 16, 9),
        );
        await storage.saveTasks([dueToday, doneToday]);
        await clockProvider.loadTasks();

        expect(clockProvider.todayTasks.map((t) => t.id), ['due-today']);
        expect(clockProvider.overdueTasks, isEmpty);
        expect(clockProvider.completedToday, 1);

        now = DateTime(2026, 10, 17, 8);

        expect(clockProvider.todayTasks, isEmpty);
        expect(clockProvider.overdueTasks.map((t) => t.id), ['due-today']);
        expect(clockProvider.completedToday, 0);
        expect(
          clockProvider.focusTasks.map((t) => t.id),
          isNot(contains('due-today')),
        );
      },
    );

    test('overdueTasks follows the clock on the same day', () async {
      var now = DateTime(2026, 10, 16, 9);
      final clockProvider = TasksProvider(storage: storage, clock: () => now);
      await storage.saveTasks([
        Task(
          id: 'due-later',
          title: 'Due at ten',
          dueDate: DateTime(2026, 10, 16, 10),
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 1),
        ),
      ]);
      await clockProvider.loadTasks();

      expect(clockProvider.overdueTasks, isEmpty);
      now = DateTime(2026, 10, 16, 11);
      expect(clockProvider.overdueTasks.map((t) => t.id), ['due-later']);
    });

    test(
      'editing a completed task keeps its original completion day',
      () async {
        final now = DateTime(2026, 10, 17, 10);
        final clockProvider = TasksProvider(storage: storage, clock: () => now);
        final completed = Task(
          id: 'completed-yesterday',
          title: 'Finished yesterday',
          status: TaskStatus.completed,
          completedAt: DateTime(2026, 10, 16, 9),
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 16, 9),
        );
        await storage.saveTasks([completed]);
        await clockProvider.loadTasks();

        expect(clockProvider.completedToday, 0);
        await clockProvider.updateTask(
          completed.copyWith(description: 'Edited today'),
        );

        expect(clockProvider.completedToday, 0);
      },
    );

    test('refreshDayIfNeeded notifies listeners after a resume', () async {
      var now = DateTime(2026, 10, 16, 10);
      final clockProvider = TasksProvider(storage: storage, clock: () => now);
      await storage.saveTasks([
        Task(
          id: 'date-only',
          title: 'Date only',
          dueDate: DateTime(2026, 10, 16),
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 1),
        ),
      ]);
      await clockProvider.loadTasks();
      expect(clockProvider.todayTasks.map((t) => t.id), ['date-only']);
      expect(clockProvider.overdueTasks, isEmpty);

      var notifications = 0;
      clockProvider.addListener(() => notifications++);
      now = DateTime(2026, 10, 17, 8);
      clockProvider.refreshDayIfNeeded();

      expect(notifications, 1);
      expect(clockProvider.todayTasks, isEmpty);
      expect(clockProvider.overdueTasks.map((t) => t.id), ['date-only']);
    });
  });

  test(
    'duplicateTask preserves timed midnight due date and favorite flag',
    () async {
      final original = (await provider.addTask(
        title: 'Midnight deadline',
        dueDate: DateTime(2026, 12, 31),
        dateOnlyDueOverride: false,
      )).unwrap();
      await provider.toggleFavorite(original.id);

      final copy = (await provider.duplicateTask(original.id)).unwrap();

      expect(copy.id, isNot(original.id));
      expect(copy.dateOnlyDueOverride, isFalse);
      expect(copy.isDateOnlyDue, isFalse);
      expect(copy.isFavorite, isTrue);
    },
  );
}
