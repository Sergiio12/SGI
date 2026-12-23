// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task.dart';
import '../../providers/tasks_provider.dart';
import '../../widgets/task_card.dart';

class OverdueSection extends StatelessWidget {
  final List<Task> overdueTasks;

  const OverdueSection({super.key, required this.overdueTasks});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Column(
      children: [
        _SectionHeader(
          title: l10n.overdueTasks,
          icon: Icons.warning_amber_rounded,
          count: overdueTasks.length,
          color: colors.red,
        ),
        const SizedBox(height: 12),
        ...overdueTasks.map(
              (task) => TaskCard(
                task: task,
                onTap: () => Navigator.pushNamed(
                  context,
                  '/task',
                  arguments: task.id,
                ),
                onToggle: () =>
                    context.read<TasksProvider>().toggleTaskStatus(task.id),
              ),
            ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final int? count;
  final Color color;

  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.color,
    this.count,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final titleFontSize = screenWidth < 400
        ? 15.0
        : screenWidth < 600
            ? 16.0
            : 18.0;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: titleFontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: colors.textPrimary,
            ),
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.readableText(color),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
