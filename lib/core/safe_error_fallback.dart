// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// A compact, localized error surface used when a widget subtree cannot build.
/// It deliberately has no API for receiving or rendering an exception message.
class SafeErrorFallback extends StatelessWidget {
  const SafeErrorFallback({super.key, this.reportId});

  final String? reportId;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    final title = l10n?.errorBoundaryTitle ?? 'Something went wrong';
    final body = l10n?.unexpectedErrorBody ??
        'An error occurred. Please try again later and, if it persists, contact the developer.';

    return Material(
      color: colors.card,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: colors.red.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, color: colors.red, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  if (reportId != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      l10n?.errorReference(reportId!) ?? 'Reference: $reportId',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
