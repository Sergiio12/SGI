// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/event.dart';
import '../../models/goal.dart';
import '../../models/note.dart';
import '../../models/project.dart';
import '../../models/task.dart';
import '../../providers/events_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/goals_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/projects_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tasks_provider.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/app_chrome.dart';

/// A focused weekly check-in: what is overdue, what is coming, which projects
/// need a next step and how the month's money looks. It is intentionally
/// read-only and links back to the module where each item can be edited.
class WeeklyReviewScreen extends StatelessWidget {
  const WeeklyReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final tasksProv = context.watch<TasksProvider>();
    final projectsProv = context.watch<ProjectsProvider>();
    final goalsProv = context.watch<GoalsProvider>();
    final eventsProv = context.watch<EventsProvider>();
    final notesProv = context.watch<NotesProvider>();
    final financeProv = context.watch<FinanceProvider>();
    final settings = context.watch<SettingsProvider>();

    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final weekStart = startOfWeek(today, weekStart: settings.weekStart);
    final weekEnd = addCalendarDays(weekStart, 6);
    final nextWeekEnd = addCalendarDays(weekStart, 7);

    final overdue = tasksProv.overdueTasks.take(5).toList();
    final dueThisWeek = tasksProv.tasks.where((task) {
      if (task.isDeleted || task.dueDate == null) return false;
      if (task.status == TaskStatus.completed ||
          task.status == TaskStatus.cancelled) {
        return false;
      }
      final due = DateTime(
        task.dueDate!.year,
        task.dueDate!.month,
        task.dueDate!.day,
      );
      return !due.isBefore(todayStart) && due.isBefore(nextWeekEnd);
    }).toList()..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final activeProjects = projectsProv.activeProjects.take(5).toList();
    final projectsWithoutNextAction = activeProjects.where((project) {
      final projectTasks = tasksProv.getTasksByProject(project.id);
      return !projectTasks.any(
        (task) =>
            !task.isDeleted &&
            task.status != TaskStatus.completed &&
            task.status != TaskStatus.cancelled,
      );
    }).length;
    final goals =
        goalsProv.goals
            .where((goal) => !goal.isDeleted && goal.progress < 1)
            .toList()
          ..sort((a, b) => a.progress.compareTo(b.progress));
    final events = eventsProv.activeEvents.where((event) {
      final start = DateTime(
        event.startDate.year,
        event.startDate.month,
        event.startDate.day,
      );
      final end = event.endDate == null
          ? start
          : DateTime(
              event.endDate!.year,
              event.endDate!.month,
              event.endDate!.day,
            );
      return !end.isBefore(weekStart) && !start.isAfter(weekEnd);
    }).toList()..sort((a, b) => a.startDate.compareTo(b.startDate));
    final recentNotes = notesProv.recentNotes.take(3).toList();
    final monthTransactions = financeProv.getTransactionsForMonth(
      today.year,
      today.month,
    );
    final monthIncome = financeProv.getTotalIncome(monthTransactions);
    final monthExpenses = financeProv.getTotalExpenses(monthTransactions);
    final monthBalance = financeProv.getBalance(monthTransactions);
    final completedThisWeek = tasksProv.tasks.where((task) {
      if (task.isDeleted || task.status != TaskStatus.completed) return false;
      final updated = DateTime(
        task.updatedAt.year,
        task.updatedAt.month,
        task.updatedAt.day,
      );
      return !updated.isBefore(weekStart) && !updated.isAfter(weekEnd);
    }).length;

    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: AppBar(title: Text(l10n.weeklyReviewTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            _ReviewHeader(
              weekLabel:
                  '${FormatPrefs.formatDate(weekStart)} – ${FormatPrefs.formatDate(weekEnd)}',
              overdueCount: overdue.length,
              dueThisWeekCount: dueThisWeek.length,
              activeProjectsCount: activeProjects.length,
              completedThisWeek: completedThisWeek,
            ),
            const SizedBox(height: 18),
            _ReviewSection(
              icon: Icons.warning_amber_rounded,
              title: l10n.weeklyReviewOverdue,
              count: overdue.length,
              actionLabel: l10n.weeklyReviewOpenTasks,
              onAction: () => AppNavigation.openTab(context, 'tasks'),
              child: overdue.isEmpty
                  ? _ReviewEmpty(text: l10n.weeklyReviewNoOverdue)
                  : Column(
                      children: [
                        for (final task in overdue)
                          _ReviewTaskTile(
                            task: task,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/task',
                              arguments: task.id,
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.event_available_rounded,
              title: l10n.weeklyReviewDueThisWeek,
              count: dueThisWeek.length,
              actionLabel: l10n.weeklyReviewOpenTasks,
              onAction: () => AppNavigation.openTab(context, 'tasks'),
              child: dueThisWeek.isEmpty
                  ? _ReviewEmpty(text: l10n.weeklyReviewNoDueThisWeek)
                  : Column(
                      children: [
                        for (final task in dueThisWeek.take(5))
                          _ReviewTaskTile(
                            task: task,
                            showDueDate: true,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/task',
                              arguments: task.id,
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.folder_open_outlined,
              title: l10n.weeklyReviewProjects,
              count: activeProjects.length,
              actionLabel: l10n.weeklyReviewOpenProjects,
              onAction: () => AppNavigation.openTab(context, 'projects'),
              child: activeProjects.isEmpty
                  ? _ReviewEmpty(text: l10n.weeklyReviewNoProjects)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (projectsWithoutNextAction > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _ReviewHint(
                              text: l10n.weeklyReviewProjectsWithoutNext(
                                projectsWithoutNextAction,
                              ),
                            ),
                          ),
                        for (final project in activeProjects)
                          _ReviewProjectTile(
                            project: project,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/project',
                              arguments: project.id,
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.track_changes_rounded,
              title: l10n.weeklyReviewGoals,
              count: goals.length,
              actionLabel: l10n.weeklyReviewOpenGoals,
              onAction: () => AppNavigation.openTab(context, 'goals'),
              child: goals.isEmpty
                  ? _ReviewEmpty(text: l10n.weeklyReviewNoGoals)
                  : Column(
                      children: [
                        for (final goal in goals.take(4))
                          _ReviewGoalTile(
                            goal: goal,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/goal',
                              arguments: goal.id,
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.calendar_month_rounded,
              title: l10n.weeklyReviewEvents,
              count: events.length,
              actionLabel: l10n.weeklyReviewOpenEvents,
              onAction: () => AppNavigation.openTab(context, 'calendar'),
              child: events.isEmpty
                  ? _ReviewEmpty(text: l10n.weeklyReviewNoEvents)
                  : Column(
                      children: [
                        for (final event in events.take(4))
                          _ReviewEventTile(
                            event: event,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/event',
                              arguments: event.id,
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.weeklyReviewFinance,
              actionLabel: l10n.weeklyReviewOpenFinance,
              onAction: () => AppNavigation.openTab(context, 'finance'),
              child: _FinanceSummary(
                income: FormatPrefs.formatMoneyWhole(
                  monthIncome,
                  symbol: settings.currencySymbol,
                ),
                expenses: FormatPrefs.formatMoneyWhole(
                  monthExpenses,
                  symbol: settings.currencySymbol,
                ),
                balance: FormatPrefs.formatMoneyWhole(
                  monthBalance,
                  symbol: settings.currencySymbol,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ReviewSection(
              icon: Icons.sticky_note_2_outlined,
              title: l10n.weeklyReviewNotes,
              count: recentNotes.length,
              actionLabel: l10n.weeklyReviewOpenNotes,
              onAction: () => AppNavigation.openTab(context, 'notes'),
              child: recentNotes.isEmpty
                  ? _ReviewEmpty(text: l10n.weeklyReviewNoNotes)
                  : Column(
                      children: [
                        for (final note in recentNotes)
                          _ReviewNoteTile(
                            note: note,
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/note',
                              arguments: note.id,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  final String weekLabel;
  final int overdueCount;
  final int dueThisWeekCount;
  final int activeProjectsCount;
  final int completedThisWeek;

  const _ReviewHeader({
    required this.weekLabel,
    required this.overdueCount,
    required this.dueThisWeekCount,
    required this.activeProjectsCount,
    required this.completedThisWeek,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.accent.withValues(alpha: 0.18),
            colors.blue.withValues(alpha: 0.07),
            colors.card,
          ],
          stops: const [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
        border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.event_repeat_rounded,
                  color: colors.accentText,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.weeklyReviewTitle,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      weekLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.weeklyReviewSubtitle,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryOverdue,
                  value: '$overdueCount',
                  color: overdueCount > 0 ? colors.orange : colors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryDue,
                  value: '$dueThisWeekCount',
                  color: colors.blue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryProjects,
                  value: '$activeProjectsCount',
                  color: colors.accentText,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryChip(
                  label: l10n.weeklyReviewSummaryCompleted,
                  value: '$completedThisWeek',
                  color: colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;

  const _ReviewSection({
    required this.icon,
    required this.title,
    required this.child,
    this.count,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.border.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: colors.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (count != null && count! > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.accentText,
                    ),
                  ),
                ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text(actionLabel!),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.only(right: 4), child: child),
        ],
      ),
    );
  }
}

class _ReviewEmpty extends StatelessWidget {
  final String text;

  const _ReviewEmpty({required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 17,
            color: colors.green,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewHint extends StatelessWidget {
  final String text;

  const _ReviewHint({required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.orange.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 15, color: colors.orange),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTaskTile extends StatelessWidget {
  final Task task;
  final bool showDueDate;
  final VoidCallback onTap;

  const _ReviewTaskTile({
    required this.task,
    required this.onTap,
    this.showDueDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final overdue = task.isOverdue;
    return _ReviewItemTile(
      leading: Icon(
        overdue ? Icons.error_outline_rounded : Icons.radio_button_unchecked,
        size: 17,
        color: overdue ? colors.red : colors.textTertiary,
      ),
      title: task.title,
      subtitle: showDueDate && task.dueDate != null
          ? FormatPrefs.formatDate(task.dueDate!)
          : null,
      subtitleColor: overdue ? colors.red : null,
      onTap: onTap,
    );
  }
}

class _ReviewProjectTile extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;

  const _ReviewProjectTile({required this.project, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ReviewItemTile(
      leading: Text(project.emoji, style: const TextStyle(fontSize: 18)),
      title: project.title,
      subtitle: project.deadline == null
          ? l10n.weeklyReviewProjectNoDeadline
          : FormatPrefs.formatDate(project.deadline!),
      onTap: onTap,
    );
  }
}

class _ReviewGoalTile extends StatelessWidget {
  final Goal goal;
  final VoidCallback onTap;

  const _ReviewGoalTile({required this.goal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return _ReviewItemTile(
      leading: const SizedBox.shrink(),
      title: goal.title,
      bottom: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: goal.progress,
          minHeight: 5,
          backgroundColor: colors.border,
          valueColor: AlwaysStoppedAnimation<Color>(Color(goal.colorValue)),
        ),
      ),
      trailing: Text(
        '${(goal.progress * 100).round()}%',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _ReviewEventTile extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;

  const _ReviewEventTile({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _ReviewItemTile(
      leading: Text(event.eventType.icon, style: const TextStyle(fontSize: 18)),
      title: event.title,
      subtitle: FormatPrefs.formatDate(event.startDate),
      onTap: onTap,
    );
  }
}

class _ReviewNoteTile extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;

  const _ReviewNoteTile({required this.note, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ReviewItemTile(
      leading: Text(
        note.emoji.isNotEmpty ? note.emoji : '📝',
        style: const TextStyle(fontSize: 17),
      ),
      title: note.title.isEmpty ? l10n.untitled : note.title,
      onTap: onTap,
    );
  }
}

class _ReviewItemTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? bottom;
  final Widget? trailing;
  final VoidCallback onTap;

  const _ReviewItemTile({
    required this.leading,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.subtitleColor,
    this.bottom,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: subtitleColor ?? colors.textTertiary,
                      ),
                    ),
                  if (bottom != null) ...[const SizedBox(height: 5), bottom!],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 10),
              trailing!,
            ] else
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textTertiary,
              ),
          ],
        ),
      ),
    );
  }
}

class _FinanceSummary extends StatelessWidget {
  final String income;
  final String expenses;
  final String balance;

  const _FinanceSummary({
    required this.income,
    required this.expenses,
    required this.balance,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _FinanceRow(
          icon: Icons.south_west_rounded,
          color: colors.green,
          label: l10n.financeIncome,
          value: income,
        ),
        _FinanceRow(
          icon: Icons.north_east_rounded,
          color: colors.red,
          label: l10n.financeExpense,
          value: expenses,
        ),
        Divider(height: 16, color: colors.border),
        _FinanceRow(
          icon: Icons.account_balance_rounded,
          color: colors.accentText,
          label: l10n.financeBalance,
          value: balance,
          bold: true,
        ),
      ],
    );
  }
}

class _FinanceRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final bool bold;

  const _FinanceRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
