// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Full-width field for choosing one or several related entities.
///
/// The editor screens used to expose links through 36-44 px buttons and rows.
/// A link is a first-class part of these records, so it gets the same visual
/// weight as a form field: a 62 px card with icon, label and current value.
class RelationField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Color? accent;
  final bool isSet;
  final bool dense;
  final Widget? trailing;
  final EdgeInsetsGeometry margin;

  const RelationField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.accent,
    this.isSet = false,
    this.dense = false,
    this.trailing,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final color = accent ?? colors.accent;
    final leadingSize = dense ? 32.0 : 38.0;
    final radius = BorderRadius.circular(dense ? 12 : 16);
    return Padding(
      padding: margin,
      child: Semantics(
        button: true,
        label: '$label: $value',
        child: Material(
          color: colors.card,
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Container(
              constraints: BoxConstraints(minHeight: dense ? 48 : 62),
              padding: EdgeInsets.symmetric(
                horizontal: dense ? 10 : 14,
                vertical: dense ? 7 : 10,
              ),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: isSet
                      ? color.withValues(alpha: 0.38)
                      : colors.border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: leadingSize,
                    height: leadingSize,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(dense ? 9 : 12),
                    ),
                    child: Icon(
                      icon,
                      size: dense ? 17 : 20,
                      color: color,
                    ),
                  ),
                  SizedBox(width: dense ? 9 : 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: dense ? 10.5 : 11.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                            color: colors.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          value,
                          maxLines: dense ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: dense ? 13 : 14,
                            fontWeight: FontWeight.w600,
                            color: isSet
                                ? colors.textPrimary
                                : colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing ??
                      Icon(
                        Icons.add_rounded,
                        size: dense ? 18 : 20,
                        color: color,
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

/// Large row for an entity that is already linked. The whole row opens the
/// entity and the trailing button only unlinks it.
class RelationSelectedTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Color? accent;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String removeTooltip;
  final EdgeInsetsGeometry margin;

  const RelationSelectedTile({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.accent,
    this.onTap,
    this.onRemove,
    required this.removeTooltip,
    this.margin = const EdgeInsets.only(bottom: 8),
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final color = accent ?? colors.accent;
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: margin,
      child: Container(
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: radius,
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: leading,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: removeTooltip,
                      onPressed: onRemove,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      icon: Icon(
                        Icons.link_off_rounded,
                        size: 18,
                        color: colors.textTertiary,
                      ),
                    )
                  else if (onTap != null)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.textTertiary,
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

/// Tag token large enough to be removable with a thumb.
class RelationTagChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onRemove;

  const RelationTagChip({
    super.key,
    required this.label,
    required this.color,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: onRemove != null,
      label: onRemove == null ? label : '$label, ${l10n.unlink}',
      child: Material(
        color: color.withValues(alpha: 0.13),
        borderRadius: radius,
        child: InkWell(
          onTap: onRemove,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: color.withValues(alpha: 0.26)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.readableText(color),
                  ),
                ),
                if (onRemove != null) ...[
                  const SizedBox(width: 5),
                  Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: colors.textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
