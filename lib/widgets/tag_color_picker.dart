// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'color_spectrum_picker.dart';

class TagColorPicker extends StatelessWidget {
  final int selectedColorValue;
  final ValueChanged<int> onColorChanged;

  const TagColorPicker({
    super.key,
    required this.selectedColorValue,
    required this.onColorChanged,
  });

  static const List<int> colorPalette = [
    0xFFEF4444,
    0xFFF97316,
    0xFFF59E0B,
    0xFFEAB308,
    0xFF84CC16,
    0xFF22C55E,
    0xFF10B981,
    0xFF14B8A6,
    0xFF06B6D4,
    0xFF0EA5E9,
    0xFF3B82F6,
    0xFF6366F1,
    0xFF8B5CF6,
    0xFF9D4EDD,
    0xFFA855F7,
    0xFFD946EF,
    0xFFEC4899,
    0xFFF43F5E,
    0xFF78716C,
    0xFFA8A29E,
    0xFF6B7280,
    0xFF4B5563,
    0xFF1C1917,
    0xFF18181B,
  ];

  @override
  Widget build(BuildContext context) {
    return ColorChoicePicker(
      values: colorPalette,
      selectedValue: selectedColorValue,
      size: 36,
      title: AppLocalizations.of(context).tagColor,
      onChanged: onColorChanged,
    );
  }
}
