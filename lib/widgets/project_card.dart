// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:second_brain/l10n/app_localizations.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../models/project.dart';
import '../models/tag.dart';
import '../models/task.dart';
import '../providers/projects_provider.dart';
import '../providers/tags_provider.dart';
import '../providers/tasks_provider.dart';
import '../utils/calendar_day.dart';
import '../utils/format_prefs.dart';
import '../utils/haptic_helper.dart';
import '../utils/project_rules.dart';
import '../utils/status_helpers.dart';

class ProjectCard extends StatelessWidget {
  final Project project;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onSharePdf;
  final VoidCallback? onDuplicate;
  final bool isSelected;
  final ValueChanged<bool>? onSelect;
  final VoidCallback? onLongPress;
  final VoidCallback? onMore;

  const ProjectCard({
    super.key,
    required this.project,
    this.onTap,
    this.onDelete,
    this.onEdit,
    this.onToggleFavorite,
    this.onSharePdf,
    this.onDuplicate,
    this.isSelected = false,
    this.onSelect,
    this.onLongPress,
    this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inSelectionMode = onSelect != null;
    final colors = BrainColors.of(context);
    final counts = context.select<TasksProvider, ({int total, int completed})>(
      (p) => p.projectTaskCounts(project.id),
    );
    final taskCount = counts.total;
    final completedTasks = counts.completed;
    final progress = projectProgress(
      project,
      completedTasks: completedTasks,
      totalTasks: taskCount,
    );
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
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
    final borderColor = isSelected
        ? colors.accent
        : Color(project.colorValue).withValues(alpha: 0.3);

    final cardBase = Semantics(
      label: '${project.title}, ${AppLocalizations.of(context).project}',
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
          side: BorderSide(
            color: borderColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        color: isSelected ? colors.accent.withValues(alpha: 0.05) : colors.card,
        child: InkWell(
          borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
          onTap: inSelectionMode ? () => onSelect!(!isSelected) : onTap,
          onLongPress: () {
            HapticHelper.medium();
            if (inSelectionMode) {
              onSelect!(!isSelected);
              return;
            }
            onLongPress?.call();
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ProjectAvatar(project: project, progress: progress),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  project.title,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.3,
                                    color: colors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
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
                                      size: 17,
                                      color: colors.priorityMedium,
                                    ),
                                  ),
                                ),
                              ],
                              if (onMore != null) ...[
                                const SizedBox(width: 2),
                                IconButton(
                                  onPressed: onMore,
                                  tooltip: l10n.moreOptions,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    size: 19,
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _StatusBadge(project: project),
                              _PriorityDot(priority: project.priority),
                              if (project.deadline != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (overdue) ...[
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        size: 13,
                                        color: colors.red,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        l10n.projectOverdue,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                    ] else if (dueSoon) ...[
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 13,
                                        color: colors.orange,
                                      ),
                                      const SizedBox(width: 3),
                                    ],
                                    Text(
                                      DateFormat(
                                        'dd MMM',
                                        l10n.localeName,
                                      ).format(project.deadline!),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: dueSoon || overdue
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: overdue || dueSoon
                                            ? colors.textPrimary
                                            : colors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (project.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    project.description,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.textSecondary,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (project.objective.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.track_changes,
                          size: 14, color: colors.textTertiary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          project.objective,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textTertiary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                if (project.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Consumer<TagsProvider>(builder: (context, tp, _) {
                    final tags = project.tags
                        .map((id) => tp.getById(id))
                        .whereType<Tag>()
                        .take(3)
                        .toList();
                    if (tags.isEmpty) return const SizedBox.shrink();
                    return Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: tags
                          .map((tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: tag.color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  tag.name,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: tag.color,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ))
                          .toList(),
                    );
                  }),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        label:
                            '${l10n.projectsProgress} ${(progress * 100).round()}%',
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: progress),
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 800),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) =>
                                LinearProgressIndicator(
                                  value: value,
                                  minHeight: 8,
                                  backgroundColor: colors.border,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Color(project.colorValue),
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.readableText(Color(project.colorValue)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        icon: Icons.task_alt,
                        value: '$completedTasks/$taskCount',
                        label: l10n.tasks,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniStat(
                        icon: Icons.note_outlined,
                        value: '${project.noteIds.length}',
                        label: l10n.notes,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: Text(
                        DateFormat(FormatPrefs.longDate(), l10n.localeName)
                            .format(project.updatedAt),
                        textAlign: TextAlign.right,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final card = reduceMotion
        ? cardBase
        : cardBase
              .animate()
              .fadeIn(duration: 400.ms)
              .slideY(begin: 0.1, end: 0, curve: Curves.easeOut);

    Widget slidableOrCard = inSelectionMode
        ? card
        : Slidable(
            key: Key(project.id),
            endActionPane: ActionPane(
              motion: const StretchMotion(),
              extentRatio: 0.26,
              children: [
                CustomSlidableAction(
                  onPressed: (_) {
                    HapticHelper.light();
                    _showStatusPicker(context);
                  },
                  backgroundColor: colors.blue.withValues(alpha: 0.2),
                  foregroundColor: colors.textPrimary,
                  borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
                  child: Tooltip(
                    message: l10n.status,
                    child: Semantics(
                      button: true,
                      label: l10n.status,
                      child: const Icon(Icons.swap_horiz),
                    ),
                  ),
                ),
                CustomSlidableAction(
                  onPressed: (_) {
                    HapticHelper.heavy();
                    onDelete?.call();
                  },
                  backgroundColor: colors.red.withValues(alpha: 0.2),
                  foregroundColor: colors.textPrimary,
                  borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
                  child: Tooltip(
                    message: l10n.delete,
                    child: Semantics(
                      button: true,
                      label: l10n.delete,
                      child: const Icon(Icons.delete_outline),
                    ),
                  ),
                ),
              ],
            ),
            child: card,
          );

    if (!inSelectionMode) return slidableOrCard;

    if (isSelected) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          slidableOrCard,
          Positioned(
            top: -4, right: -4,
            child: Container(
              width: 24, height: 24,
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: colors.surface, width: 2),
              ),
              child: Icon(Icons.check, size: 14, color: colors.onAccent),
            ),
          ),
        ],
      );
    }
    return slidableOrCard;
  }



  void _showStatusPicker(BuildContext context) {
    final colors = BrainColors.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).status,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              ...ProjectStatus.values.map((status) {
                final isActive = status == project.status;
                final statusColor = projectStatusColor(status, colors);
                return ListTile(
                  leading: Icon(
                    status.icon,
                    color: statusColor,
                  ),
                  title: Text(
                    status.label(context),
                    style: TextStyle(
                      color: isActive
                          ? statusColor
                          : colors.textPrimary,
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  trailing: isActive
                      ? Icon(Icons.check, color: statusColor)
                      : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    if (isActive) return;
                    final provider = context.read<ProjectsProvider>();
                    provider.updateProject(project.copyWith(status: status));
                  },
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }



}

class _ProjectAvatar extends StatelessWidget {
  final Project project;
  final double progress;

  const _ProjectAvatar({required this.project, required this.progress});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Color(project.colorValue).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Color(project.colorValue).withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(project.emoji, style: const TextStyle(fontSize: 20)),
            if (progress >= 1.0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
                decoration: BoxDecoration(
                  color: colors.green.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  Icons.check,
                  size: 8,
                  color: BrainColors.readableOn(colors.green),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final Project project;

  const _StatusBadge({required this.project});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final color = projectStatusColor(project.status, colors);
    final label = project.status.labelOf(l10n);
    final icon = project.status.icon;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.readableText(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _MiniStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.textTertiary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$value $label',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

class _PriorityDot extends StatelessWidget {
  final TaskPriority priority;

  const _PriorityDot({required this.priority});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final color = projectPriorityColor(priority, colors);
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 4,
            spreadRadius: 1,
          )
        ],
      ),
    );
  }
}
