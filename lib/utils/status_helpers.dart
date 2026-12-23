// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import '../config/design/app_colors.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/goal.dart';
import '../models/project.dart';
import '../models/task.dart';

/// Single semantic palette for project states across filters, list, carousel,
/// board, detail and form.
///
/// active/planned share a cool blue family; paused is amber; completed green;
/// abandoned red.
Color projectStatusColor(ProjectStatus status, BrainColors colors) =>
    switch (status) {
      ProjectStatus.active => colors.blue,
      ProjectStatus.paused => colors.orange,
      ProjectStatus.completed => colors.green,
      ProjectStatus.abandoned => colors.red,
    };

/// Planned is a visual layer of an active project (future start date).
Color projectPlannedColor(BrainColors colors) => colors.cyan;

/// Single semantic palette for project priorities:
/// low neutral, medium amber, high orange/red, urgent intense red.
Color projectPriorityColor(TaskPriority priority, BrainColors colors) =>
    switch (priority) {
      TaskPriority.low => colors.priorityNone,
      TaskPriority.medium => colors.priorityMedium,
      TaskPriority.high => colors.orange,
      TaskPriority.urgent => colors.priorityHigh,
    };

Future<bool> showDeleteConfirmation(BuildContext context, {String? itemName}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<bool>(
    context: context,
    builder: (ctx) {
      final colors = BrainColors.of(ctx);
      return AlertDialog(
      backgroundColor: colors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.delete_outline_rounded,
                color: colors.red, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.moveToTrashTitle,
              style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 17),
            ),
          ),
        ],
      ),
      content: Text(
        // The dialog is shared by tasks, projects, notes, goals, diary entries
        // and transactions; the wording must not name one of them.
        itemName != null
            ? l10n.moveToTrashNamed(itemName)
            : l10n.moveToTrashContent,
        style: TextStyle(color: colors.textSecondary, fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(
            foregroundColor: colors.textSecondary,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          child: Text(l10n.cancel,
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.red,
            foregroundColor: BrainColors.readableOn(colors.red),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(l10n.delete,
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    );
    },
  ).then((v) => v ?? false);
}

// ─── TaskStatus ───────────────────────────────────────────────────────────────

extension TaskStatusUI on TaskStatus {
  String label(BuildContext context) => labelOf(AppLocalizations.of(context));

  /// Same label without a [BuildContext], for exporters and notifications.
  String labelOf(AppLocalizations l10n) {
    switch (this) {
      case TaskStatus.pending:
        return l10n.statusPending;
      case TaskStatus.inProgress:
        return l10n.statusInProgress;
      case TaskStatus.completed:
        return l10n.statusCompleted;
      case TaskStatus.cancelled:
        return l10n.statusCancelled;
    }
  }

  Color get color => BrainTheme.statusColor(this);

  IconData get icon {
    switch (this) {
      case TaskStatus.pending:
        return Icons.circle_outlined;
      case TaskStatus.inProgress:
        return Icons.play_circle_outline;
      case TaskStatus.completed:
        return Icons.check_circle;
      case TaskStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }
}

// ─── ProjectStatus ────────────────────────────────────────────────────────────

extension ProjectStatusUI on ProjectStatus {
  String label(BuildContext context) => labelOf(AppLocalizations.of(context));

  /// Same label without a [BuildContext], for exporters and notifications.
  String labelOf(AppLocalizations l10n) {
    switch (this) {
      case ProjectStatus.active:
        return l10n.active;
      case ProjectStatus.paused:
        return l10n.paused;
      case ProjectStatus.completed:
        return l10n.statusCompleted;
      case ProjectStatus.abandoned:
        return l10n.abandoned;
    }
  }

  Color get color {
    switch (this) {
      case ProjectStatus.active:
        return BrainTheme.statusColor(TaskStatus.inProgress);
      case ProjectStatus.paused:
        return BrainTheme.statusColor(TaskStatus.pending);
      case ProjectStatus.completed:
        return BrainTheme.statusColor(TaskStatus.completed);
      case ProjectStatus.abandoned:
        return BrainTheme.statusColor(TaskStatus.cancelled);
    }
  }

  IconData get icon {
    switch (this) {
      case ProjectStatus.active:
        return Icons.play_arrow_rounded;
      case ProjectStatus.paused:
        return Icons.pause_rounded;
      case ProjectStatus.completed:
        return Icons.check_rounded;
      case ProjectStatus.abandoned:
        return Icons.stop_rounded;
    }
  }
}

// ─── TaskPriority ─────────────────────────────────────────────────────────────

extension TaskPriorityUI on TaskPriority {
  String label(BuildContext context) => labelOf(AppLocalizations.of(context));

  /// Same label without a [BuildContext], for exporters and notifications.
  String labelOf(AppLocalizations l10n) {
    switch (this) {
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

// ─── GoalHorizon ──────────────────────────────────────────────────────────────

extension GoalHorizonUI on GoalHorizon {
  String label(BuildContext context) => labelOf(AppLocalizations.of(context));

  /// Same label without a [BuildContext], for exporters and notifications.
  String labelOf(AppLocalizations l10n) {
    switch (this) {
      case GoalHorizon.monthly:
        return l10n.goalMonthly;
      case GoalHorizon.quarterly:
        return l10n.goalQuarterly;
      case GoalHorizon.yearly:
        return l10n.goalYearly;
    }
  }
}
