// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/recurrence_rule.dart';
import 'package:second_brain/models/task.dart';

void main() {
  final now = DateTime.utc(2026, 10, 6);

  group('Task milestone persistence', () {
    test('defaults to non-milestone and round-trips the persisted flag', () {
      final task = Task(
        id: 'task-1',
        title: 'Release',
        isMilestone: true,
        createdAt: now,
        updatedAt: now,
      );

      final restored = Task.fromJson(task.toJson());

      expect(task.toJson()['isMilestone'], isTrue);
      expect(restored.isMilestone, isTrue);
      expect(
        Task(
          id: 'task-2',
          title: 'Ordinary task',
          createdAt: now,
          updatedAt: now,
        ).isMilestone,
        isFalse,
      );
    });

    test('legacy documents without the field remain ordinary tasks', () {
      final legacyJson = Task(
        id: 'task-legacy',
        title: 'Legacy task',
        createdAt: now,
        updatedAt: now,
      ).toJson()..remove('isMilestone');

      expect(Task.fromJson(legacyJson).isMilestone, isFalse);
    });

    test('copyWith preserves and can change milestone state', () {
      final ordinary = Task(
        id: 'task-3',
        title: 'Checkpoint',
        createdAt: now,
        updatedAt: now,
      );
      final milestone = ordinary.copyWith(isMilestone: true);

      expect(milestone.isMilestone, isTrue);
      expect(milestone.copyWith(title: 'Renamed').isMilestone, isTrue);
      expect(ordinary.isMilestone, isFalse);
    });
  });

  group('Task date-only override', () {
    test('an explicit midnight stays a timed deadline', () {
      final task = Task(
        id: 'task-midnight',
        title: 'Midnight',
        dueDate: DateTime(2026, 10, 7),
        dateOnlyDueOverride: false,
        createdAt: now,
        updatedAt: now,
      );

      expect(task.isDateOnlyDue, isFalse);
      expect(task.reminderBase, DateTime(2026, 10, 7));
      expect(task.overdueBase, DateTime(2026, 10, 7));
      expect(Task.fromJson(task.toJson()).isDateOnlyDue, isFalse);
    });

    test('clearing the due date also clears an explicit timed answer', () {
      final task = Task(
        id: 'task-clear',
        title: 'Midnight',
        dueDate: DateTime(2026, 10, 7),
        dateOnlyDueOverride: false,
        createdAt: now,
        updatedAt: now,
      );

      final cleared = task.copyWith(
        clearDueDate: true,
        clearDateOnlyDueOverride: true,
      );

      expect(cleared.dueDate, isNull);
      expect(cleared.dateOnlyDueOverride, isNull);
      expect(cleared.isDateOnlyDue, isFalse);
    });

    test('legacy midnight tasks still count as date-only', () {
      final task = Task(
        id: 'task-date-only',
        title: 'All day',
        dueDate: DateTime(2026, 10, 7),
        createdAt: now,
        updatedAt: now,
      );

      expect(task.isDateOnlyDue, isTrue);
      expect(task.reminderBase, DateTime(2026, 10, 7, 9));
      expect(task.overdueBase, DateTime(2026, 10, 7, 23, 59));
    });
  });

  group('Task date-only due dates', () {
    Task taskWith(DateTime dueDate) => Task(
      id: 'task-date',
      title: 'Date task',
      dueDate: dueDate,
      createdAt: now,
      updatedAt: now,
    );

    test('midnight is a date, not an immediate deadline', () {
      final task = taskWith(DateTime(2026, 10, 22));

      expect(task.isDateOnlyDue, isTrue);
      expect(task.isOverdueAt(DateTime(2026, 10, 22, 12)), isFalse);
      expect(task.isOverdueAt(DateTime(2026, 10, 22, 23, 59)), isFalse);
      expect(task.isOverdueAt(DateTime(2026, 10, 23)), isTrue);
    });

    test('reminders use 09:00 and overdue fires at the end of the day', () {
      final task = taskWith(DateTime(2026, 10, 22));

      expect(task.reminderBase, DateTime(2026, 10, 22, 9));
      expect(task.overdueBase, DateTime(2026, 10, 22, 23, 59));
    });

    test('a due date with a time keeps its exact instant', () {
      final due = DateTime(2026, 10, 22, 15);
      final task = taskWith(due);

      expect(task.isDateOnlyDue, isFalse);
      expect(task.reminderBase, due);
      expect(task.overdueBase, due);
      expect(task.isOverdueAt(DateTime(2026, 10, 22, 14)), isFalse);
      expect(task.isOverdueAt(DateTime(2026, 10, 22, 15, 1)), isTrue);
    });
  });

  group('Task recurrenceAnchor', () {
    test('round-trips the original series start', () {
      final task = Task(
        id: 'task-recurring',
        title: 'Monthly report',
        dueDate: DateTime(2026, 3, 31),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.monthly,
        ),
        recurrenceAnchor: DateTime(2026, 1, 31),
        createdAt: now,
        updatedAt: now,
      );

      final restored = Task.fromJson(task.toJson());

      expect(restored.recurrenceAnchor, DateTime(2026, 1, 31));
    });

    test('clearing recurrence also clears the old anchor', () {
      final task = Task(
        id: 'task-recurring',
        title: 'Monthly report',
        dueDate: DateTime(2026, 3, 31),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.monthly,
        ),
        recurrenceAnchor: DateTime(2026, 1, 31),
        createdAt: now,
        updatedAt: now,
      );

      final cleared = task.copyWith(clearRecurrence: true);

      expect(cleared.recurrence, isNull);
      expect(cleared.recurrenceAnchor, isNull);
    });

    test('legacy documents without an anchor remain readable', () {
      final json = Task(
        id: 'task-legacy-recurring',
        title: 'Legacy recurring',
        dueDate: DateTime(2026, 10, 22),
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
        createdAt: now,
        updatedAt: now,
      ).toJson();

      expect(Task.fromJson(json).recurrenceAnchor, isNull);
    });
  });

  group('Task completion timestamp', () {
    Task task() => Task(
      id: 'task-completion',
      title: 'Finish report',
      createdAt: now,
      updatedAt: now,
    );

    test('is set on completion, survives later edits and clears on reopen', () {
      final completed = task().copyWith(status: TaskStatus.completed);
      final completedAt = completed.completedAt;

      expect(completedAt, isNotNull);
      expect(completed.copyWith(title: 'Renamed').completedAt, completedAt);
      expect(
        completed.copyWith(status: TaskStatus.pending).completedAt,
        isNull,
      );
    });

    test('round-trips through JSON', () {
      final completed = task().copyWith(status: TaskStatus.completed);
      final restored = Task.fromJson(completed.toJson());

      expect(restored.completedAt, completed.completedAt);
    });

    test('legacy completed tasks adopt their previous update time on edit', () {
      final legacy = Task(
        id: 'task-legacy-completed',
        title: 'Old completed task',
        status: TaskStatus.completed,
        createdAt: now,
        updatedAt: DateTime.utc(2026, 10, 2),
      );

      expect(legacy.completedAt, isNull);
      expect(
        legacy.copyWith(title: 'Edited').completedAt,
        DateTime.utc(2026, 10, 2),
      );
    });
  });
}
