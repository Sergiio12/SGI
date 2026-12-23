// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import 'finance_surface.dart';

/// Financial KPI card: one magnitude, a semantic icon/label (never colour
/// alone) and a natural height that grows with the text instead of clipping.
class FinanceKpiCard extends StatelessWidget {
  final String label;
  final Widget value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? supportingText;
  final Color? supportingColor;
  final String? semanticsLabel;

  const FinanceKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
    this.supportingText,
    this.supportingColor,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final readable = colors.readableText(color);
    return FinanceSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      semanticsLabel: semanticsLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: readable),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DefaultTextStyle.merge(
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: colors.textPrimary,
            ),
            child: value,
          ),
          if (supportingText != null) ...[
            const SizedBox(height: 4),
            Text(
              supportingText!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: supportingColor ?? colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
