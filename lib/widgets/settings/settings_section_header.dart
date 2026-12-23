// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';

/// Quiet section caption for settings screens: an uppercase label, an optional
/// live summary and nothing else. No icon tiles or per-section colours.
class SettingsSectionHeader extends StatelessWidget {
  final String title;

  /// Short, live summary of what the section contains (current theme,
  /// enabled features, ...). Rendered under the uppercased title.
  final String? subtitle;

  const SettingsSectionHeader({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
              letterSpacing: 1.25,
              height: 1.2,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: colors.textTertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
