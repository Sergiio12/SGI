// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import '../utils/localization.dart';
import 'package:flutter/material.dart';

import '../models/dashboard_data.dart';
import '../models/goal.dart';
import '../models/note.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../core/result.dart';
import 'goals_provider.dart';
import 'notes_provider.dart';
import 'projects_provider.dart';
import 'tasks_provider.dart';

class DashboardProvider extends ChangeNotifier {
  final TasksProvider _tasksProvider;
  final ProjectsProvider _projectsProvider;
  final NotesProvider _notesProvider;
  final GoalsProvider _goalsProvider;

  DashboardData? _data;
  bool _dirty = true;
  bool _isComputing = false;

  DashboardProvider({
    required TasksProvider tasksProvider,
    required ProjectsProvider projectsProvider,
    required NotesProvider notesProvider,
    required GoalsProvider goalsProvider,
  }) : _tasksProvider = tasksProvider,
       _projectsProvider = projectsProvider,
       _notesProvider = notesProvider,
       _goalsProvider = goalsProvider {
    tasksProvider.addListener(_onDataChanged);
    projectsProvider.addListener(_onDataChanged);
    notesProvider.addListener(_onDataChanged);
    goalsProvider.addListener(_onDataChanged);
    _scheduleCompute();
  }

  DashboardData get data {
    if (_dirty && !_isComputing) {
      _scheduleCompute();
    }
    return _data ?? _computeSync();
  }

  Timer? _debounceTimer;
  Timer? _minuteTimer;
  int _listenerCount = 0;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _listenerCount++;
    // Overdue is time-based: a task due at 10:00 has to start counting at
    // 10:00 even if nobody edits a record. Only run the tick while a screen
    // is actually listening; otherwise it is a wake-up every minute for
    // nothing.
    _minuteTimer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => _onDataChanged(),
    );
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (_listenerCount > 0) _listenerCount--;
    if (_listenerCount == 0) {
      _minuteTimer?.cancel();
      _minuteTimer = null;
    }
  }

  void _onDataChanged() {
    _dirty = true;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(_computeAsync());
    });
  }

  void _scheduleCompute() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(Duration.zero, _computeAsync);
  }

  Future<void> _computeAsync() async {
    if (_isComputing) return;
    _isComputing = true;

    try {
      final tasks = List<Task>.from(_tasksProvider.tasks);
      final projects = List<Project>.from(_projectsProvider.projects);
      final notes = _notesProvider.notes;
      final goals = _goalsProvider.goals;

      _data = _buildDashboardData(tasks, projects, notes, goals);
      _dirty = false;
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorDashboardCompute,
        code: 'DASHBOARD_DATA',
        stackTrace: s,
      ).log();
    } finally {
      _isComputing = false;
      notifyListeners();
    }
  }

  DashboardData _computeSync() {
    final tasks = List<Task>.from(_tasksProvider.tasks);
    final projects = List<Project>.from(_projectsProvider.projects);
    final notes = _notesProvider.notes;
    final goals = _goalsProvider.goals;

    return _buildDashboardData(tasks, projects, notes, goals);
  }

  DashboardData _buildDashboardData(
    List<Task> tasks,
    List<Project> projects,
    List<Note> notes,
    List<Goal> goals,
  ) {
    final today = DateTime.now();
    // One pass over completed tasks instead of scanning the whole list once
    // per day (28 full scans on every dashboard refresh).
    int dayKey(DateTime date) =>
        date.year * 10000 + date.month * 100 + date.day;
    final completedByDay = <int, int>{};
    for (final task in tasks) {
      if (task.status != TaskStatus.completed) continue;
      final completedAt = task.completedAt ?? task.updatedAt;
      final key = dayKey(completedAt);
      completedByDay[key] = (completedByDay[key] ?? 0) + 1;
    }
    final last28Counts = List.generate(28, (i) {
      final day = DateTime(today.year, today.month, today.day - (27 - i));
      return completedByDay[dayKey(day)] ?? 0;
    });
    final last7Counts = last28Counts.sublist(21);

    // The hero ring is labelled as today's progress. It previously used every
    // future task, so adding a task due next month could make today's score
    // drop and a fully completed day could show 0/0. Count only tasks due on
    // the current calendar day (cancelled tasks do not belong to the plan).
    final todayTasks = tasks.where((t) {
      final d = t.dueDate;
      return d != null &&
          d.year == today.year &&
          d.month == today.month &&
          d.day == today.day &&
          t.status != TaskStatus.cancelled;
    }).toList();
    final completedToday = todayTasks
        .where((t) => t.status == TaskStatus.completed)
        .length;
    final totalToday = todayTasks.length;
    final todayProgress = totalToday == 0 ? 0.0 : (completedToday / totalToday);

    final activeTasksCount = tasks.where((t) => t.isActive).length;
    final totalTasksCount = tasks.length;
    final doneTasksCount = tasks
        .where((t) => t.status == TaskStatus.completed)
        .length;
    final tasksProgressVal = totalTasksCount == 0
        ? 0.0
        : (doneTasksCount / totalTasksCount);
    final tasksProgressPercent = (tasksProgressVal * 100).toInt();

    final activeProjectsCount = projects
        .where((p) => p.status == ProjectStatus.active)
        .length;
    final totalProjectsCount = projects.length;
    final completedProjectsCount = projects
        .where((p) => p.status == ProjectStatus.completed)
        .length;
    final projectsProgressVal = totalProjectsCount == 0
        ? 0.0
        : (completedProjectsCount / totalProjectsCount);
    final projectsProgressPercent = (projectsProgressVal * 100).toInt();

    final activeGoalsCount = goals.length;
    final averageGoalProgress = goals.isEmpty
        ? 0.0
        : (goals.map((g) => g.progress).reduce((a, b) => a + b)) / goals.length;
    final averageGoalProgressPercent = (averageGoalProgress * 100).toInt();

    final totalNotesCount = notes.length;
    final notesNotebooksCount = notes.map((n) => n.notebook).toSet().length;

    final overdueTasks = tasks.where((t) => t.isOverdue).toList();

    return DashboardData(
      activeTasksCount: activeTasksCount,
      totalTasksCount: totalTasksCount,
      tasksProgressVal: tasksProgressVal,
      tasksProgressPercent: tasksProgressPercent,
      activeProjectsCount: activeProjectsCount,
      totalProjectsCount: totalProjectsCount,
      projectsProgressVal: projectsProgressVal,
      projectsProgressPercent: projectsProgressPercent,
      completedProjectsCount: completedProjectsCount,
      activeGoalsCount: activeGoalsCount,
      averageGoalProgress: averageGoalProgress,
      averageGoalProgressPercent: averageGoalProgressPercent,
      totalNotesCount: totalNotesCount,
      notesNotebooksCount: notesNotebooksCount,
      todayProgress: todayProgress,
      completedUpcomingTasks: completedToday,
      totalUpcomingTasks: totalToday,
      last28Counts: last28Counts,
      last7Counts: last7Counts,
      overdueTasks: overdueTasks,
    );
  }

  @override
  void dispose() {
    _tasksProvider.removeListener(_onDataChanged);
    _projectsProvider.removeListener(_onDataChanged);
    _notesProvider.removeListener(_onDataChanged);
    _goalsProvider.removeListener(_onDataChanged);
    _debounceTimer?.cancel();
    _minuteTimer?.cancel();
    super.dispose();
  }
}
