// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../config/design/app_colors.dart';
import '../utils/localization.dart';

class LoadingProgressFooter extends StatelessWidget {
  final double progress;
  final String statusText;
  final String? estimatedTime;

  const LoadingProgressFooter({
    super.key,
    required this.progress,
    required this.statusText,
    this.estimatedTime,
  });

  String get _displayEstimatedTime {
    if (estimatedTime != null) return estimatedTime!;

    final remaining = max(0, ((1 - progress) * 3).ceil());

    if (remaining <= 1) {
      return currentLocalizations().almostReady;
    }

    return '~${remaining}s';
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final textHigh = colors.textPrimary.withValues(
      alpha: isLight ? 0.85 : 0.92,
    );
    final textLow = colors.textPrimary.withValues(alpha: isLight ? 0.25 : 0.35);
    final textMinimal = colors.textPrimary.withValues(
      alpha: isLight ? 0.15 : 0.25,
    );
    final trackAlpha = isLight ? 0.10 : 0.06;
    return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Text(
                statusText,
                key: ValueKey(statusText),
                style: TextStyle(
                  color: textHigh,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: colors.textPrimary.withValues(alpha: trackAlpha),
                ),
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: progress.clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [colors.accent, colors.blue],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.accent.withValues(alpha: 0.4),
                              blurRadius: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(progress * 100).toInt()}%',
                  style: TextStyle(
                    color: colors.accentText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _displayEstimatedTime,
                  style: TextStyle(
                    color: textLow,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                '© ${DateTime.now().year} SGI',
                style: TextStyle(
                  color: textMinimal,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        )
        .animate()
        .fadeIn(delay: 300.ms, duration: 700.ms)
        .slideY(begin: 0.15, end: 0, curve: Curves.easeOutCubic);
  }
}
