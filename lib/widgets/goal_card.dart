// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../utils/goal_schedule.dart';
import '../utils/time_ago.dart';
import '../models/goal.dart';
import '../models/tag.dart';
import '../providers/tags_provider.dart';
import '../utils/haptic_helper.dart';
import '../utils/format_prefs.dart';
import '../utils/status_helpers.dart';

class GoalCard extends StatelessWidget {
  final Goal goal;
  final int projectCount;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;
  final VoidCallback? onEdit;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onSharePdf;
  final bool isSelected;
  final ValueChanged<bool>? onSelect;
  final VoidCallback? onLongPress;

  const GoalCard({
    super.key,
    required this.goal,
    required this.projectCount,
    this.onTap,
    this.onDelete,
    this.onDuplicate,
    this.onEdit,
    this.onToggleFavorite,
    this.onSharePdf,
    this.isSelected = false,
    this.onSelect,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final inSelectionMode = onSelect != null;
    final colors = BrainColors.of(context);
    final color = Color(goal.colorValue);
    final behind =
        goal.progress < 1 &&
        GoalSchedule.current(goal.horizon).isBehind(goal.progress);
    final borderColor = isSelected
        ? colors.accent
        : color.withValues(alpha: 0.3);

    Widget cardContent = Semantics(
      label:
          '${goal.title}, ${(goal.progress * 100).toInt()}% ${AppLocalizations.of(context).goal}',
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
          side: BorderSide(color: borderColor, width: isSelected ? 2 : 1),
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
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: color.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.track_changes_rounded,
                        color: color,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildBadge(
                                goal.horizon.label(context),
                                colors.surface,
                                colors.textTertiary,
                              ),
                              if (goal.progress >= 1)
                                _buildBadge(
                                  AppLocalizations.of(context).statusCompleted,
                                  colors.green.withValues(alpha: 0.15),
                                  colors.green,
                                ),
                              if (behind)
                                _buildBadge(
                                  AppLocalizations.of(
                                    context,
                                  ).goalBehindSchedule,
                                  colors.red.withValues(alpha: 0.14),
                                  colors.readableText(colors.red),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (!inSelectionMode)
                      PopupMenuButton<String>(
                        color: colors.card,
                        surfaceTintColor: colors.card.withValues(alpha: 0),
                        icon: Icon(
                          Icons.more_horiz,
                          color: colors.textTertiary,
                        ),
                        onSelected: (value) {
                          switch (value) {
                            case 'edit':
                              if (onEdit != null) {
                                onEdit!();
                              } else {
                                Navigator.pushNamed(
                                  context,
                                  '/goal',
                                  arguments: goal.id,
                                );
                              }
                            case 'duplicate':
                              onDuplicate?.call();
                            case 'favorite':
                              onToggleFavorite?.call();
                            case 'share':
                              onSharePdf?.call();
                            case 'delete':
                              onDelete?.call();
                          }
                        },
                        itemBuilder: (context) {
                          final l10n = AppLocalizations.of(context);
                          return [
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: colors.textSecondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    l10n.editGoal,
                                    style: TextStyle(color: colors.textPrimary),
                                  ),
                                ],
                              ),
                            ),
                            if (onDuplicate != null)
                              PopupMenuItem(
                                value: 'duplicate',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.copy_rounded,
                                      size: 18,
                                      color: colors.textSecondary,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      l10n.duplicate,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (onToggleFavorite != null)
                              PopupMenuItem(
                                value: 'favorite',
                                child: Row(
                                  children: [
                                    Icon(
                                      goal.isFavorite
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 18,
                                      color: colors.orange,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      goal.isFavorite
                                          ? l10n.removeFromFavorites
                                          : l10n.addToFavorites,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (onSharePdf != null)
                              PopupMenuItem(
                                value: 'share',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.picture_as_pdf_outlined,
                                      size: 18,
                                      color: colors.textSecondary,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      l10n.sharePdf,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (onDelete != null) ...[
                              const PopupMenuDivider(),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: colors.red,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      l10n.delete,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ];
                        },
                      ),
                  ],
                ),
                if (goal.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    goal.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
                if (goal.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Consumer<TagsProvider>(
                    builder: (context, tp, _) {
                      final tags = goal.tags
                          .map((id) => tp.getById(id))
                          .whereType<Tag>()
                          .take(3)
                          .toList();
                      if (tags.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: tags
                            .map(
                              (tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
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
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: goal.progress),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 8,
                      backgroundColor: colors.border,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.analytics_outlined,
                      size: 14,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${goal.metricLabel}: '
                        '${FormatPrefs.formatNumber(goal.currentValue)} / '
                        '${FormatPrefs.formatNumber(goal.targetValue)}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.folder_outlined,
                      size: 14,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '$projectCount',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.access_time,
                      size: 14,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        timeAgoShort(goal.updatedAt),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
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
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1, end: 0, curve: Curves.easeOut);

    if (inSelectionMode) {
      cardContent = cardContent;
    } else {
      cardContent = Slidable(
        key: Key(goal.id),
        endActionPane: onDelete != null
            ? ActionPane(
                motion: const BehindMotion(),
                children: [
                  SlidableAction(
                    onPressed: (_) {
                      HapticHelper.heavy();
                      onDelete?.call();
                    },
                    backgroundColor: colors.red,
                    foregroundColor: BrainColors.readableOn(colors.red),
                    icon: Icons.delete_outline_rounded,
                    label: AppLocalizations.of(context).delete,
                    borderRadius: BorderRadius.circular(BrainRadius.scale(20)),
                  ),
                ],
              )
            : null,
        child: cardContent,
      );
    }

    if (isSelected) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          cardContent,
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
    return cardContent;
  }

  Widget _buildBadge(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
    );
  }
}
