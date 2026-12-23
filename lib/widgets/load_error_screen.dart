// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';

/// "The data could not be read" as a standalone block, for the places where it
/// appears inside a screen that is already there (a list, a day panel) instead
/// of replacing the whole screen. Use [LoadErrorScreen] for the latter.
class LoadErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback? onRestoreBackup;

  /// A tighter layout for inline use (no 64 px badge gaps, smaller icon).
  final bool compact;

  const LoadErrorView({
    super.key,
    required this.onRetry,
    this.onRestoreBackup,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final badge = compact ? 48.0 : 64.0;

    // Deliberately not scrollable: the inline call sites live inside lists that
    // already scroll, and the full screen variant adds the scroll view it needs
    // for very small screens or very large font scales.
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? BrainSpacing.lg : BrainSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: badge,
                height: badge,
                decoration: BoxDecoration(
                  color: colors.orange.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(BrainRadius.lg),
                ),
                child: Icon(
                  Icons.cloud_off_rounded,
                  color: colors.orange,
                  size: compact ? 22 : 30,
                ),
              ),
              SizedBox(height: compact ? BrainSpacing.md : BrainSpacing.xl),
              Text(
                l10n.loadErrorTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 16 : 20,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: BrainSpacing.sm),
              Text(
                l10n.loadErrorBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 13 : 14,
                  height: 1.4,
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(height: compact ? BrainSpacing.lg : BrainSpacing.xxl),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(l10n.loadErrorRetry),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BrainRadius.md),
                    ),
                  ),
                ),
              ),
              if (onRestoreBackup != null) ...[
                SizedBox(height: compact ? BrainSpacing.sm : BrainSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onRestoreBackup,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: Text(l10n.restoreEncryptedBackup),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.textPrimary,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BrainRadius.md),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Full screen state for "the data could not be read".
///
/// The providers keep `isLoaded` false when a load fails, so the screens must
/// not be shown with empty lists (saving one would overwrite the stored
/// documents). This screen replaces the endless spinner that used to be the
/// only feedback in that situation, and can expose recovery when the caller
/// has a backup-restore route available.
class LoadErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback? onRestoreBackup;

  const LoadErrorScreen({
    super.key,
    required this.onRetry,
    this.onRestoreBackup,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          child: LoadErrorView(
            onRetry: onRetry,
            onRestoreBackup: onRestoreBackup,
          ),
        ),
      ),
    );
  }
}
