// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// "This item is gone" for detail screens: the item was deleted while open,
/// never existed (a stale link), or the provider reloaded without it.
///
/// Replaces the endless spinner these screens used to show for a missing
/// item. Provider lookups are synchronous, so once the provider has loaded,
/// null means missing, not loading.
class EntityGoneView extends StatelessWidget {
  final IconData icon;

  const EntityGoneView({
    super.key,
    this.icon = Icons.search_off_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: colors.textTertiary.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.itemGoneTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.itemGoneBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.textTertiary),
            ),
            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(l10n.goBack),
            ),
          ],
        ),
      ),
    );
  }
}
