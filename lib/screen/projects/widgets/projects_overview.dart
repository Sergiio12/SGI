// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../config/design/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/project.dart';
import '../../../utils/calendar_day.dart';
import '../../../utils/project_rules.dart';
import '../../../utils/status_helpers.dart';

/// Compact global project summary: progress, the four counters and the link
/// to the statistics screen, in a single quiet row.
class ProjectsHero extends StatelessWidget {
  final double progress;
  final int total;
  final int active;
  final int paused;
  final int completed;
  final VoidCallback onStatistics;

  const ProjectsHero({
    super.key,
    required this.progress,
    required this.total,
    required this.active,
    required this.paused,
    required this.completed,
    required this.onStatistics,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          _ProgressRing(progress: progress, color: colors.accent, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.projectsGlobalProgress,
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
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryStat(
                        icon: Icons.folder_outlined,
                        value: total,
                        label: l10n.total,
                        color: colors.accent,
                      ),
                    ),
                    _statDivider(colors),
                    Expanded(
                      child: _SummaryStat(
                        icon: Icons.play_arrow_rounded,
                        value: active,
                        label: l10n.projectsActiveCount,
                        color: colors.blue,
                      ),
                    ),
                    _statDivider(colors),
                    Expanded(
                      child: _SummaryStat(
                        icon: Icons.pause_rounded,
                        value: paused,
                        label: l10n.projectsPausedCount,
                        color: colors.orange,
                      ),
                    ),
                    _statDivider(colors),
                    Expanded(
                      child: _SummaryStat(
                        icon: Icons.check_rounded,
                        value: completed,
                        label: l10n.projectsCompletedCount,
                        color: colors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statDivider(BrainColors colors) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 3),
    color: colors.border.withValues(alpha: 0.6),
  );
}

class _ProgressRing extends StatelessWidget {
  final double progress;
  final Color color;
  final double size;

  const _ProgressRing({
    required this.progress,
    required this.color,
    this.size = 72,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final percent = (progress.clamp(0, 1) * 100).round();
    return Semantics(
      label: '${l10n.projectsProgress} $percent%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.clamp(0, 1)),
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              progress: value,
              color: color,
              track: colors.border.withValues(alpha: 0.55),
              stroke: size < 64 ? 5.5 : 7,
            ),
            child: Center(
              child: Text(
                '${(value * 100).round()}%',
                style: TextStyle(
                  fontSize: size < 64 ? 13 : 17,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color track;
  final double stroke;

  const _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [color.withValues(alpha: 0.7), color],
      ).createShader(arcRect);
    canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2 * progress, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.track != track ||
      oldDelegate.stroke != stroke;
}

class _SummaryStat extends StatelessWidget {
  final IconData icon;
  final int value;
  final String label;
  final Color color;

  const _SummaryStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(height: 2),
        Text(
          '$value',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: colors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Horizontal status filters that replace the old view selector.
class ProjectStatusFilters extends StatelessWidget {
  final ProjectStatus? selected;
  final ValueChanged<ProjectStatus?> onChanged;

  const ProjectStatusFilters({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterPill(
            key: const ValueKey('project-filter-all'),
            icon: Icons.grid_view_rounded,
            label: l10n.projectsAll,
            selected: selected == null,
            onTap: () => onChanged(null),
          ),
          const SizedBox(width: 5),
          _FilterPill(
            key: const ValueKey('project-filter-active'),
            icon: Icons.play_arrow_rounded,
            label: l10n.inProgressTasks,
            selected: selected == ProjectStatus.active,
            onTap: () => onChanged(ProjectStatus.active),
          ),
          const SizedBox(width: 5),
          _FilterPill(
            key: const ValueKey('project-filter-paused'),
            icon: Icons.pause_rounded,
            label: l10n.projectsPausedCount,
            selected: selected == ProjectStatus.paused,
            onTap: () => onChanged(ProjectStatus.paused),
          ),
          const SizedBox(width: 5),
          _FilterPill(
            key: const ValueKey('project-filter-completed'),
            icon: Icons.check_circle_outline_rounded,
            label: l10n.projectsCompletedCount,
            selected: selected == ProjectStatus.completed,
            onTap: () => onChanged(ProjectStatus.completed),
          ),
          const SizedBox(width: 5),
          _FilterPill(
            key: const ValueKey('project-filter-abandoned'),
            icon: Icons.stop_rounded,
            label: l10n.abandoned,
            selected: selected == ProjectStatus.abandoned,
            onTap: () => onChanged(ProjectStatus.abandoned),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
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
              color: selected ? null : colors.card,
              border: Border.all(
                color: selected
                    ? colors.accent.withValues(alpha: 0.6)
                    : colors.border.withValues(alpha: 0.7),
              ),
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? colors.onAccent : colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? colors.onAccent : colors.textSecondary,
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

/// Large card shown inside the horizontal carousel.
class ProjectFeatureCard extends StatelessWidget {
  final Project project;
  final int totalTasks;
  final int completedTasks;
  final String? goalTitle;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;

  const ProjectFeatureCard({
    super.key,
    required this.project,
    required this.totalTasks,
    required this.completedTasks,
    required this.goalTitle,
    required this.isSelected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final projectColor = Color(project.colorValue);
    final progress = projectProgress(
      project,
      completedTasks: completedTasks,
      totalTasks: totalTasks,
    );
    final status = _projectStatus(context, project);
    final priorityColor = projectPriorityColor(project.priority, colors);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final deadline = project.deadline;
    final daysToDeadline = deadline == null
        ? null
        : calendarDaysBetween(
            today,
            DateTime(deadline.year, deadline.month, deadline.day),
          );
    final activeStatus =
        project.status == ProjectStatus.active ||
        project.status == ProjectStatus.paused;
    final overdue =
        activeStatus && daysToDeadline != null && daysToDeadline < 0;
    final dueSoon =
        activeStatus &&
        daysToDeadline != null &&
        daysToDeadline >= 0 &&
        daysToDeadline <= 7;
    return Container(
      key: ValueKey('project-card-${project.id}'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            projectColor.withValues(alpha: isLight ? 0.1 : 0.2),
            colors.card,
            colors.card,
          ],
        ),
        border: Border.all(
          color: isSelected
              ? colors.accent
              : colors.accent.withValues(alpha: 0.35),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: isLight ? 0.06 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -46,
              top: -56,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      projectColor.withValues(alpha: isLight ? 0.08 : 0.16),
                      projectColor.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _CardMountainsPainter(
                  color: projectColor,
                  isLight: isLight,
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
                            width: 54,
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: projectColor.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: projectColor.withValues(alpha: 0.32),
                              ),
                            ),
                            child: Text(
                              project.emoji,
                              style: const TextStyle(fontSize: 26),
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
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.fromLTRB(
                                        7,
                                        3,
                                        8,
                                        3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: priorityColor.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.star_rounded,
                                            size: 11,
                                            color: priorityColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            project.priority.label(context),
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: colors.readableText(
                                                priorityColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    _StatusBadge(status: status),
                                    if (project.isFavorite)
                                      Tooltip(
                                        message: l10n.favorite,
                                        child: Semantics(
                                          label: l10n.favorite,
                                          child: Icon(
                                            Icons.star_rounded,
                                            size: 18,
                                            color: colors.priorityMedium,
                                          ),
                                        ),
                                      ),
                                    if (overdue)
                                      _StatusBadge(
                                        status: (
                                          label: l10n.projectOverdue,
                                          color: colors.red,
                                          icon: Icons.warning_amber_rounded,
                                        ),
                                        compact: true,
                                      )
                                    else if (dueSoon)
                                      _StatusBadge(
                                        status: (
                                          label: l10n.projectDueSoon,
                                          color: colors.orange,
                                          icon: Icons.schedule_rounded,
                                        ),
                                        compact: true,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  project.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 20,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          if (selectionMode)
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 22,
                              color: isSelected
                                  ? colors.accent
                                  : colors.textTertiary,
                            )
                          else
                            IconButton(
                              onPressed: onMore,
                              tooltip: l10n.moreOptions,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              icon: Icon(
                                Icons.more_vert_rounded,
                                size: 19,
                                color: colors.textTertiary,
                              ),
                            ),
                        ],
                      ),
                      if (project.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          project.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              label:
                                  '${l10n.projectsProgress} ${(progress * 100).round()}%',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 7,
                                  backgroundColor: colors.border.withValues(
                                    alpha: 0.55,
                                  ),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    colors.accent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MetaItem(
                              icon: Icons.check_box_outlined,
                              value: '$completedTasks / $totalTasks',
                              label: l10n.projectTasksLabel,
                            ),
                          ),
                          _MetaDivider(color: colors.border),
                          Expanded(
                            child: _MetaItem(
                              icon: Icons.calendar_month_outlined,
                              value: project.deadline == null
                                  ? '—'
                                  : DateFormat(
                                      'd MMM yyyy',
                                      l10n.localeName,
                                    ).format(project.deadline!),
                              label: l10n.projectTargetDate,
                            ),
                          ),
                          _MetaDivider(color: colors.border),
                          Expanded(
                            child: _MetaItem(
                              icon: Icons.track_changes_rounded,
                              value: goalTitle ?? '—',
                              label: l10n.projectLinkedGoal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _MetaItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: colors.textTertiary),
            const SizedBox(width: 5),
            Expanded(
              child: Tooltip(
                message: value,
                child: Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 9, color: colors.textTertiary),
        ),
      ],
    );
  }
}

class _MetaDivider extends StatelessWidget {
  final Color color;

  const _MetaDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 7),
      color: color.withValues(alpha: 0.6),
    );
  }
}

/// Compact row used by the secondary list.
class ProjectCompactTile extends StatelessWidget {
  final Project project;
  final int totalTasks;
  final int completedTasks;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;

  const ProjectCompactTile({
    super.key,
    required this.project,
    required this.totalTasks,
    required this.completedTasks,
    required this.isSelected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final projectColor = Color(project.colorValue);
    final progress = projectProgress(
      project,
      completedTasks: completedTasks,
      totalTasks: totalTasks,
    );
    final status = _projectStatus(context, project);
    final l10n = AppLocalizations.of(context);
    return Container(
      key: ValueKey('project-row-${project.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? colors.accent.withValues(alpha: 0.08) : colors.card,
        borderRadius: BorderRadius.circular(17),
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
          borderRadius: BorderRadius.circular(17),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: projectColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: projectColor.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Text(
                    project.emoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              project.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          if (project.isFavorite) ...[
                            const SizedBox(width: 4),
                            Tooltip(
                              message: l10n.favorite,
                              child: Semantics(
                                label: l10n.favorite,
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: colors.priorityMedium,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          _StatusBadge(status: status, compact: true),
                        ],
                      ),
                      if (project.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          project.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              label:
                                  '${l10n.projectsProgress} ${(progress * 100).round()}%',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 5,
                                  backgroundColor: colors.border.withValues(
                                    alpha: 0.55,
                                  ),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    projectColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 36,
                            child: Text(
                              '${(progress * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 2),
                if (selectionMode)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: isSelected ? colors.accent : colors.textTertiary,
                    ),
                  )
                else
                  IconButton(
                    onPressed: onMore,
                    tooltip: AppLocalizations.of(context).moreOptions,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: Icon(
                      Icons.more_vert_rounded,
                      size: 18,
                      color: colors.textTertiary,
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

class _StatusBadge extends StatelessWidget {
  final ({String label, Color color, IconData icon}) status;
  final bool compact;

  const _StatusBadge({required this.status, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 6 : 7,
        compact ? 2 : 3,
        compact ? 7 : 8,
        compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: compact ? 10 : 11, color: status.color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              status.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 9 : 9.5,
                fontWeight: FontWeight.w700,
                color: colors.readableText(status.color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardMountainsPainter extends CustomPainter {
  final Color color;
  final bool isLight;

  const _CardMountainsPainter({required this.color, required this.isLight});

  @override
  void paint(Canvas canvas, Size size) {
    final back = Path()
      ..moveTo(size.width * 0.48, size.height)
      ..lineTo(size.width * 0.72, size.height * 0.42)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = color.withValues(alpha: isLight ? 0.08 : 0.16),
    );
    final front = Path()
      ..moveTo(size.width * 0.64, size.height)
      ..lineTo(size.width * 0.82, size.height * 0.62)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      front,
      Paint()..color = color.withValues(alpha: isLight ? 0.12 : 0.24),
    );
  }

  @override
  bool shouldRepaint(covariant _CardMountainsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isLight != isLight;
}

({String label, Color color, IconData icon}) _projectStatus(
  BuildContext context,
  Project project,
) {
  final colors = BrainColors.of(context);
  final l10n = AppLocalizations.of(context);
  final today = DateTime.now();
  final start = DateTime(
    project.startDate.year,
    project.startDate.month,
    project.startDate.day,
  );
  final planned =
      project.status == ProjectStatus.active &&
      start.isAfter(DateTime(today.year, today.month, today.day));
  if (planned) {
    return (
      label: l10n.projectPlanned,
      color: projectPlannedColor(colors),
      icon: Icons.event_rounded,
    );
  }
  return (
    label: project.status.labelOf(l10n),
    color: projectStatusColor(project.status, colors),
    icon: project.status.icon,
  );
}
