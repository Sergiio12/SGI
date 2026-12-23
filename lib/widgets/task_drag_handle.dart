// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/task.dart';

/// A compact drag source for scheduling an active task in Today.
class TaskDragHandle extends StatelessWidget {
  final Task task;
  final IconData icon;
  final VoidCallback? onTap;
  final String? tapTooltip;

  const TaskDragHandle({
    super.key,
    required this.task,
    this.icon = Icons.drag_indicator_rounded,
    this.onTap,
    this.tapTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Tooltip(
      message: l10n.dragTaskHint,
      child: Draggable<Task>(
        data: task,
        feedback: Material(
          color: colors.card,
          elevation: 6,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 240,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.drag_indicator_rounded, color: colors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        childWhenDragging: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Icon(
              icon,
              color: colors.textTertiary.withValues(alpha: 0.4),
            ),
          ),
        ),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: onTap == null
                ? Icon(icon, size: 20, color: colors.textTertiary)
                : IconButton(
                    onPressed: onTap,
                    tooltip: tapTooltip ?? l10n.dragTaskHint,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    icon: Icon(icon, size: 16, color: colors.accent),
                  ),
          ),
        ),
      ),
    );
  }
}
