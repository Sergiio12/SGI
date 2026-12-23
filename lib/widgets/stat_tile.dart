// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';

/// Uniform KPI tile used by every statistics screen.
///
/// The previous cards were a label and a number in a square. This one keeps
/// the density but adds the icon, an optional caption and a progress track, so
/// a statistic reads at a glance instead of looking like a spreadsheet cell.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final String? caption;
  final double? progress;
  final String? progressLabel;
  final VoidCallback? onTap;

  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.caption,
    this.progress,
    this.progressLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final valueColor = colors.readableText(color);
    final card = Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.13), colors.card, colors.card],
          stops: const [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: valueColor),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 13,
                  color: colors.textTertiary.withValues(alpha: 0.7),
                ),
            ],
          ),
          const SizedBox(height: 9),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: valueColor,
              ),
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: colors.textTertiary),
            ),
          const Spacer(),
          if (progress != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: colors.border.withValues(alpha: 0.6),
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
                  color: colors.textTertiary,
                ),
              ),
            ],
          ],
        ],
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        child: card,
      ),
    );
  }
}

/// Two columns on phones, up to four on wide layouts. Every tile gets the same
/// height so rows stay aligned even when only some of them carry a progress
/// track.
class StatGrid extends StatelessWidget {
  final List<Widget> children;
  final double tileHeight;

  const StatGrid({super.key, required this.children, this.tileHeight = 136});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 4 : 2;
        final width =
            (constraints.maxWidth - BrainSpacing.sm * (columns - 1)) / columns;
        // The tile has fixed text sizes; scale its box with the user's text
        // scale so a two-line label cannot overflow it.
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(1.0, 1.5);
        final height = tileHeight * textScale;
        return Wrap(
          spacing: BrainSpacing.sm,
          runSpacing: BrainSpacing.sm,
          children: [
            for (final child in children)
              SizedBox(width: width, height: height, child: child),
          ],
        );
      },
    );
  }
}
