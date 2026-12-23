// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../utils/haptic_helper.dart';

/// Collapsible card used by the task, project and goal detail screens.
///
/// The whole header is tappable, the chevron rotates smoothly and the body
/// expands with a short ease-out animation. Pass [initiallyExpanded] false for
/// secondary sections the user opens on demand.
class ExpandableDetailSection extends StatefulWidget {
  const ExpandableDetailSection({
    super.key,
    required this.title,
    required this.icon,
    this.accentColor,
    this.subtitle,
    this.trailing,
    this.children = const [],
    this.initiallyExpanded = true,
    this.margin = const EdgeInsets.only(bottom: 12),
    this.contentPadding = const EdgeInsets.fromLTRB(14, 0, 14, 14),
    this.onToggle,
  });

  final String title;
  final IconData icon;
  final Color? accentColor;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final bool initiallyExpanded;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry contentPadding;
  final ValueChanged<bool>? onToggle;

  @override
  State<ExpandableDetailSection> createState() =>
      _ExpandableDetailSectionState();
}

class _ExpandableDetailSectionState extends State<ExpandableDetailSection> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  void _toggle() {
    HapticHelper.selection();
    setState(() => _expanded = !_expanded);
    widget.onToggle?.call(_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = widget.accentColor ?? colors.accent;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final subtitle = widget.subtitle?.trim();
    // The subtitle is a closed-state preview: repeating it above the body
    // once expanded made descriptions and summaries read twice.
    final showSubtitle = !_expanded && subtitle != null && subtitle.isNotEmpty;
    return Padding(
      padding: widget.margin,
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: accent.withValues(alpha: 0.16)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _expanded,
              label: widget.title,
              child: InkWell(
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          widget.icon,
                          size: 18,
                          color: colors.readableText(accent),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.1,
                                color: colors.textPrimary,
                              ),
                            ),
                            if (showSubtitle)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.25,
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (widget.trailing != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: widget.trailing!,
                        ),
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.expand_more_rounded,
                          size: 21,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: duration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: widget.contentPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: widget.children,
                      ),
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small rounded metric/tag badge shared by the redesigned detail headers.
class DetailPill extends StatelessWidget {
  const DetailPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final foreground = colors.readableText(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// One choice inside a [DetailComboChip].
class DetailComboOption<T> {
  const DetailComboOption({
    required this.value,
    required this.label,
    this.icon,
    this.color,
  });

  final T value;
  final String label;
  final IconData? icon;
  final Color? color;
}

/// Compact popup selector for detail headers and filter bars.
class DetailComboChip<T> extends StatelessWidget {
  const DetailComboChip({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
    this.color,
    this.menuKey,
  });

  final IconData icon;
  final String label;
  final String value;
  final List<DetailComboOption<T>> options;
  final ValueChanged<T> onSelected;
  final Color? color;
  final Key? menuKey;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = color ?? colors.accent;
    return PopupMenuButton<T>(
      key: menuKey,
      tooltip: label,
      onSelected: onSelected,
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      itemBuilder: (context) => [
        for (final option in options)
          PopupMenuItem<T>(
            value: option.value,
            child: Row(
              children: [
                if (option.icon != null)
                  Icon(
                    option.icon,
                    size: 16,
                    color: option.color ?? colors.textSecondary,
                  ),
                if (option.icon != null) const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: option.label == value
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (option.label == value)
                  Icon(Icons.check_rounded, size: 16, color: colors.accentText),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: accent),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                      color: colors.textTertiary,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 3),
            Icon(Icons.expand_more_rounded, size: 16, color: colors.textTertiary),
          ],
        ),
      ),
    );
  }
}
