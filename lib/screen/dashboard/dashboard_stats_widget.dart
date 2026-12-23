// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/dashboard_data.dart';
import '../../utils/responsive_helper.dart';

import 'metrics_screens.dart';
import '../../widgets/app_chrome.dart';

class DashboardStatsGrid extends StatelessWidget {
  final DashboardData data;

  const DashboardStatsGrid({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.query_stats_rounded, color: colors.green, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.statistics,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: ResponsiveHelper.cardGridDelegate(
            context,
            baseCellHeight: 196,
            maxCellWidth: 220,
          ),
          children: [
            _StatsCard(
              title: l10n.tasks,
              value: '${data.activeTasksCount}',
              icon: Icons.checklist_rounded,
              color: colors.blue,
              subtitle: l10n.pendingTasks,
              progress: data.tasksProgressVal,
              progressLabel: l10n.metricsCompletedPercent(
                data.tasksProgressPercent,
              ),
              onTap: () => Navigator.push(
                context,
                appChromeRoute(builder: (_) => const TaskMetricsScreen()),
              ),
            ),
            _StatsCard(
              title: l10n.projects,
              value: '${data.activeProjectsCount}',
              icon: Icons.folder_open_outlined,
              color: colors.green,
              subtitle: l10n.active,
              progress: data.projectsProgressVal,
              progressLabel: l10n.metricsCompletedOfTotal(
                data.completedProjectsCount,
                data.totalProjectsCount,
              ),
              onTap: () => Navigator.push(
                context,
                appChromeRoute(builder: (_) => const ProjectMetricsScreen()),
              ),
            ),
            _StatsCard(
              title: l10n.goals,
              value: '${data.activeGoalsCount}',
              icon: Icons.track_changes_outlined,
              color: colors.accent,
              subtitle: l10n.active,
              progress: data.averageGoalProgress,
              progressLabel: l10n.metricsAverageProgress(
                data.averageGoalProgressPercent,
              ),
              onTap: () => Navigator.push(
                context,
                appChromeRoute(builder: (_) => const GoalMetricsScreen()),
              ),
            ),
            _StatsCard(
              title: l10n.notes,
              value: '${data.totalNotesCount}',
              icon: Icons.sticky_note_2_outlined,
              color: colors.cyan,
              subtitle: l10n.notebooksCount(data.notesNotebooksCount),
              onTap: () => Navigator.push(
                context,
                appChromeRoute(builder: (_) => const NoteMetricsScreen()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;
  final double? progress;
  final String? progressLabel;
  final VoidCallback onTap;

  const _StatsCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.subtitle,
    this.progress,
    this.progressLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: color.withValues(alpha: 0.15), width: 1),
      ),
      color: colors.card,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: color.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_outward_rounded,
                    size: 14,
                    color: colors.textTertiary.withValues(alpha: 0.5),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -1,
                  color: colors.readableText(color),
                  shadows: [
                    Shadow(
                      color: color.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: colors.textSecondary),
              ),
              const Spacer(),
              if (progress != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: colors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                if (progressLabel != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    progressLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: colors.readableText(color),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
