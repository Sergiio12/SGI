// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../config/design/app_colors.dart';

class TaskFormCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;

  const TaskFormCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      // Ink splashes and ListTiles paint on the nearest Material; the card
      // owns a coloured DecoratedBox, so keep a transparent Material inside it.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
