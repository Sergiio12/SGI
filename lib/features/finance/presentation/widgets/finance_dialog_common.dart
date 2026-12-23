// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';

/// Shared discard confirmation for the three editable finance sheets.
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final colors = BrainColors.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.card,
      title: Text(AppLocalizations.of(ctx).discardTitle),
      content: Text(AppLocalizations.of(ctx).discardContent),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(AppLocalizations.of(ctx).cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.red,
            foregroundColor: BrainColors.readableOn(colors.red),
          ),
          child: Text(AppLocalizations.of(ctx).discard),
        ),
      ],
    ),
  );
  return result == true;
}
