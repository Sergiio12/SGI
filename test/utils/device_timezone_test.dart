// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/device_timezone.dart';

void main() {
  test('timezoneOffsetLabelFromDuration formats compact UTC offsets', () {
    expect(timezoneOffsetLabelFromDuration(Duration.zero), 'UTC');
    expect(timezoneOffsetLabelFromDuration(const Duration(hours: 1)), 'UTC+1');
    expect(timezoneOffsetLabelFromDuration(const Duration(hours: -5)), 'UTC-5');
    expect(
      timezoneOffsetLabelFromDuration(
        const Duration(hours: 5, minutes: 30),
      ),
      'UTC+05:30',
    );
    expect(
      timezoneOffsetLabelFromDuration(const Duration(hours: -3, minutes: -30)),
      'UTC-03:30',
    );
  });
}
