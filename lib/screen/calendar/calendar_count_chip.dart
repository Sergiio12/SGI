// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/tokens.dart';

/// Compact icon + count chip shared by the month grid and the week/day
/// all-day row so every calendar view uses the same category symbols.
class CalendarCountChip extends StatelessWidget {
  const CalendarCountChip({
    super.key,
    required this.icon,
    required this.count,
    required this.tint,
    required this.foreground,
  });

  final IconData icon;
  final int count;
  final Color tint;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: BrainCalendarTokens.chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: BrainSpacing.sm - 2),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(BrainRadius.xs),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: BrainCalendarTokens.chipIconSize,
              color: foreground,
            ),
            const SizedBox(width: BrainSpacing.xxs + 1),
            Text(
              '$count',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: BrainCalendarTokens.chipFontSize,
                fontWeight: FontWeight.w800,
                color: foreground,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
