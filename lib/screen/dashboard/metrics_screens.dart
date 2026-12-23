// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../../config/design/app_colors.dart';
import '../../models/goal.dart';
import '../../models/project.dart';
import '../../models/task.dart';
import '../../providers/goals_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/format_prefs.dart';
import '../../utils/project_rules.dart';
import '../../widgets/stat_tile.dart';

class TaskMetricsScreen extends StatelessWidget {
  const TaskMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final tasksProvider = context.watch<TasksProvider>();
    final totalTasks = tasksProvider.tasks.length;
    final completedTasks = tasksProvider.doneTasks.length;
    final pendingTasks = tasksProvider.todoTasks.length;
    final overdueTasks = tasksProvider.overdueTasks.length;
    final dueTodayTasks = tasksProvider.todayTasks.length;
    final urgentTasks = tasksProvider.urgentTasks.length;
    final completionRate = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;
    final keyTasks = tasksProvider.focusTasks.take(3).toList();

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colors.scaffoldBackground.withValues(alpha: 0.95),
        title: Text(l10n.metricsTasksTitle),
      ),
      body: SafeArea(
        child: _RefreshableList(
          onRefresh: tasksProvider.loadTasks,
          children: [
            const SizedBox(height: 4),
            Text(
              l10n.metricsTasksSubtitle,
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
            const SizedBox(height: 18),
            StatGrid(
              tileHeight: 132,
              children: [
                StatTile(
                  icon: Icons.checklist_rounded,
                  label: l10n.total,
                  value: '$totalTasks',
                  color: colors.blue,
                ),
                StatTile(
                  icon: Icons.check_circle_outline_rounded,
                  label: AppLocalizations.of(context).completedTasks,
                  value: '$completedTasks',
                  color: colors.green,
                  progress: completionRate,
                  progressLabel: l10n.metricsCompletedPercent(
                    (completionRate * 100).round(),
                  ),
                ),
                StatTile(
                  icon: Icons.pending_actions_rounded,
                  label: AppLocalizations.of(context).pendingTasks,
                  value: '$pendingTasks',
                  color: colors.orange,
                  progress: totalTasks == 0 ? 0 : pendingTasks / totalTasks,
                  progressLabel: l10n.metricsShareOfTotal(
                    pendingTasks,
                    totalTasks,
                  ),
                ),
                StatTile(
                  icon: Icons.priority_high_rounded,
                  label: AppLocalizations.of(context).priorityUrgent,
                  value: '$urgentTasks',
                  color: colors.red,
                  progress: totalTasks == 0 ? 0 : urgentTasks / totalTasks,
                  progressLabel: l10n.metricsShareOfTotal(
                    urgentTasks,
                    totalTasks,
                  ),
                ),
                StatTile(
                  icon: Icons.today_rounded,
                  label: AppLocalizations.of(context).today,
                  value: '$dueTodayTasks',
                  color: colors.accent,
                ),
                StatTile(
                  icon: Icons.warning_amber_rounded,
                  label: AppLocalizations.of(context).overdueTasks,
                  value: '$overdueTasks',
                  color: colors.red.withValues(alpha: 0.8),
                  progress: totalTasks == 0 ? 0 : overdueTasks / totalTasks,
                  progressLabel: l10n.metricsShareOfTotal(
                    overdueTasks,
                    totalTasks,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _MetricSummaryCard(
              title: l10n.overallProgress,
              description: l10n.metricsCompletionSummary(
                (completionRate * 100).toInt(),
              ),
              accent: colors.green,
            ),
            const SizedBox(height: 18),
            _StatusPie(
              title: l10n.tasksByStatus,
              counts: {
                l10n.statusPending: pendingTasks,
                l10n.statusInProgress: tasksProvider.inProgressTasks.length,
                l10n.statusCompleted: completedTasks,
                l10n.statusCancelled: tasksProvider.cancelledTasks.length,
              },
              colors: [
                colors.orange,
                colors.blue,
                colors.green,
                colors.textTertiary,
              ],
            ),
            const SizedBox(height: 18),
            _PriorityBars(tasks: tasksProvider.tasks),
            const SizedBox(height: 18),
            _SectionTitle(title: l10n.focusTasks),
            const SizedBox(height: 10),
            if (keyTasks.isEmpty)
              _EmptyMetricCard(
                icon: Icons.check_circle_outline,
                title: l10n.nothingUrgent,
                subtitle: l10n.noFocusTasksMsg,
              )
            else
              Column(
                children: keyTasks.map((task) {
                  return _TaskSummaryRow(task: task);
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class ProjectMetricsScreen extends StatelessWidget {
  const ProjectMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final projectsProvider = context.watch<ProjectsProvider>();
    final tasksProvider = context.watch<TasksProvider>();

    final totalProjects = projectsProvider.projects.length;
    final activeProjects = projectsProvider.activeProjects.length;
    final completedProjects = projectsProvider.completedProjects.length;
    final pausedProjects = projectsProvider.pausedProjects.length;
    final abandonedProjects = projectsProvider.abandonedProjects.length;
    final now = DateTime.now();
    final overdueProjectCount = overdueProjectIdsInFollowUp(
      projectsProvider.projects,
      tasksProvider.tasks,
      now: now,
    ).length;
    final upcomingProjects = upcomingProjectDeadlines(
      projectsProvider.projects,
      now: now,
    ).take(3).toList();

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colors.scaffoldBackground.withValues(alpha: 0.95),
        title: Text(l10n.metricsProjectsTitle),
      ),
      body: SafeArea(
        child: _RefreshableList(
          onRefresh: () async {
            await Future.wait([
              projectsProvider.loadProjects(),
              tasksProvider.loadTasks(),
            ]);
          },
          children: [
            const SizedBox(height: 4),
            Text(
              l10n.metricsProjectsSubtitle,
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
            const SizedBox(height: 18),
            StatGrid(
              tileHeight: 132,
              children: [
                StatTile(
                  icon: Icons.folder_copy_outlined,
                  label: l10n.total,
                  value: '$totalProjects',
                  color: colors.green,
                ),
                StatTile(
                  icon: Icons.play_circle_outline_rounded,
                  label: AppLocalizations.of(context).active,
                  value: '$activeProjects',
                  color: colors.blue,
                  progress: totalProjects == 0
                      ? 0
                      : activeProjects / totalProjects,
                  progressLabel: l10n.metricsShareOfTotal(
                    activeProjects,
                    totalProjects,
                  ),
                ),
                StatTile(
                  icon: Icons.check_circle_outline_rounded,
                  label: AppLocalizations.of(context).statusCompleted,
                  value: '$completedProjects',
                  color: colors.accent,
                  progress: totalProjects == 0
                      ? 0
                      : completedProjects / totalProjects,
                  progressLabel: l10n.metricsShareOfTotal(
                    completedProjects,
                    totalProjects,
                  ),
                ),
                StatTile(
                  icon: Icons.pause_circle_outline_rounded,
                  label: AppLocalizations.of(context).goalPaused,
                  value: '$pausedProjects',
                  color: colors.orange,
                  progress: totalProjects == 0
                      ? 0
                      : pausedProjects / totalProjects,
                  progressLabel: l10n.metricsShareOfTotal(
                    pausedProjects,
                    totalProjects,
                  ),
                ),
                StatTile(
                  icon: Icons.cancel_outlined,
                  label: AppLocalizations.of(context).goalAbandoned,
                  value: '$abandonedProjects',
                  color: colors.red,
                  progress: totalProjects == 0
                      ? 0
                      : abandonedProjects / totalProjects,
                  progressLabel: l10n.metricsShareOfTotal(
                    abandonedProjects,
                    totalProjects,
                  ),
                ),
                StatTile(
                  icon: Icons.warning_amber_rounded,
                  label: l10n.withOverdueTasks,
                  value: '$overdueProjectCount',
                  color: colors.red.withValues(alpha: 0.8),
                  progress: totalProjects == 0
                      ? 0
                      : overdueProjectCount / totalProjects,
                  progressLabel: l10n.metricsShareOfTotal(
                    overdueProjectCount,
                    totalProjects,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _StatusPie(
              title: l10n.statusDistribution,
              counts: {
                l10n.active: activeProjects,
                l10n.goalPaused: pausedProjects,
                l10n.statusCompleted: completedProjects,
                l10n.goalAbandoned: abandonedProjects,
              },
              colors: [colors.blue, colors.orange, colors.green, colors.red],
            ),
            const SizedBox(height: 18),
            _SectionTitle(title: l10n.upcomingDeadlines),
            const SizedBox(height: 10),
            if (upcomingProjects.isEmpty)
              _EmptyMetricCard(
                icon: Icons.calendar_month_outlined,
                title: l10n.noUpcomingDeadlines,
                subtitle: l10n.noUpcomingDeadlinesMsg,
              )
            else
              Column(
                children: upcomingProjects.map((project) {
                  return _ProjectSummaryRow(project: project);
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class GoalMetricsScreen extends StatelessWidget {
  const GoalMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final goalsProvider = context.watch<GoalsProvider>();
    final goals = goalsProvider.goals;
    final totalGoals = goals.length;
    final completedGoals = goals.where((goal) => goal.progress >= 1).length;
    final monthlyGoals = goals
        .where((goal) => goal.horizon == GoalHorizon.monthly)
        .length;
    final quarterlyGoals = goals
        .where((goal) => goal.horizon == GoalHorizon.quarterly)
        .length;
    final yearlyGoals = goals
        .where((goal) => goal.horizon == GoalHorizon.yearly)
        .length;
    final averageProgress = totalGoals == 0
        ? 0.0
        : goals.map((goal) => goal.progress).reduce((a, b) => a + b) /
              totalGoals;
    final topGoals = [...goals]
      ..sort((a, b) => b.progress.compareTo(a.progress));

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colors.scaffoldBackground.withValues(alpha: 0.95),
        title: Text(l10n.metricsGoalsTitle),
      ),
      body: SafeArea(
        child: _RefreshableList(
          onRefresh: goalsProvider.loadGoals,
          children: [
            const SizedBox(height: 4),
            Text(
              l10n.metricsGoalsSubtitle,
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
            const SizedBox(height: 18),
            StatGrid(
              tileHeight: 132,
              children: [
                StatTile(
                  icon: Icons.flag_outlined,
                  label: l10n.total,
                  value: '$totalGoals',
                  color: colors.accent,
                ),
                StatTile(
                  icon: Icons.check_circle_outline_rounded,
                  label: AppLocalizations.of(context).statusCompleted,
                  value: '$completedGoals',
                  color: colors.green,
                  progress: totalGoals == 0 ? 0 : completedGoals / totalGoals,
                  progressLabel: l10n.metricsShareOfTotal(
                    completedGoals,
                    totalGoals,
                  ),
                ),
                StatTile(
                  icon: Icons.calendar_view_month_rounded,
                  label: AppLocalizations.of(context).goalMonthly,
                  value: '$monthlyGoals',
                  color: colors.blue,
                ),
                StatTile(
                  icon: Icons.calendar_view_week_rounded,
                  label: AppLocalizations.of(context).goalQuarterly,
                  value: '$quarterlyGoals',
                  color: colors.orange,
                ),
                StatTile(
                  icon: Icons.event_rounded,
                  label: AppLocalizations.of(context).goalYearly,
                  value: '$yearlyGoals',
                  color: colors.cyan,
                ),
                StatTile(
                  icon: Icons.donut_large_rounded,
                  label: l10n.average,
                  value: '${(averageProgress * 100).toInt()}%',
                  color: colors.green.withValues(alpha: 0.8),
                  progress: averageProgress.clamp(0.0, 1.0),
                  progressLabel: l10n.metricsAverageProgress(
                    (averageProgress * 100).round(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _StatusPie(
              title: l10n.statsGoalHorizons,
              counts: {
                l10n.goalMonthly: monthlyGoals,
                l10n.goalQuarterly: quarterlyGoals,
                l10n.goalYearly: yearlyGoals,
              },
              colors: [colors.blue, colors.orange, colors.cyan],
            ),
            const SizedBox(height: 18),
            _SectionTitle(title: l10n.mostAdvancedGoals),
            const SizedBox(height: 10),
            if (goals.isEmpty)
              _EmptyMetricCard(
                icon: Icons.flag_outlined,
                title: l10n.noActiveGoals,
                subtitle: l10n.noActiveGoalsMsg,
              )
            else
              Column(
                children: topGoals.take(3).map((goal) {
                  return _GoalSummaryRow(goal: goal);
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class NoteMetricsScreen extends StatelessWidget {
  const NoteMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final notesProvider = context.watch<NotesProvider>();
    final totalNotes = notesProvider.notes.length;
    final pinnedNotes = notesProvider.pinnedNotes.length;
    final recentNotes = notesProvider.recentNotes.length;
    final notebooks = notesProvider.notebooks.length;
    final topNotebooks = notesProvider.notebooks.take(3).toList();

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colors.scaffoldBackground.withValues(alpha: 0.95),
        title: Text(l10n.metricsNotesTitle),
      ),
      body: SafeArea(
        child: _RefreshableList(
          onRefresh: notesProvider.loadNotes,
          children: [
            const SizedBox(height: 4),
            Text(
              l10n.metricsNotesSubtitle,
              style: TextStyle(fontSize: 14, color: colors.textSecondary),
            ),
            const SizedBox(height: 18),
            StatGrid(
              tileHeight: 132,
              children: [
                StatTile(
                  icon: Icons.description_outlined,
                  label: l10n.total,
                  value: '$totalNotes',
                  color: colors.cyan,
                ),
                StatTile(
                  icon: Icons.push_pin_rounded,
                  label: l10n.pinnedNotes,
                  value: '$pinnedNotes',
                  color: colors.accent,
                  progress: totalNotes == 0 ? 0 : pinnedNotes / totalNotes,
                  progressLabel: l10n.metricsShareOfTotal(
                    pinnedNotes,
                    totalNotes,
                  ),
                ),
                StatTile(
                  icon: Icons.schedule_rounded,
                  label: AppLocalizations.of(context).sortRecent,
                  value: '$recentNotes',
                  color: colors.blue,
                  progress: totalNotes == 0 ? 0 : recentNotes / totalNotes,
                  progressLabel: l10n.metricsShareOfTotal(
                    recentNotes,
                    totalNotes,
                  ),
                ),
                StatTile(
                  icon: Icons.menu_book_outlined,
                  label: AppLocalizations.of(context).notebook,
                  value: '$notebooks',
                  color: colors.green,
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionTitle(title: l10n.topNotebooks),
            const SizedBox(height: 10),
            if (topNotebooks.isEmpty)
              _EmptyMetricCard(
                icon: Icons.menu_book_outlined,
                title: l10n.noNotebooks,
                subtitle: l10n.noNotebooksMsg,
              )
            else
              Column(
                children: topNotebooks.map((notebook) {
                  return _SimpleSummaryRow(
                    title: notebook,
                    subtitle: l10n.activeNotebook,
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricSummaryCard extends StatelessWidget {
  final String title;
  final String description;
  final Color accent;

  const _MetricSummaryCard({
    required this.title,
    required this.description,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: 0.13), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(
              fontSize: 13,
              color: colors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: colors.textPrimary,
        ),
      ),
    );
  }
}

class _EmptyMetricCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyMetricCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: colors.textSecondary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskSummaryRow extends StatelessWidget {
  final Task task;

  const _TaskSummaryRow({required this.task});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            task.title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                task.dueDate != null
                    ? FormatPrefs.formatDate(task.dueDate!)
                    : AppLocalizations.of(context).noDueDate,
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
              const SizedBox(width: 12),
              if (task.isOverdue)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    AppLocalizations.of(context).overdue,
                    style: TextStyle(fontSize: 11, color: colors.textPrimary),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProjectSummaryRow extends StatelessWidget {
  final Project project;

  const _ProjectSummaryRow({required this.project});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            project.title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            project.deadline != null
                ? l10n.deliveryDate(
                    DateFormat.yMd(l10n.localeName).format(project.deadline!),
                  )
                : AppLocalizations.of(context).noDueDate,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _GoalSummaryRow extends StatelessWidget {
  final Goal goal;

  const _GoalSummaryRow({required this.goal});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            goal.title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: Text(
                  '${(goal.progress * 100).toInt()}% ${goal.metricLabel}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                goal.progress >= 1
                    ? AppLocalizations.of(context).statusCompleted
                    : AppLocalizations.of(context).statusInProgress,
                style: TextStyle(
                  fontSize: 12,
                  color: goal.progress >= 1
                      ? colors.readableText(colors.green)
                      : colors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimpleSummaryRow extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SimpleSummaryRow({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _StatusPie extends StatelessWidget {
  final String title;
  final Map<String, int> counts;
  final List<Color> colors;

  const _StatusPie({
    required this.title,
    required this.counts,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final themeColors = BrainColors.of(context);
    final visible = counts.entries.where((entry) => entry.value > 0).toList();
    final total = visible.fold<int>(0, (sum, entry) => sum + entry.value);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: themeColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: themeColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: themeColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (total == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  AppLocalizations.of(context).noData,
                  style: TextStyle(
                    fontSize: 13,
                    color: themeColors.textTertiary,
                  ),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 170,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 42,
                  sections: [
                    for (var index = 0; index < visible.length; index++)
                      PieChartSectionData(
                        value: visible[index].value.toDouble(),
                        color: colors[index % colors.length],
                        radius: 30,
                        title:
                            '${(visible[index].value / total * 100).round()}%',
                        titleStyle: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: themeColors.onAccent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (var index = 0; index < visible.length; index++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: colors[index % colors.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${visible[index].key} (${visible[index].value})',
                        style: TextStyle(
                          fontSize: 11,
                          color: themeColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PriorityBars extends StatelessWidget {
  final List<Task> tasks;

  const _PriorityBars({required this.tasks});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final counts = {
      TaskPriority.urgent: 0,
      TaskPriority.high: 0,
      TaskPriority.medium: 0,
      TaskPriority.low: 0,
    };
    for (final task in tasks) {
      if (!task.isActive) continue;
      counts[task.priority] = (counts[task.priority] ?? 0) + 1;
    }
    final highest = counts.values.fold<int>(1, (max, value) {
      return value > max ? value : max;
    });
    final labels = {
      TaskPriority.urgent: l10n.priorityUrgent,
      TaskPriority.high: l10n.priorityHigh,
      TaskPriority.medium: l10n.priorityMedium,
      TaskPriority.low: l10n.priorityLow,
    };
    final palette = {
      TaskPriority.urgent: colors.red,
      TaskPriority.high: colors.priorityHigh,
      TaskPriority.medium: colors.priorityMedium,
      TaskPriority.low: colors.priorityLow,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sortPriority,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (final priority in counts.keys)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 78,
                    child: Text(
                      labels[priority]!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: counts[priority]! / highest,
                        minHeight: 7,
                        backgroundColor: colors.surfaceVariant,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette[priority]!,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${counts[priority]}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Metrics screens all show one padded list; pull-to-refresh lives here so the
/// four of them share the same loading behaviour.
class _RefreshableList extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final List<Widget> children;

  const _RefreshableList({required this.onRefresh, required this.children});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: children,
      ),
    );
  }
}
