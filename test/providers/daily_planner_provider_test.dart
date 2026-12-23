// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/providers/daily_planner_provider.dart';
import 'package:second_brain/providers/tasks_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockStorageService storage;
  late TasksProvider tasks;
  late DailyPlannerProvider provider;

  String dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  setUp(() async {
    storage = MockStorageService();
    tasks = TasksProvider(storage: storage);
    await tasks.loadTasks();
    provider = DailyPlannerProvider(tasksProvider: tasks, storage: storage);
    await provider.load();
  });

  group('DailyPlannerProvider - save failures', () {
    test(
      'reports the failure and retries the same text on the next flush',
      () async {
        addTearDown(provider.dispose);
        storage.dailySaveError = StateError('disk full');
        provider.setIntention('No perder esto');

        await expectLater(provider.flush(), throwsStateError);
        expect(provider.intention, 'No perder esto');

        await provider.flush();
        expect(
          (await storage.loadDailyIntentions())[dateKey(provider.selectedDate)],
          'No perder esto',
        );
      },
    );
  });

  group('DailyPlannerProvider - unread day edits', () {
    test('two quick task assignments on a future day are merged', () async {
      addTearDown(provider.dispose);
      final futureDay = DateTime.now().add(const Duration(days: 5));

      provider.addTaskToDay('task-a', date: futureDay);
      provider.addTaskToDay('task-b', date: futureDay);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await provider.flush();

      expect(
        provider.cachedPlanFor(futureDay)?.plannedTaskIds,
        containsAll(<String>['task-a', 'task-b']),
      );
    });
  });

  group('DailyPlannerProvider - intention', () {
    test('starts empty and is loaded after load()', () {
      expect(provider.intention, isEmpty);
      expect(provider.isLoaded, isTrue);
    });

    test(
      'setIntention trims the text and persists it for the selected day',
      () async {
        provider.setIntention('  Foco en el informe  ');
        expect(provider.intention, 'Foco en el informe');

        await provider.flush();
        final stored = await storage.loadDailyIntentions();
        expect(stored[dateKey(provider.selectedDate)], 'Foco en el informe');
      },
    );

    test('load() restores the stored intention for the selected day', () async {
      final today = DateTime.now();
      await storage.saveDailyPlan(dateKey(today), {
        'intention': 'Intención guardada',
        'reflection': '',
        'plannedTaskIds': const <String>[],
        'timeBlocks': const <Object>[],
      });

      final reloaded = DailyPlannerProvider(
        tasksProvider: tasks,
        storage: storage,
      );
      await reloaded.load();

      expect(reloaded.intention, 'Intención guardada');
    });
  });

  group('DailyPlannerProvider - daily task plan', () {
    test('adds a task once and persists it for the selected day', () async {
      provider.addTaskToDay('task-1');
      provider.addTaskToDay('task-1');

      expect(provider.plannedTaskIds, {'task-1'});
      await provider.flush();

      final stored = await storage.loadDailyPlans();
      expect(stored[dateKey(provider.selectedDate)], ['task-1']);
    });

    test('removing a task also removes its scheduled time block', () async {
      provider.addTaskToDay('task-1');
      provider.createTimeBlock(
        taskId: 'task-1',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
      );

      provider.removeTaskFromDay('task-1');
      await provider.flush();

      expect(provider.plannedTaskIds, isEmpty);
      expect(provider.timeBlocks, isEmpty);
    });

    test('reassigns an existing slot and keeps both tasks planned', () async {
      final slotOwner = (await tasks.addTask(
        title: 'Task currently in the slot',
      )).unwrap();
      final draggedTask = (await tasks.addTask(
        title: 'Task moved into the slot',
      )).unwrap();

      provider.addTaskToDay(slotOwner.id);
      provider.addTaskToDay(draggedTask.id);
      provider.createTimeBlock(
        taskId: slotOwner.id,
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 30,
      );
      provider.createTimeBlock(
        taskId: draggedTask.id,
        startHour: 14,
        startMinute: 0,
        endHour: 15,
        endMinute: 0,
      );

      expect(
        provider.assignTaskToTimeBlock(
          taskId: draggedTask.id,
          targetTaskId: slotOwner.id,
        ),
        isTrue,
      );
      await provider.flush();

      final assignedBlock = provider.getTimeBlockForTask(draggedTask.id);
      expect(assignedBlock?.startHour, 9);
      expect(assignedBlock?.startMinute, 30);
      expect(assignedBlock?.endHour, 10);
      expect(
        provider.timeBlocks.any((block) => block.taskId == slotOwner.id),
        isFalse,
      );
      expect(provider.timeBlocks, hasLength(1));
      expect(
        provider.plannedTaskIds,
        containsAll([slotOwner.id, draggedTask.id]),
      );
    });

    test('does not reassign a completed time block', () async {
      final slotOwner = (await tasks.addTask(
        title: 'Completed block task',
      )).unwrap();
      final draggedTask = (await tasks.addTask(
        title: 'Another active task',
      )).unwrap();
      provider.createTimeBlock(
        taskId: slotOwner.id,
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
      );
      provider.toggleTimeBlockCompleted(slotOwner.id);

      expect(
        provider.assignTaskToTimeBlock(
          taskId: draggedTask.id,
          targetTaskId: slotOwner.id,
        ),
        isFalse,
      );
      expect(provider.getTimeBlockForTask(slotOwner.id)?.isCompleted, isTrue);
      expect(
        provider.timeBlocks.any((block) => block.taskId == draggedTask.id),
        isFalse,
      );
    });
  });

  group('DailyPlannerProvider - days do not leak into each other', () {
    test('the plan of another day stays out of the shared plan', () async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await provider.planFor(tomorrow);

      provider.addTaskToDay('task-tomorrow', date: tomorrow);

      expect(provider.plannedTaskIds, isEmpty);
      await provider.flush();

      final stored = await storage.loadDailyPlans();
      expect(stored[dateKey(tomorrow)], ['task-tomorrow']);
      expect(stored[dateKey(provider.selectedDate)], isNull);
    });

    test(
      'a queued save keeps the text of the day it was written for',
      () async {
        final tomorrow = DateTime.now().add(const Duration(days: 1));
        await provider.planFor(tomorrow);
        provider.setIntention('Foco de mañana', date: tomorrow);

        // The day changes before the queued write runs.
        provider.selectDate(DateTime.now().add(const Duration(days: 2)));
        await provider.flush();

        final stored = await storage.loadDailyIntentions();
        expect(stored[dateKey(tomorrow)], 'Foco de mañana');
      },
    );

    test('refreshDayIfNeeded brings a moved planner back to today', () async {
      addTearDown(provider.dispose);
      final now = DateTime.now();
      provider.selectDate(DateTime(now.year, now.month, now.day + 1));
      expect(provider.selectedDate.day, isNot(now.day));

      provider.refreshDayIfNeeded();

      expect(provider.selectedDate.year, now.year);
      expect(provider.selectedDate.month, now.month);
      expect(provider.selectedDate.day, now.day);
    });
  });

  group('DailyPlannerProvider - daily reflection', () {
    test('starts empty and is loaded after load()', () {
      expect(provider.reflection, isEmpty);
    });

    test(
      'setReflection trims the text and persists it for the selected day',
      () async {
        provider.setReflection('  Buen día: cerré el sprint  ');
        expect(provider.reflection, 'Buen día: cerré el sprint');

        await provider.flush();
        final stored = await storage.loadDailyReflections();
        expect(
          stored[dateKey(provider.selectedDate)],
          'Buen día: cerré el sprint',
        );
      },
    );

    test('reflection and intention are stored independently', () async {
      provider.setIntention('Intención');
      provider.setReflection('Reflexión');
      await provider.flush();

      expect(
        (await storage.loadDailyIntentions())[dateKey(provider.selectedDate)],
        'Intención',
      );
      expect(
        (await storage.loadDailyReflections())[dateKey(provider.selectedDate)],
        'Reflexión',
      );
    });

    test(
      'load() restores the stored reflection for the selected day',
      () async {
        final today = DateTime.now();
        await storage.saveDailyPlan(dateKey(today), {
          'intention': '',
          'reflection': 'Reflexión guardada',
          'plannedTaskIds': const <String>[],
          'timeBlocks': const <Object>[],
        });

        final reloaded = DailyPlannerProvider(
          tasksProvider: tasks,
          storage: storage,
        );
        await reloaded.load();

        expect(reloaded.reflection, 'Reflexión guardada');
      },
    );

    test('setReflection notifies listeners', () {
      var notified = 0;
      provider.addListener(() => notified++);

      provider.setReflection('Cambio');

      expect(notified, 1);
    });
  });
}
