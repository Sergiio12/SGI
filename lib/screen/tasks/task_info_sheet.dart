// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/tag.dart';
import '../../models/task.dart';
import '../../providers/projects_provider.dart';
import '../../providers/tags_provider.dart';
import '../../utils/format_prefs.dart';
import '../../utils/status_helpers.dart';

/// Read-only summary shown when a task is tapped in list or agenda.
/// Long pressing keeps the existing selection or context-menu behaviour.
Future<void> showTaskInfoSheet(BuildContext context, Task task) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _TaskInfoSheet(task: task),
  );
}

class _TaskInfoSheet extends StatelessWidget {
  final Task task;

  const _TaskInfoSheet({required this.task});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final projects = context.watch<ProjectsProvider>();
    final project = task.projectId == null
        ? null
        : projects.getProjectById(task.projectId!);
    final tagsProvider = task.tags.isEmpty
        ? null
        : context.watch<TagsProvider>();
    final tags = tagsProvider == null
        ? const <Tag>[]
        : task.tags
              .map(tagsProvider.getById)
              .whereType<Tag>()
              .toList(growable: false);
    final due = task.dueDate;
    final priorityColor = _priorityColor(context);
    final statusColor = task.status.color;
    final height = (MediaQuery.sizeOf(context).height * 0.76).clamp(
      360.0,
      720.0,
    );

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: colors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(task.status.icon, size: 22, color: statusColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _Chip(
                            label: task.status.label(context),
                            color: statusColor,
                            icon: task.status.icon,
                          ),
                          _Chip(
                            label: task.priority.label(context),
                            color: priorityColor,
                            icon: Icons.flag_rounded,
                          ),
                          if (task.isMilestone)
                            _Chip(
                              label: l10n.taskMilestone,
                              color: colors.orange,
                              icon: Icons.flag_outlined,
                            ),
                          if (task.isFavorite)
                            _Chip(
                              label: l10n.favorite,
                              color: colors.orange,
                              icon: Icons.star_rounded,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: l10n.close,
                  icon: Icon(Icons.close_rounded, color: colors.textTertiary),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.border.withValues(alpha: 0.5)),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (task.description.trim().isNotEmpty) ...[
                    _SectionTitle(text: l10n.description),
                    const SizedBox(height: 6),
                    Text(
                      task.description.trim(),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (due != null)
                    _InfoRow(
                      icon: Icons.event_rounded,
                      label: l10n.dueDate,
                      value: task.isDateOnlyDue
                          ? FormatPrefs.formatDate(due)
                          : FormatPrefs.formatDateTime(due),
                      valueColor: task.isOverdue ? colors.red : null,
                    ),
                  if (project != null)
                    _InfoRow(
                      icon: Icons.folder_rounded,
                      label: l10n.project,
                      value: '${project.emoji} ${project.title}',
                    ),
                  _InfoRow(
                    icon: Icons.schedule_rounded,
                    label: l10n.estimatedHours,
                    value: _hours(task.estimatedHours),
                  ),
                  if (task.actualHours != null)
                    _InfoRow(
                      icon: Icons.timer_outlined,
                      label: l10n.actualHours,
                      value: _hours(task.actualHours!),
                    ),
                  _InfoRow(
                    icon: Icons.add_circle_outline_rounded,
                    label: l10n.itemCreated,
                    value: FormatPrefs.formatDateTime(task.createdAt),
                  ),
                  _InfoRow(
                    icon: Icons.update_rounded,
                    label: l10n.itemUpdated,
                    value: FormatPrefs.formatDateTime(task.updatedAt),
                  ),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _SectionTitle(text: l10n.tags),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tag in tags)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: tag.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: tag.color.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Text(
                              '#${tag.name}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: colors.readableText(tag.color),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (task.subtasks.isNotEmpty) ...[
                    Row(
                      children: [
                        _SectionTitle(text: l10n.subtasks),
                        const Spacer(),
                        Flexible(
                          child: Text(
                            '${task.subtasks.where((s) => s.isDone).length}/${task.subtasks.length}',
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colors.accentText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: task.progress,
                        minHeight: 5,
                        backgroundColor: colors.border,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          task.progress >= 1 ? colors.green : colors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final subtask in task.subtasks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              subtask.isDone
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              size: 15,
                              color: subtask.isDone
                                  ? colors.green
                                  : colors.textTertiary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                subtask.title,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: subtask.isDone
                                      ? colors.textTertiary
                                      : colors.textPrimary,
                                  decoration: subtask.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: colors.border.withValues(alpha: 0.5)),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.close),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed('/task', arguments: task.id);
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: Text(l10n.details),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _priorityColor(BuildContext context) {
    final colors = BrainColors.of(context);
    switch (task.priority) {
      case TaskPriority.low:
        return colors.priorityLow;
      case TaskPriority.medium:
        return colors.priorityMedium;
      case TaskPriority.high:
        return colors.priorityHigh;
      case TaskPriority.urgent:
        return colors.purple;
    }
  }

  String _hours(double hours) {
    final value = hours == hours.roundToDouble()
        ? hours.toStringAsFixed(0)
        : hours.toStringAsFixed(1);
    return '$value h';
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle({required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: colors.textTertiary,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: colors.textTertiary),
          const SizedBox(width: 9),
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: valueColor ?? colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _Chip({required this.label, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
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
    );
  }
}
