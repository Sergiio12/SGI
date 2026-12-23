// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Shared compact favourite toggle used by collection cards and detail rows.
class FavoriteIconButton extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onPressed;
  final double iconSize;

  const FavoriteIconButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
    this.iconSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = isFavorite ? l10n.removeFromFavorites : l10n.addToFavorites;
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(
        isFavorite ? Icons.favorite : Icons.favorite_outline,
        size: iconSize,
        color: isFavorite ? colors.red : colors.textTertiary,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
