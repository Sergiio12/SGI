// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';

class FinanceProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  final String? semanticsLabel;

  const FinanceProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final clamped = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return Semantics(
      label: semanticsLabel,
      value: '${(clamped * 100).round()}%',
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: height,
            backgroundColor: color.withValues(alpha: 0.14),
            color: color == colors.card ? colors.accent : color,
          ),
        ),
      ),
    );
  }
}
