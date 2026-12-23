// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import 'finance_tokens.dart';

/// A single-idea financial surface: hairline border, subtle elevation and no
/// decorative gradient unless the caller supplies one intentionally.
class FinanceSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final String? semanticsLabel;

  const FinanceSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = FinanceTokens.radiusLg,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final shape = BorderRadius.circular(radius);
    final decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? colors.card,
        borderRadius: shape,
        border: Border.all(color: borderColor ?? colors.hairline),
      ),
      child: child,
    );
    final content = onTap == null
        ? decorated
        : Material(
            color: Colors.transparent,
            borderRadius: shape,
            child: InkWell(borderRadius: shape, onTap: onTap, child: decorated),
          );
    if (semanticsLabel == null) return content;
    return Semantics(
      button: onTap != null,
      label: semanticsLabel,
      child: content,
    );
  }
}
