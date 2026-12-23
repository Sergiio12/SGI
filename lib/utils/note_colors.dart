// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../models/note.dart';

const int defaultNoteColorValue = 0xFF1E1E2E;

/// Colours offered by the note editor and the quick picker on a card. They
/// are stored as-is; [notePaperColorFor] turns them into the soft paper the
/// card actually paints.
const List<int> noteColorChoices = [
  defaultNoteColorValue,
  0xFFF59E0B,
  0xFFF97316,
  0xFFEF4444,
  0xFFEC4899,
  0xFF8B5CF6,
  0xFF3B82F6,
  0xFF14B8A6,
  0xFF84CC16,
  0xFF22C55E,
];

const List<Color> _fallbackPapers = [
  Color(0xFFFFF2B3),
  Color(0xFFFFD6A5),
  Color(0xFFB8F0E4),
  Color(0xFFCDEBC0),
  Color(0xFFF7C9DE),
  Color(0xFFD8E4FF),
];

/// Google Keep style paper: the chosen note colour becomes a soft, readable
/// pastel. Notes still on the old dark default get a stable colour from the
/// Keep-like palette based on their id, so a new board is not all grey.
Color notePaperColorFor(int colorValue, String seed) {
  if (colorValue == defaultNoteColorValue) {
    final sum = seed.codeUnits.fold<int>(0, (value, unit) => value + unit);
    return _fallbackPapers[sum % _fallbackPapers.length];
  }
  final base = HSLColor.fromColor(Color(colorValue));
  final saturation = base.saturation.clamp(0.45, 0.80);
  final lightness = base.lightness.clamp(0.84, 0.90);
  return HSLColor.fromAHSL(1, base.hue, saturation, lightness).toColor();
}

Color notePaperColor(Note note) => notePaperColorFor(note.colorValue, note.id);

/// Swatch shown by the pickers. The old "default" value is a neutral paper
/// because its actual colour is chosen automatically from the note id.
Color notePickerSwatchColor(int colorValue) =>
    colorValue == defaultNoteColorValue
    ? const Color(0xFFF1F3F4)
    : Color(colorValue);
