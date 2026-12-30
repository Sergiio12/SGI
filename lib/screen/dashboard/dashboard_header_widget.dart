// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';

class DashboardHeader extends StatelessWidget {
  final double todayProgress;
  final int completedUpcomingTasks;
  final int totalUpcomingTasks;

  const DashboardHeader({
    super.key,
    required this.todayProgress,
    required this.completedUpcomingTasks,
    required this.totalUpcomingTasks,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final hour = DateTime.now().hour;
    final l10n = AppLocalizations.of(context);
    final greeting = hour >= 7 && hour <= 12
        ? l10n.greetingMorning
        : hour >= 13 && hour <= 21
            ? l10n.greetingAfternoon
            : l10n.greetingEvening;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.card,
            colors.surface.withValues(alpha: 0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.15),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDate(context, DateTime.now()),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.accentText,
                  ),
                ),
              ],
            ),
          ),
          _CircularProgress(
            progress: todayProgress,
            completed: completedUpcomingTasks,
            total: totalUpcomingTasks,
          ),
        ],
      ),
    );
  }

  String _formatDate(BuildContext context, DateTime date) {
    final localeName = AppLocalizations.of(context).localeName;
    try {
      return DateFormat.MMMMEEEEd(localeName).format(date);
    } catch (_) {
      // A device can report a locale before intl has loaded its symbols.
      // Falling back to English is preferable to throwing from the hero card.
      return DateFormat.MMMMEEEEd('en').format(date);
    }
  }
}

class _CircularProgress extends StatelessWidget {
  final double progress;
  final int completed;
  final int total;

  const _CircularProgress({
    required this.progress,
    required this.completed,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: colors.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: colors.hairline,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(5),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: 5,
            backgroundColor: colors.border,
            valueColor: AlwaysStoppedAnimation<Color>(
              progress == 1.0
                  ? colors.green
                  : colors.accent,
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(progress * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                '$completed/$total',
                style: TextStyle(
                  fontSize: 8,
                  color: colors.textTertiary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
