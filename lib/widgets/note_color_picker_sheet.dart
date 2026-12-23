// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../utils/note_colors.dart';
import 'color_spectrum_picker.dart';

/// Small colour sheet used from a note card. Returns the chosen stored colour
/// value, or null when the sheet is dismissed.
Future<int?> showNoteColorPickerSheet(
  BuildContext context, {
  required int selectedValue,
}) {
  final colors = BrainColors.of(context);
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: colors.surface,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.noteColor,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            ColorChoicePicker(
              values: noteColorChoices,
              selectedValue: selectedValue,
              displayColor: notePickerSwatchColor,
              size: 44,
              title: l10n.noteColor,
              onChanged: (value) => Navigator.pop(ctx, value),
            ),
          ],
        ),
      ),
    ),
  );
}
