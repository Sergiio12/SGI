// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/models/goal.dart';
import 'package:second_brain/models/note.dart';
import 'package:second_brain/models/project.dart';
import 'package:second_brain/models/task.dart';
import 'package:second_brain/utils/project_rules.dart';
import 'package:second_brain/utils/status_helpers.dart';

Project _project(
  String id, {
  String? title,
  ProjectStatus status = ProjectStatus.active,
  TaskPriority priority = TaskPriority.medium,
  DateTime? deadline,
  DateTime? updatedAt,
  List<String> goalIds = const [],
  List<String> taskIds = const [],
  List<String> noteIds = const [],
  List<String> tags = const [],
}) => Project(
  id: id,
  title: title ?? id,
  status: status,
  priority: priority,
  deadline: deadline,
  goalIds: goalIds,
  taskIds: taskIds,
  noteIds: noteIds,
  tags: tags,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: updatedAt ?? DateTime(2026, 1, 1),
);

Task _task(
  String id, {
  String? projectId,
  TaskStatus status = TaskStatus.pending,
  DateTime? dueDate,
}) => Task(
  id: id,
  title: id,
  status: status,
  projectId: projectId,
  dueDate: dueDate,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

void main() {
  group('projectProgress', () {
    test('completed is 100% even without tasks', () {
      expect(
        projectProgress(
          _project('done', status: ProjectStatus.completed),
          completedTasks: 0,
          totalTasks: 0,
        ),
        1.0,
      );
    });

    test('non-completed without tasks is 0%', () {
      for (final status in [
        ProjectStatus.active,
        ProjectStatus.paused,
        ProjectStatus.abandoned,
      ]) {
        expect(
          projectProgress(
            _project('empty', status: status),
            completedTasks: 0,
            totalTasks: 0,
          ),
          0.0,
        );
      }
    });

    test('other projects use completed / total', () {
      expect(
        projectProgress(
          _project('active'),
          completedTasks: 2,
          totalTasks: 3,
        ),
        closeTo(2 / 3, 0.000001),
      );
    });
  });

  group('compareProjectsForSort', () {
    final progress = <String, double>{
      'b': 0.2,
      'a': 0.8,
      'c': 0.2,
      'd': 0.5,
    };
    final projects = [
      _project(
        'b',
        title: 'Beta',
        priority: TaskPriority.high,
        deadline: DateTime(2026, 3, 10),
        updatedAt: DateTime(2026, 11, 2),
      ),
      _project(
        'a',
        title: 'Alpha',
        priority: TaskPriority.low,
        deadline: DateTime(2026, 1, 5),
        updatedAt: DateTime(2026, 11, 1),
      ),
      _project(
        'd',
        title: 'Delta',
        priority: TaskPriority.urgent,
        updatedAt: DateTime(2026, 11, 4),
      ),
      _project(
        'c',
        title: 'Gamma',
        priority: TaskPriority.medium,
        deadline: DateTime(2026, 2, 1),
        updatedAt: DateTime(2026, 11, 3),
      ),
    ];

    List<String> order(ProjectSortField field, bool ascending) {
      final list = [...projects]..sort(
        (a, b) => compareProjectsForSort(
          a,
          b,
          field: field,
          ascending: ascending,
          progressOf: (p) => progress[p.id]!,
        ),
      );
      return list.map((p) => p.id).toList();
    }

    test('title follows the requested direction', () {
      expect(order(ProjectSortField.title, true), ['a', 'b', 'd', 'c']);
      expect(order(ProjectSortField.title, false), ['c', 'd', 'b', 'a']);
    });

    test('deadline dates reverse but null stays last in both directions', () {
      expect(order(ProjectSortField.deadline, true), ['a', 'c', 'b', 'd']);
      expect(order(ProjectSortField.deadline, false), ['b', 'c', 'a', 'd']);
    });

    test('progress and priority flip once and are deterministic on ties', () {
      expect(order(ProjectSortField.progress, true), ['b', 'c', 'd', 'a']);
      expect(order(ProjectSortField.progress, false), ['a', 'd', 'c', 'b']);
      expect(order(ProjectSortField.priority, true), ['a', 'c', 'b', 'd']);
      expect(order(ProjectSortField.priority, false), ['d', 'b', 'c', 'a']);
    });

    test('updatedAt ascending is oldest first and descending newest first', () {
      expect(order(ProjectSortField.updatedAt, true), ['a', 'b', 'c', 'd']);
      expect(order(ProjectSortField.updatedAt, false), ['d', 'c', 'b', 'a']);
    });
  });

  group('metrics rules', () {
    final now = DateTime(2026, 12, 16, 15, 30);
    final projects = [
      _project('today', deadline: DateTime(2026, 12, 16)),
      _project('future', deadline: DateTime(2026, 12, 20)),
      _project('past', deadline: DateTime(2026, 12, 15)),
      _project(
        'paused',
        status: ProjectStatus.paused,
        deadline: DateTime(2026, 12, 18),
      ),
      _project(
        'completed',
        status: ProjectStatus.completed,
        deadline: DateTime(2026, 12, 19),
      ),
      _project('active'),
      _project('abandoned', status: ProjectStatus.abandoned),
    ];

    test('upcoming deadlines only include active projects today or later', () {
      final upcoming = upcomingProjectDeadlines(projects, now: now);
      expect(upcoming.map((p) => p.id).toList(), ['today', 'future']);
    });

    test('overdue project count excludes orphans, terminal projects and done tasks', () {
      final tasks = [
        _task(
          'overdue-active',
          projectId: 'today',
          dueDate: DateTime(2026, 12, 15),
        ),
        _task(
          'overdue-paused',
          projectId: 'paused',
          dueDate: DateTime(2026, 12, 14),
        ),
        _task(
          'done-active',
          projectId: 'future',
          status: TaskStatus.completed,
          dueDate: DateTime(2026, 12, 14),
        ),
        _task(
          'cancelled-active',
          projectId: 'future',
          status: TaskStatus.cancelled,
          dueDate: DateTime(2026, 12, 14),
        ),
        _task(
          'overdue-abandoned',
          projectId: 'abandoned',
          dueDate: DateTime(2026, 12, 14),
        ),
        _task(
          'overdue-completed-project',
          projectId: 'completed',
          dueDate: DateTime(2026, 12, 14),
        ),
        _task('orphan', projectId: 'missing', dueDate: DateTime(2026, 12, 14)),
        _task(
          'due-today',
          projectId: 'future',
          dueDate: DateTime(2026, 12, 16),
        ),
      ];
      expect(
        overdueProjectIdsInFollowUp(projects, tasks, now: now),
        {'today', 'paused'},
      );
    });
  });

  test('linked relation helpers combine direct and reverse ids without duplicates', () {
    final project = _project(
      'p',
      taskIds: const ['t1'],
      noteIds: const ['n1'],
      goalIds: const ['g1'],
    );
    final tasks = [
      _task('t1', projectId: 'p'),
      _task('t2', projectId: 'p'),
      _task('other', projectId: 'other'),
    ];
    final notes = [
      Note(
        id: 'n1',
        title: 'n1',
        projectId: 'p',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
      Note(
        id: 'n2',
        title: 'n2',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    ];
    final goals = [
      Goal(
        id: 'g1',
        title: 'g1',
        projectIds: const ['p'],
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
      Goal(
        id: 'g2',
        title: 'g2',
        projectIds: const [],
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    ];
    expect(linkedTasksForProject(project, tasks).map((t) => t.id), ['t1', 't2']);
    expect(linkedNotesForProject(project, notes).map((n) => n.id), ['n1']);
    expect(linkedGoalsForProject(project, goals).map((g) => g.id), ['g1']);
  });

  test('deadline validation compares calendar days', () {
    final start = DateTime(2026, 12, 16, 23, 30);
    expect(isProjectDeadlineValid(start, null), isTrue);
    expect(isProjectDeadlineValid(start, DateTime(2026, 12, 16)), isTrue);
    expect(isProjectDeadlineValid(start, DateTime(2026, 12, 17)), isTrue);
    expect(isProjectDeadlineValid(start, DateTime(2026, 12, 15)), isFalse);
  });

  test('migrateProjectTagIds is conservative, deduplicated and idempotent', () {
    const input = [
      'Lanzamiento',
      'Launch',
      'Aprendizaje',
      'Learning',
      'Evento',
      'Event',
      'custom-id',
      'custom-id',
      'IdDesconocido',
    ];
    final migrated = migrateProjectTagIds(input);
    expect(migrated, [
      'project_launch',
      'project_learning',
      'project_event',
      'custom-id',
      'IdDesconocido',
    ]);
    expect(migrateProjectTagIds(migrated), migrated);
    expect(migrateProjectTagIds(const ['project_launch']), ['project_launch']);
  });

  test('semantic color helpers map every enum by value in both themes', () {
    for (final colors in [BrainColors.light(), BrainColors.dark()]) {
      expect(projectStatusColor(ProjectStatus.active, colors), colors.blue);
      expect(projectStatusColor(ProjectStatus.paused, colors), colors.orange);
      expect(projectStatusColor(ProjectStatus.completed, colors), colors.green);
      expect(projectStatusColor(ProjectStatus.abandoned, colors), colors.red);
      expect(projectPlannedColor(colors), colors.cyan);
      expect(projectPriorityColor(TaskPriority.low, colors), colors.priorityNone);
      expect(
        projectPriorityColor(TaskPriority.medium, colors),
        colors.priorityMedium,
      );
      expect(projectPriorityColor(TaskPriority.high, colors), colors.orange);
      expect(
        projectPriorityColor(TaskPriority.urgent, colors),
        colors.priorityHigh,
      );
    }
  });
}
