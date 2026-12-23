// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/dispose_on_unmount.dart';

class DashboardHeader extends StatelessWidget {
  final double todayProgress;
  final int completedUpcomingTasks;
  final int totalUpcomingTasks;
  final String intention;
  final ValueChanged<String> onIntentionChanged;

  const DashboardHeader({
    super.key,
    required this.todayProgress,
    required this.completedUpcomingTasks,
    required this.totalUpcomingTasks,
    required this.intention,
    required this.onIntentionChanged,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          const SizedBox(height: 10),
          _IntentionBanner(intention: intention, onIntentionChanged: onIntentionChanged),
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

class _IntentionBanner extends StatelessWidget {
  final String intention;
  final ValueChanged<String> onIntentionChanged;

  const _IntentionBanner({required this.intention, required this.onIntentionChanged});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: () => _showIntentionEditor(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.accent.withValues(alpha: 0.15),
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.lightbulb_outline_rounded,
                size: 14, color: colors.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                intention.isNotEmpty
                    ? intention
                    : AppLocalizations.of(context).diaryPromptMorning,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: intention.isNotEmpty
                      ? colors.textPrimary
                      : colors.textTertiary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Icons.edit_outlined,
                  size: 14, color: colors.accent),
            ),
          ],
        ),
      ),
    );
  }

  void _showIntentionEditor(BuildContext context) {
    final colors = BrainColors.of(context);
    final controller = TextEditingController(text: intention);
    final focusNode = FocusNode();
    showDialog(
      context: context,
      builder: (ctx) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (ctx.mounted) focusNode.requestFocus();
        });
        return DisposeOnUnmount(
          onDispose: () {
            controller.dispose();
            focusNode.dispose();
          },
          child: AlertDialog(
        backgroundColor: colors.card,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppLocalizations.of(context).dailyIntention,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: colors.textPrimary,
          ),
        ),
        content: TextField(
          selectAllOnFocus: false,
          controller: controller,
          focusNode: focusNode,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).intentionHint,
            hintStyle:
                TextStyle(color: colors.textTertiary, fontSize: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.accent),
            ),
            fillColor: colors.surface,
            filled: true,
          ),
          style: TextStyle(color: colors.textPrimary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () {
              onIntentionChanged(controller.text);
              Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(AppLocalizations.of(context).save),
          ),
        ],
        ),
      );
    },
    );
  }
}
