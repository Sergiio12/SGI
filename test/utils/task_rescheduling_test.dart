// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/task_rescheduling.dart';

void main() {
  group('dateWithOriginalDueTime', () {
    test('changes the day while preserving an existing due time', () {
      final result = dateWithOriginalDueTime(
        DateTime(2026, 10, 9),
        DateTime(2026, 10, 6, 15, 45, 12, 123, 456),
      );

      expect(result, DateTime(2026, 10, 9, 15, 45, 12, 123, 456));
    });

    test('keeps date-only tasks at local midnight', () {
      final result = dateWithOriginalDueTime(DateTime(2026, 10, 9), null);

      expect(result, DateTime(2026, 10, 9));
    });
  });
}
