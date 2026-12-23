// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../models/goal.dart';
import '../models/note.dart';
import '../models/project.dart';
import '../models/task.dart';

/// Project rules shared by every surface (list, board, detail, metrics and
/// exporters) so the same project always reports the same derived values.

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// A completed project is finished, even when it has no tasks. Any other
/// project without tasks has made no measurable progress yet.
double projectProgress(
  Project project, {
  required int completedTasks,
  required int totalTasks,
}) {
  if (project.status == ProjectStatus.completed) return 1.0;
  if (totalTasks <= 0) return 0.0;
  return (completedTasks / totalTasks).clamp(0.0, 1.0);
}

/// Returns false only when the deadline is on an earlier calendar day than
/// the start date; both values are compared as date-only days.
bool isProjectDeadlineValid(DateTime startDate, DateTime? deadline) {
  if (deadline == null) return true;
  return !dateOnly(deadline).isBefore(dateOnly(startDate));
}

enum ProjectSortField { updatedAt, title, deadline, progress, priority }

int _titleCompare(Project a, Project b) {
  final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
  if (byTitle != 0) return byTitle;
  return a.id.compareTo(b.id);
}

/// Compares two projects using one base direction. Null deadlines always sort
/// after dated projects, regardless of the ascending/descending flag.
int compareProjectsForSort(
  Project a,
  Project b, {
  required ProjectSortField field,
  required bool ascending,
  required double Function(Project project) progressOf,
}) {
  int cmp;
  switch (field) {
    case ProjectSortField.title:
      return ascending ? _titleCompare(a, b) : -_titleCompare(a, b);
    case ProjectSortField.deadline:
      final aDeadline = a.deadline;
      final bDeadline = b.deadline;
      if (aDeadline == null && bDeadline == null) {
        return ascending ? _titleCompare(a, b) : -_titleCompare(a, b);
      }
      if (aDeadline == null) return 1;
      if (bDeadline == null) return -1;
      cmp = dateOnly(aDeadline).compareTo(dateOnly(bDeadline));
    case ProjectSortField.progress:
      final aProgress = progressOf(a);
      final bProgress = progressOf(b);
      cmp = aProgress.compareTo(bProgress);
    case ProjectSortField.priority:
      cmp = a.priority.index.compareTo(b.priority.index);
    case ProjectSortField.updatedAt:
      cmp = a.updatedAt.compareTo(b.updatedAt);
  }
  if (cmp == 0) {
    final tie = _titleCompare(a, b);
    return ascending ? tie : -tie;
  }
  return ascending ? cmp : -cmp;
}

/// Projects whose deadline is today or in the future. Only active projects
/// are considered "upcoming"; overdue and non-active projects are excluded.
List<Project> upcomingProjectDeadlines(
  Iterable<Project> projects, {
  required DateTime now,
}) {
  final today = dateOnly(now);
  final upcoming = projects
      .where((project) {
        if (project.status != ProjectStatus.active) return false;
        final deadline = project.deadline;
        if (deadline == null) return false;
        return !dateOnly(deadline).isBefore(today);
      })
      .toList()
    ..sort((a, b) {
      final byDate = dateOnly(a.deadline!).compareTo(dateOnly(b.deadline!));
      if (byDate != 0) return byDate;
      return _titleCompare(a, b);
    });
  return upcoming;
}

/// Counts distinct projects in follow-up (active or paused) that have at least
/// one overdue, not completed/cancelled task. Orphan task links and terminal
/// projects (completed or abandoned) never count.
Set<String> overdueProjectIdsInFollowUp(
  Iterable<Project> projects,
  Iterable<Task> tasks, {
  required DateTime now,
}) {
  final tracked = <String>{
    for (final project in projects)
      if (project.status == ProjectStatus.active ||
          project.status == ProjectStatus.paused)
        project.id,
  };
  return tasks
      .where((task) {
        final projectId = task.projectId;
        return projectId != null &&
            tracked.contains(projectId) &&
            task.isOverdueAt(now);
      })
      .map((task) => task.projectId!)
      .toSet();
}

/// The task tab, header counters and relation panel all use this union: the
/// direct foreign key and the legacy reverse id list.
List<Task> linkedTasksForProject(Project project, Iterable<Task> tasks) {
  final result = <Task>[];
  final seen = <String>{};
  for (final task in tasks) {
    if (task.projectId == project.id || project.taskIds.contains(task.id)) {
      if (seen.add(task.id)) result.add(task);
    }
  }
  return result;
}

List<Note> linkedNotesForProject(Project project, Iterable<Note> notes) {
  final result = <Note>[];
  final seen = <String>{};
  for (final note in notes) {
    if (note.projectId == project.id || project.noteIds.contains(note.id)) {
      if (seen.add(note.id)) result.add(note);
    }
  }
  return result;
}

List<Goal> linkedGoalsForProject(Project project, Iterable<Goal> goals) {
  final result = <Goal>[];
  final seen = <String>{};
  for (final goal in goals) {
    if (goal.projectIds.contains(project.id) ||
        project.goalIds.contains(goal.id)) {
      if (seen.add(goal.id)) result.add(goal);
    }
  }
  return result;
}

const Map<String, String> _legacyProjectTagAliases = {
  'Lanzamiento': 'project_launch',
  'Launch': 'project_launch',
  'Aprendizaje': 'project_learning',
  'Learning': 'project_learning',
  'Evento': 'project_event',
  'Event': 'project_event',
};

/// Conservative, idempotent migration for historical template labels stored
/// as tag names. Unknown values are kept verbatim; duplicates are removed.
List<String> migrateProjectTagIds(Iterable<String> tags) {
  final result = <String>[];
  final seen = <String>{};
  for (final raw in tags) {
    final key = raw.trim();
    final mapped = _legacyProjectTagAliases[key] ?? raw;
    if (mapped.isEmpty) continue;
    if (seen.add(mapped)) result.add(mapped);
  }
  return result;
}
