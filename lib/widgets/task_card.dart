// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../models/project.dart';
import '../models/task.dart';
import '../providers/projects_provider.dart';
import '../utils/haptic_helper.dart';
import '../utils/status_helpers.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggle;
  final VoidCallback? onDismissed;
  final VoidCallback? onDuplicate;
  final VoidCallback? onEdit;
  final VoidCallback? onReschedule;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onSharePdf;
  final VoidCallback? onDelete;
  final ValueChanged<String?>? onMoveToProject;
  final Widget? action;
  final bool enableSlide;
  final bool compact;
  final bool isSelected;
  final ValueChanged<bool>? onSelect;

  const TaskCard({
    super.key,
    required this.task,
    this.onTap,
    this.onLongPress,
    this.onToggle,
    this.onDismissed,
    this.onDuplicate,
    this.onEdit,
    this.onReschedule,
    this.onToggleFavorite,
    this.onSharePdf,
    this.onDelete,
    this.onMoveToProject,
    this.action,
    this.enableSlide = true,
    this.compact = false,
    this.isSelected = false,
    this.onSelect,
  });





  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final isDone = task.status == TaskStatus.completed;
    final isCancelled = task.status == TaskStatus.cancelled;
    final isDimmed = isDone || isCancelled;
    final priColor = switch (task.priority.index) {
      0 => colors.priorityNone,
      1 => colors.priorityLow,
      2 => colors.priorityMedium,
      _ => colors.priorityHigh,
    };
    final l10n = AppLocalizations.of(context);
    final subtaskProgress = task.subtasks.isEmpty
        ? (isDone ? 1.0 : 0.0)
        : task.subtasks.where((s) => s.isDone).length / task.subtasks.length;
    final hasSubtasks = task.subtasks.isNotEmpty;

    final borderColor = isCancelled
        ? colors.red.withValues(alpha: 0.2)
        : isDone
        ? colors.green.withValues(alpha: 0.15)
        : colors.border.withValues(alpha: 0.5);

    final stripColor = isDone
        ? colors.green.withValues(alpha: 0.5)
        : isCancelled
        ? colors.red.withValues(alpha: 0.5)
        : priColor;

    final inSelectionMode = onSelect != null;
    final hasLongPressItems =
        onEdit != null ||
        onDuplicate != null ||
        onToggleFavorite != null ||
        onSharePdf != null ||
        onDelete != null ||
        onLongPress != null;
    final card = Semantics(
      label: task.isMilestone
          ? '${task.title}, ${l10n.taskMilestone}, ${task.status.name}'
          : '${task.title}, ${task.status.name}',
      button: true,
      onTapHint: onTap != null ? l10n.details : null,
      child: GestureDetector(
        onTap: inSelectionMode
            ? () => onSelect!(!isSelected)
            : onTap != null
            ? () {
                HapticHelper.light();
                onTap?.call();
              }
            : null,
        onLongPress: hasLongPressItems
            ? () {
                onLongPress?.call();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: ShapeDecoration(
            color: colors.card.withValues(alpha: isDimmed ? 0.5 : 0.9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrainRadius.scale(14)),
              side: BorderSide(color: borderColor, width: 1),
            ),
            shadows: BrainShadows.card(colors.shimmerBase),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(width: 4, color: stripColor),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              height: 1.2,
                              color: isDimmed
                                  ? colors.textTertiary
                                  : colors.textPrimary,
                              decoration: isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (action != null) ...[
                          const SizedBox(width: 4),
                          action!,
                        ],
                      ],
                    ),
                    if (task.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        task.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDimmed
                              ? colors.textTertiary.withValues(alpha: 0.6)
                              : colors.textSecondary,
                          height: 1.2,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _MetadataRow(
                      task: task,
                      isDimmed: isDimmed,
                      priColor: priColor,
                      hasSubtasks: hasSubtasks,
                      subtaskProgress: subtaskProgress,
                    ),
                    if (hasSubtasks) ...[
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: subtaskProgress),
                          duration: 600.ms,
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) {
                            return LinearProgressIndicator(
                              value: value,
                              minHeight: 3,
                              backgroundColor: colors.border.withValues(
                                alpha: 0.4,
                              ),
                              valueColor: AlwaysStoppedAnimation(
                                subtaskProgress >= 1.0
                                    ? colors.green
                                    : colors.accent,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: 0.03, end: 0);

    Widget result;
    if (!enableSlide || inSelectionMode) {
      result = card;
    } else {
      final l10n = AppLocalizations.of(context);
      final startActions = <Widget>[
        if (onEdit != null)
          SlidableAction(
            onPressed: (_) {
              HapticHelper.light();
              onEdit?.call();
            },
            backgroundColor: colors.blue.withValues(alpha: 0.16),
            foregroundColor: colors.textPrimary,
            icon: Icons.edit_outlined,
            label: l10n.edit,
            borderRadius: BorderRadius.circular(BrainRadius.sm),
          ),
        if (onReschedule != null)
          SlidableAction(
            onPressed: (_) {
              HapticHelper.light();
              onReschedule?.call();
            },
            backgroundColor: colors.orange.withValues(alpha: 0.16),
            foregroundColor: colors.textPrimary,
            icon: Icons.event_outlined,
            label: l10n.rescheduleTask,
            borderRadius: BorderRadius.circular(BrainRadius.sm),
          ),
        if (onMoveToProject != null)
          SlidableAction(
            onPressed: (_) {
              HapticHelper.light();
              onMoveToProject?.call(task.projectId);
            },
            backgroundColor: colors.purple.withValues(alpha: 0.16),
            foregroundColor: colors.textPrimary,
            icon: Icons.drive_file_move_outlined,
            label: l10n.moveTaskToProject,
            borderRadius: BorderRadius.circular(BrainRadius.sm),
          ),
      ];
      result = Slidable(
        key: Key(task.id),
        startActionPane: startActions.isEmpty
            ? null
            : ActionPane(
                motion: const StretchMotion(),
                extentRatio: (startActions.length * 0.25)
                    .clamp(0.25, 0.75)
                    .toDouble(),
                children: startActions,
              ),
        endActionPane: onDismissed == null
            ? null
            : ActionPane(
                motion: const StretchMotion(),
                extentRatio: 0.25,
                children: [
                  SlidableAction(
                    onPressed: (_) => onDismissed?.call(),
                    backgroundColor: colors.red.withValues(alpha: 0.15),
                    foregroundColor: colors.textPrimary,
                    icon: Icons.delete_outline,
                    label: l10n.delete,
                    borderRadius: BorderRadius.circular(BrainRadius.sm),
                  ),
                ],
              ),
        child: card,
      );
    }

    if (isSelected) {
      result = Stack(
        clipBehavior: Clip.none,
        children: [
          result,
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              width: 24,
              height: 24,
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

    return result;
  }
}

class _MetadataRow extends StatelessWidget {
  final Task task;
  final bool isDimmed;
  final Color priColor;
  final bool hasSubtasks;
  final double subtaskProgress;

  const _MetadataRow({
    required this.task,
    required this.isDimmed,
    required this.priColor,
    required this.hasSubtasks,
    required this.subtaskProgress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final textColor = isDimmed
        ? colors.textTertiary.withValues(alpha: 0.6)
        : colors.textTertiary;

    final statusColor = task.status.color;
    // Semantic tones fill badges, not 10-11 px text: keep the dot/icon in
    // colour and darken/lighten the label just enough to pass AA.
    Color semanticText(Color color) => colors.readableText(color);
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(task.status.icon, size: 10, color: statusColor),
              const SizedBox(width: 3),
              Text(
                task.status.label(context),
                style: TextStyle(
                  fontSize: 10,
                  color: semanticText(statusColor),
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: priColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              _priorityLabel(task.priority, context),
              style: TextStyle(
                fontSize: 11,
                color: semanticText(priColor),
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
        if (task.isMilestone)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.flag_outlined, size: 11, color: colors.orange),
              const SizedBox(width: 3),
              Text(
                l10n.taskMilestone,
                style: TextStyle(
                  fontSize: 11,
                  color: semanticText(colors.orange),
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        if (task.dueDate != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                task.isOverdue ? Icons.error_outline : Icons.event,
                size: 10,
                color: task.isOverdue ? colors.red : textColor,
              ),
              const SizedBox(width: 3),
              Text(
                DateFormat.yMd(l10n.localeName).format(task.dueDate!),
                style: TextStyle(
                  fontSize: 11,
                  color: task.isOverdue ? semanticText(colors.red) : textColor,
                  fontWeight: task.isOverdue
                      ? FontWeight.w600
                      : FontWeight.w400,
                  height: 1.2,
                ),
              ),
            ],
          ),
        if (hasSubtasks)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.checklist, size: 10, color: textColor),
              const SizedBox(width: 3),
              Text(
                '${task.subtasks.where((s) => s.isDone).length}/${task.subtasks.length}',
                style: TextStyle(fontSize: 11, color: textColor, height: 1.2),
              ),
            ],
          ),
        if (task.projectId != null)
          _ProjectBadgeCompact(projectId: task.projectId!),
      ],
    );
  }

  String _priorityLabel(TaskPriority p, BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (p) {
      case TaskPriority.low:
        return l10n.priorityLow;
      case TaskPriority.medium:
        return l10n.priorityMedium;
      case TaskPriority.high:
        return l10n.priorityHigh;
      case TaskPriority.urgent:
        return l10n.priorityUrgent;
    }
  }
}

class _ProjectBadgeCompact extends StatelessWidget {
  final String projectId;

  const _ProjectBadgeCompact({required this.projectId});

  @override
  Widget build(BuildContext context) {
    final project = context.select<ProjectsProvider, Project?>(
      (p) => p.getProjectById(projectId),
    );
    if (project == null) return const SizedBox.shrink();
    final colors = BrainColors.of(context);
    final color = Color(project.colorValue);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Text(
            project.title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
              height: 1.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
