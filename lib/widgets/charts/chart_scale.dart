// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

/// A rounded axis range for charts. [maxY] is a multiple of [interval], so
/// every grid line and every left label lands on the same value.
class ChartScale {
  final double maxY;
  final double interval;

  const ChartScale(this.maxY, this.interval);

  /// Picks a readable interval from 1, 2, 2.5, 5 or 10 times a power of ten.
  /// Counts pass [integers] so a four-division range never labels 2.5 tasks.
  factory ChartScale.forMax(
    double rawMax, {
    int divisions = 4,
    bool integers = false,
  }) {
    if (!rawMax.isFinite || rawMax <= 0) {
      return ChartScale(divisions.toDouble(), 1);
    }
    final rough = rawMax / divisions;
    final magnitude = math
        .pow(10, (math.log(rough) / math.ln10).floor())
        .toDouble();
    final normalized = rough / magnitude;
    final steps = integers
        ? const [1.0, 2.0, 3.0, 5.0, 10.0]
        : const [1.0, 2.0, 2.5, 5.0, 10.0];
    var step = steps.last;
    for (final candidate in steps) {
      if (normalized <= candidate) {
        step = candidate;
        break;
      }
    }
    var interval = step * magnitude;
    if (integers) interval = math.max(1, interval.roundToDouble());
    return ChartScale(interval * divisions, interval);
  }
}
