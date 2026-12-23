// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/calendar_day.dart';

void main() {
  test('calendarDaysBetween counts calendar days, not 24-hour periods', () {
    expect(
      calendarDaysBetween(DateTime(2026, 3, 22), DateTime(2026, 3, 29)),
      7,
    );
    expect(
      calendarDaysBetween(DateTime(2026, 10, 25), DateTime(2026, 10, 26)),
      1,
    );
  });

  test('addCalendarDays keeps the wall-clock time', () {
    expect(
      addCalendarDays(DateTime(2026, 3, 28, 9, 30), 1),
      DateTime(2026, 3, 29, 9, 30),
    );
    expect(
      addCalendarDays(DateTime.utc(2026, 3, 28, 9, 30), 1),
      DateTime.utc(2026, 3, 29, 9, 30),
    );
  });

  test('startOfWeek honors the configured first weekday', () {
    final friday = DateTime(2026, 10, 30);
    expect(startOfWeek(friday), DateTime(2026, 10, 26));
    expect(
      startOfWeek(friday, weekStart: DateTime.sunday),
      DateTime(2026, 10, 25),
    );
  });
}
