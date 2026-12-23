// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Reads a JSON number that must be finite.
///
/// Strings may carry numeric values from older exports. NaN and Infinity are
/// rejected like malformed text: they cannot be laid out or compared and would
/// break calculations far from the field that stored them.
double? jsonDouble(Object? value) {
  if (value is num) {
    final number = value.toDouble();
    return number.isFinite ? number : null;
  }
  if (value is String) {
    final number = double.tryParse(value);
    return number != null && number.isFinite ? number : null;
  }
  return null;
}
