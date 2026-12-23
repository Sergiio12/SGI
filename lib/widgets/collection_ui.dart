// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../utils/haptic_helper.dart';
import 'collection_header_visibility.dart';
import 'search_field.dart';

/// Search, filter actions and the primary selector, laid out the same way on
/// tasks, goals, projects, notes and the library modules.
class CollectionSearchHeader extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onCleared;
  final List<Widget> actions;
  final Widget? selector;
  final List<Widget> activeFilters;
  final VoidCallback onClearFilters;
  final String clearLabel;

  /// Screens that keep their own collapsed state pass it here; the collection
  /// screens share [collectionHeaderCollapsed].
  final ValueNotifier<bool>? collapseNotifier;

  const CollectionSearchHeader({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onCleared,
    this.actions = const [],
    this.selector,
    this.activeFilters = const [],
    required this.onClearFilters,
    required this.clearLabel,
    this.collapseNotifier,
  });

  @override
  Widget build(BuildContext context) {
    final notifier = collapseNotifier ?? collectionHeaderCollapsed;
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, collapsed, _) {
        final l10n = AppLocalizations.of(context);
        final colors = BrainColors.of(context);
        // Collapsed: only the chevron stays, at the trailing edge where the
        // toggle was.
        if (collapsed) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
            child: Align(
              alignment: Alignment.centerRight,
              // The header sits inside a loose-height overlay. Without the
              // factor the alignment would take the whole viewport, the
              // content would be pushed down a full screen and only the
              // chevron would remain visible in the middle.
              heightFactor: 1,
              child: IconButton(
                onPressed: () => notifier.value = false,
                tooltip: l10n.collectionHeaderShow,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: colors.textTertiary,
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search and toolbar actions share a single row on every screen;
              // the search field shrinks to leave the buttons beside it.
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: controller,
                      hintText: hintText,
                      onChanged: onChanged,
                      onCleared: onCleared,
                    ),
                  ),
                  for (final action in actions) ...[
                    const SizedBox(width: 6),
                    action,
                  ],
                  const SizedBox(width: 2),
                  IconButton(
                    onPressed: () => notifier.value = true,
                    tooltip: l10n.collectionHeaderHide,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    icon: Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 20,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
              if (activeFilters.isNotEmpty) ...[
                const SizedBox(height: 4),
                CollectionActiveFilters(
                  chips: activeFilters,
                  onClear: onClearFilters,
                  clearLabel: clearLabel,
                ),
              ],
              if (selector != null) ...[
                const SizedBox(height: 8),
                selector!,
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Square action used beside the search field. It keeps the same size, radius
/// and badge placement in every collection screen.
class CollectionToolbarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final int badgeCount;
  final VoidCallback onTap;

  const CollectionToolbarButton({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = colors.accent;
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: AnimatedContainer(
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : BrainAnimation.fast,
          curve: Curves.easeOutCubic,
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            color: isActive ? accent.withValues(alpha: 0.12) : colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActive ? accent.withValues(alpha: 0.35) : colors.border,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () {
                HapticHelper.selection();
                onTap();
              },
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Icon(
                      icon,
                      size: 20,
                      color: isActive ? accent : colors.textSecondary,
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        width: 18,
                        height: 18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$badgeCount',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.onAccent,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width segmented selector that gives the screens the same second row.
class CollectionSegmentedSelector<T> extends StatelessWidget {
  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>> onSelectionChanged;

  const CollectionSegmentedSelector({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: SegmentedButton<T>(
              segments: segments,
              selected: selected,
              showSelectedIcon: false,
              onSelectionChanged: onSelectionChanged,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                ),
                textStyle: WidgetStatePropertyAll(
                  (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
                      .copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  return states.contains(WidgetState.selected)
                      ? colors.accent.withValues(alpha: 0.16)
                      : colors.card;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  return states.contains(WidgetState.selected)
                      ? colors.accentText
                      : colors.textSecondary;
                }),
                side: WidgetStateProperty.resolveWith((states) {
                  return BorderSide(
                    color: states.contains(WidgetState.selected)
                        ? colors.accent.withValues(alpha: 0.4)
                        : colors.border.withValues(alpha: 0.5),
                  );
                }),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Active filters plus the single "clear all" action, in the same position on
/// every collection screen.
class CollectionActiveFilters extends StatelessWidget {
  final List<Widget> chips;
  final VoidCallback onClear;
  final String clearLabel;

  const CollectionActiveFilters({
    super.key,
    required this.chips,
    required this.onClear,
    required this.clearLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (chips.isEmpty) return const SizedBox.shrink();
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final chip in chips)
              Padding(padding: const EdgeInsets.only(right: 4), child: chip),
            Material(
              color: colors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: () {
                  HapticHelper.selection();
                  onClear();
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.clear_all, size: 11, color: colors.red),
                      const SizedBox(width: 4),
                      Text(
                        clearLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Removable chip used for an active filter in [CollectionActiveFilters].
class CollectionActiveFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;

  const CollectionActiveFilterChip({
    super.key,
    required this.label,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return InputChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onDeleted: onRemove,
      deleteIcon: const Icon(Icons.close, size: 14),
      backgroundColor: colors.card,
      labelStyle: TextStyle(color: colors.textPrimary),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Coloured bar, icon and count that introduces a group of cards.
class CollectionSectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  final IconData icon;

  const CollectionSectionHeader({
    super.key,
    required this.title,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.readableText(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
