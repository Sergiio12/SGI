// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../config/design/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/goal.dart';
import '../../../models/tag.dart';
import '../../../models/task.dart';
import '../../../utils/format_prefs.dart';
import '../../../utils/goal_schedule.dart';
import '../../../utils/status_helpers.dart';

IconData _horizonIcon(GoalHorizon horizon) {
  switch (horizon) {
    case GoalHorizon.monthly:
      return Icons.calendar_view_month_rounded;
    case GoalHorizon.quarterly:
      return Icons.view_week_rounded;
    case GoalHorizon.yearly:
      return Icons.event_available_rounded;
  }
}

/// Compact overview at the top of the goals screen: overall progress, the
/// three state counters and the year the user is looking at.
class GoalsOverviewHero extends StatelessWidget {
  final double progress;
  final int completed;
  final int inProgress;
  final int pending;
  final List<int> years;
  final int? selectedYear;
  final ValueChanged<int?> onYearChanged;
  final VoidCallback onStatistics;

  const GoalsOverviewHero({
    super.key,
    required this.progress,
    required this.completed,
    required this.inProgress,
    required this.pending,
    required this.years,
    required this.selectedYear,
    required this.onYearChanged,
    required this.onStatistics,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final accent = colors.accent;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.track_changes_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.generalProgress,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: onStatistics,
                          tooltip: l10n.statistics,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: Icon(
                            Icons.bar_chart_rounded,
                            size: 18,
                            color: colors.textTertiary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        _YearPill(
                          years: years,
                          selectedYear: selectedYear,
                          onChanged: onYearChanged,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          '${(progress * 100).round()}%',
                          style: TextStyle(
                            fontSize: 24,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ProgressBar(
                            progress: progress,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _HeroStat(
                icon: Icons.check_circle_outline_rounded,
                value: completed,
                label: l10n.statusCompleted,
                color: colors.green,
              ),
              _HeroDivider(color: colors.border),
              _HeroStat(
                icon: Icons.rotate_right_rounded,
                value: inProgress,
                label: l10n.inProgressTasks,
                color: accent,
              ),
              _HeroDivider(color: colors.border),
              _HeroStat(
                icon: Icons.schedule_rounded,
                value: pending,
                label: l10n.statusPending,
                color: colors.orange,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _YearPill extends StatelessWidget {
  final List<int> years;
  final int? selectedYear;
  final ValueChanged<int?> onChanged;

  const _YearPill({
    required this.years,
    required this.selectedYear,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final sorted = [...years]..sort((a, b) => b.compareTo(a));
    return PopupMenuButton<int>(
      tooltip: l10n.allYears,
      initialValue: selectedYear ?? -1,
      onSelected: (value) => onChanged(value == -1 ? null : value),
      itemBuilder: (context) => [
        PopupMenuItem(value: -1, child: Text(l10n.allYears)),
        for (final year in sorted)
          PopupMenuItem(value: year, child: Text('$year')),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 6, 7, 6),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: colors.border.withValues(alpha: 0.7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_month_rounded,
              size: 14,
              color: colors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              selectedYear?.toString() ?? l10n.allYearsShort,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            Icon(
              Icons.expand_more_rounded,
              size: 15,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double progress;
  final Color color;

  const _ProgressBar({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.clamp(0, 1)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => LinearProgressIndicator(
          value: value,
          minHeight: 8,
          backgroundColor: colors.surface.withValues(alpha: 0.65),
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final IconData icon;
  final int value;
  final String label;
  final Color color;

  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  final Color color;

  const _HeroDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: color.withValues(alpha: 0.6));
  }
}

/// Three equal tabs that choose which goal horizon is shown.
class GoalsHorizonTabs extends StatelessWidget {
  final GoalHorizon selected;
  final ValueChanged<GoalHorizon> onChanged;
  final Map<GoalHorizon, int> counts;

  const GoalsHorizonTabs({
    super.key,
    required this.selected,
    required this.onChanged,
    this.counts = const {},
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          for (final horizon in GoalHorizon.values)
            Expanded(
              child: _HorizonTab(
                horizon: horizon,
                selected: selected == horizon,
                count: counts[horizon] ?? 0,
                onTap: () => onChanged(horizon),
              ),
            ),
        ],
      ),
    );
  }
}

class _HorizonTab extends StatelessWidget {
  final GoalHorizon horizon;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  const _HorizonTab({
    required this.horizon,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: horizon.labelOf(l10n),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: selected
                  ? LinearGradient(
                      colors: [
                        colors.accent,
                        colors.accent.withValues(alpha: 0.72),
                      ],
                    )
                  : null,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: colors.accent.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _horizonIcon(horizon),
                  size: 17,
                  color: selected ? colors.onAccent : colors.textSecondary,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      horizon.labelOf(l10n),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? colors.onAccent
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.onAccent.withValues(alpha: 0.18)
                          : colors.border.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? colors.onAccent : colors.textTertiary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Featured goal card with its progress ring and the linked task checklist.
class GoalFocusCard extends StatelessWidget {
  final Goal goal;
  final List<Task> tasks;
  final Tag? tag;
  final int projectCount;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<Task> onToggleTask;
  final ValueChanged<Task> onOpenTask;

  const GoalFocusCard({
    super.key,
    required this.goal,
    required this.tasks,
    required this.tag,
    required this.projectCount,
    required this.isSelected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onToggleTask,
    required this.onOpenTask,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final goalColor = Color(goal.colorValue);
    final schedule = GoalSchedule.current(goal.horizon);
    final behind = schedule.isBehind(goal.progress);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            goalColor.withValues(alpha: isLight ? 0.08 : 0.15),
            colors.card,
            colors.card,
          ],
        ),
        border: Border.all(
          color: isSelected ? colors.accent : goalColor.withValues(alpha: 0.36),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 22,
              bottom: 22,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: goalColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 15, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: compact ? 46 : 54,
                            height: compact ? 46 : 54,
                            decoration: BoxDecoration(
                              color: goalColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: goalColor.withValues(alpha: 0.32),
                              ),
                            ),
                            child: Icon(
                              _horizonIcon(goal.horizon),
                              color: goalColor,
                              size: compact ? 23 : 27,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 5,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.fromLTRB(
                                        7,
                                        3,
                                        8,
                                        3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.accent.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.star_rounded,
                                            size: 12,
                                            color: colors.accentText,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            l10n.goalsMain,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: colors.accentText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (tag != null && !compact)
                                      _CategoryChip(
                                        tag: tag,
                                        fallbackLabel: goal.horizon.labelOf(
                                          l10n,
                                        ),
                                        fallbackIcon: _horizonIcon(
                                          goal.horizon,
                                        ),
                                        fallbackColor: goalColor,
                                      ),
                                    _PaceChip(
                                      behind: behind,
                                      endsOn: schedule.end,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  goal.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 15.5 : 17,
                                    height: 1.18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                if (goal.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    goal.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.32,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _GoalRing(
                            progress: goal.progress,
                            color: goalColor,
                            size: compact ? 52 : 60,
                          ),
                        ],
                      ),
                      if (tasks.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: colors.border.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 5),
                        for (final task in tasks.take(5))
                          _LinkedTaskRow(
                            task: task,
                            onToggle: () => onToggleTask(task),
                            onOpen: () => onOpenTask(task),
                          ),
                        if (tasks.length > 5)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '+${tasks.length - 5}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: colors.textTertiary,
                              ),
                            ),
                          ),
                      ] else ...[
                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: colors.border.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              Icons.insights_rounded,
                              size: 14,
                              color: colors.textTertiary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${goal.metricLabel}: '
                                '${FormatPrefs.formatNumber(goal.currentValue)} / '
                                '${FormatPrefs.formatNumber(goal.targetValue)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.folder_outlined,
                              size: 13,
                              color: colors.textTertiary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '$projectCount',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (selectionMode)
              Positioned(
                top: 8,
                right: 8,
                child: Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: isSelected ? colors.accent : colors.textTertiary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LinkedTaskRow extends StatelessWidget {
  final Task task;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  const _LinkedTaskRow({
    required this.task,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final completed = task.status == TaskStatus.completed;
    return Column(
      key: ValueKey('goal-task-${task.id}'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: task.title,
                child: GestureDetector(
                  key: ValueKey('goal-task-toggle-${task.id}'),
                  onTap: onToggle,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      completed
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 22,
                      color: completed ? colors.green : colors.textTertiary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: InkWell(
                  onTap: onOpen,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: completed
                            ? colors.textTertiary
                            : colors.textPrimary,
                        decoration: completed
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: colors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
              if (!completed)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: colors.textTertiary,
                ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.border.withValues(alpha: 0.35)),
      ],
    );
  }
}

class _GoalRing extends StatelessWidget {
  final double progress;
  final Color color;
  final double size;

  const _GoalRing({
    required this.progress,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: progress.clamp(0, 1),
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
              backgroundColor: colors.border.withValues(alpha: 0.55),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          Text(
            '${(progress * 100).round()}%',
            style: TextStyle(
              fontSize: size < 56 ? 11.5 : 13,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact row for every goal that is not the featured one.
class GoalCompactTile extends StatelessWidget {
  final Goal goal;
  final Tag? tag;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const GoalCompactTile({
    super.key,
    required this.goal,
    required this.tag,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final goalColor = Color(goal.colorValue);
    final l10n = AppLocalizations.of(context);
    final completed = goal.progress >= 1;
    final behind =
        !completed &&
        GoalSchedule.current(goal.horizon).isBehind(goal.progress);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? colors.accent.withValues(alpha: 0.08) : colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? colors.accent
              : colors.border.withValues(alpha: 0.7),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            child: Row(
              children: [
                _ProgressDot(progress: goal.progress, color: goalColor),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    goal.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: completed
                          ? colors.textTertiary
                          : colors.textPrimary,
                      decoration: completed ? TextDecoration.lineThrough : null,
                      decorationColor: colors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (behind)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Tooltip(
                      message: l10n.goalBehindSchedule,
                      child: Icon(
                        Icons.trending_down_rounded,
                        size: 16,
                        color: colors.red,
                      ),
                    ),
                  ),
                _CategoryChip(
                  tag: tag,
                  fallbackLabel: goal.horizon.labelOf(l10n),
                  fallbackIcon: _horizonIcon(goal.horizon),
                  fallbackColor: goalColor,
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: colors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressDot extends StatelessWidget {
  final double progress;
  final Color color;

  const _ProgressDot({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final completed = progress >= 1;
    return SizedBox(
      width: 30,
      height: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: progress.clamp(0, 1),
            strokeWidth: 2.4,
            strokeCap: StrokeCap.round,
            backgroundColor: colors.border.withValues(alpha: 0.55),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
          if (completed)
            Icon(Icons.check_rounded, size: 14, color: color)
          else
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}

class _PaceChip extends StatelessWidget {
  final bool behind;
  final DateTime endsOn;

  const _PaceChip({required this.behind, required this.endsOn});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final color = behind ? colors.red : colors.textTertiary;
    final label = behind
        ? l10n.goalBehindSchedule
        : l10n.goalPeriodEndsOn(
            DateFormat('d MMM', l10n.localeName).format(endsOn),
          );
    return Tooltip(
      message: l10n.goalPeriodEndsOn(
        DateFormat('d MMM y', l10n.localeName).format(endsOn),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 3, 8, 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              behind ? Icons.trending_down_rounded : Icons.event_available,
              size: 11,
              color: color,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: colors.readableText(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final Tag? tag;
  final String fallbackLabel;
  final IconData fallbackIcon;
  final Color fallbackColor;

  const _CategoryChip({
    required this.tag,
    required this.fallbackLabel,
    required this.fallbackIcon,
    required this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final color = tag?.color ?? fallbackColor;
    final label = tag?.name ?? fallbackLabel;
    return Container(
      constraints: const BoxConstraints(maxWidth: 118),
      padding: const EdgeInsets.fromLTRB(7, 4, 8, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            tag == null ? fallbackIcon : Icons.local_offer_rounded,
            size: 11,
            color: color,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: colors.readableText(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small motivational card shown after the list.
class GoalsMotivationBanner extends StatelessWidget {
  final int completed;
  final int total;
  final VoidCallback onTap;

  const GoalsMotivationBanner({
    super.key,
    required this.completed,
    required this.total,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 104,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                colors.accent.withValues(alpha: isLight ? 0.12 : 0.2),
                colors.card,
                colors.card,
              ],
            ),
            border: Border.all(color: colors.accent.withValues(alpha: 0.24)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MountainsPainter(
                      color: colors.accent,
                      isLight: isLight,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.yellow.withValues(alpha: 0.16),
                        ),
                        child: Icon(
                          Icons.emoji_events_rounded,
                          size: 25,
                          color: colors.yellow,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.goalsOnTrackTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.goalsOnTrackBody(completed, total),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.3,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 58),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MountainsPainter extends CustomPainter {
  final Color color;
  final bool isLight;

  const _MountainsPainter({required this.color, required this.isLight});

  @override
  void paint(Canvas canvas, Size size) {
    final back = Path()
      ..moveTo(size.width * 0.5, size.height)
      ..lineTo(size.width * 0.72, size.height * 0.3)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = color.withValues(alpha: isLight ? 0.1 : 0.18),
    );

    final front = Path()
      ..moveTo(size.width * 0.28, size.height)
      ..lineTo(size.width * 0.47, size.height * 0.58)
      ..lineTo(size.width * 0.66, size.height)
      ..close();
    canvas.drawPath(
      front,
      Paint()..color = color.withValues(alpha: isLight ? 0.16 : 0.3),
    );

    final peak = Offset(size.width * 0.72, size.height * 0.3);
    final pole = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1.6;
    canvas.drawLine(peak, peak.translate(0, -17), pole);
    final flag = Path()
      ..moveTo(peak.dx, peak.dy - 17)
      ..lineTo(peak.dx + 14, peak.dy - 13)
      ..lineTo(peak.dx, peak.dy - 8)
      ..close();
    canvas.drawPath(flag, Paint()..color = color.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(covariant _MountainsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isLight != isLight;
}

