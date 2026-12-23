// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/widgets/charts/chart_scale.dart';

void main() {
  test('rounds money axes up to a readable step', () {
    final small = ChartScale.forMax(1234);
    expect(small.interval, 500);
    expect(small.maxY, 2000);

    final large = ChartScale.forMax(145000);
    expect(large.interval, 50000);
    expect(large.maxY, 200000);
  });

  test('integer axes never label fractions of a count', () {
    final scale = ChartScale.forMax(9, integers: true);
    expect(scale.interval, 3);
    expect(scale.maxY, 12);
    expect(scale.maxY % scale.interval, 0);
  });

  test('an empty or invalid maximum still yields a usable axis', () {
    expect(ChartScale.forMax(0).maxY, 4);
    expect(ChartScale.forMax(double.nan).interval, 1);
  });

  test('every scale covers its maximum in whole divisions', () {
    for (final raw in [1.0, 9.0, 37.0, 1234.0, 999999.0]) {
      final scale = ChartScale.forMax(raw);
      expect(scale.maxY, greaterThanOrEqualTo(raw));
      expect(scale.interval, greaterThan(0));
      expect(scale.maxY / scale.interval, 4);
    }
  });
}
