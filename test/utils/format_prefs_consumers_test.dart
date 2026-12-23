// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/time_block.dart';
import 'package:second_brain/utils/format_prefs.dart';

void main() {
  tearDown(FormatPrefs.resetToDefaults);

  test('time block labels follow the 12/24-hour preference', () {
    const block = TimeBlock(
      id: 'block-1',
      taskId: 'task-1',
      startHour: 14,
      startMinute: 30,
      endHour: 15,
      endMinute: 0,
    );
    expect(block.startLabel, '14:30');
    expect(block.endLabel, '15:00');

    FormatPrefs.update(timeFormat24h: false);
    expect(block.startLabel, '2:30 PM');
    expect(block.endLabel, '3:00 PM');
  });

  test('week helpers honor the configured first weekday', () {
    // 2026-10-01 is a Thursday (weekday 4).
    final firstOfMonth = DateTime(2026, 10, 1);

    expect(FormatPrefs.leadingBlanks(firstOfMonth, DateTime.monday), 3);
    expect(FormatPrefs.leadingBlanks(firstOfMonth, DateTime.sunday), 4);

    expect(FormatPrefs.weekdayForColumn(0, DateTime.monday), DateTime.monday);
    expect(FormatPrefs.weekdayForColumn(6, DateTime.monday), DateTime.sunday);
    expect(FormatPrefs.weekdayForColumn(0, DateTime.sunday), DateTime.sunday);
    expect(FormatPrefs.weekdayForColumn(1, DateTime.sunday), DateTime.monday);
  });

  test('formatMoney honors symbol position, decimals and grouping', () {
    expect(FormatPrefs.formatMoney(1234.567, symbol: '€'), '€1,234.57');

    FormatPrefs.update(moneySymbolPosition: 'after', moneyDecimals: 1);
    expect(FormatPrefs.formatMoney(1234.567, symbol: '€'), '1,234.6€');

    FormatPrefs.update(moneyDecimals: 0);
    expect(FormatPrefs.formatMoney(1234.567, symbol: '€'), '1,235€');
  });

  test('the decimal separator follows the app language', () {
    final previous = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = previous);

    Intl.defaultLocale = 'es';
    expect(FormatPrefs.formatMoney(1234.567, symbol: '€'), '€1.234,57');
    expect(FormatPrefs.formatMoneyWhole(1234.567, symbol: '€'), '€1.235');

    Intl.defaultLocale = 'en';
    expect(FormatPrefs.formatMoney(1234.567, symbol: '€'), '€1,234.57');
  });

  test('formatMoneyWhole drops the cents but keeps the symbol position', () {
    expect(FormatPrefs.formatMoneyWhole(1234.567, symbol: '€'), '€1,235');
    expect(FormatPrefs.formatMoneyWhole(-40.2, symbol: '€'), '€-40');

    FormatPrefs.update(moneySymbolPosition: 'after');
    expect(FormatPrefs.formatMoneyWhole(1234.567, symbol: '€'), '1,235€');
    expect(FormatPrefs.formatMoneyWhole(0, symbol: r'$'), r'0$');
  });

  test('formatMoneyCompact keeps chart axes short', () {
    expect(FormatPrefs.formatMoneyCompact(999, symbol: '€'), '€999');
    expect(FormatPrefs.formatMoneyCompact(1234, symbol: '€'), '€1.2k');
    expect(FormatPrefs.formatMoneyCompact(1500, symbol: '€'), '€1.5k');
    expect(FormatPrefs.formatMoneyCompact(12000, symbol: '€'), '€12k');
    expect(FormatPrefs.formatMoneyCompact(1200000, symbol: '€'), '€1.2M');
    expect(FormatPrefs.formatMoneyCompact(-2500, symbol: '€'), '€-2.5k');

    FormatPrefs.update(moneySymbolPosition: 'after');
    expect(FormatPrefs.formatMoneyCompact(1234, symbol: '€'), '1.2k€');

    final previous = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = previous);
    FormatPrefs.update(moneySymbolPosition: 'before');
    Intl.defaultLocale = 'es';
    expect(FormatPrefs.formatMoneyCompact(1500, symbol: '€'), '€1,5k');
  });

  test('formatDate follows the date format preference', () {
    final date = DateTime(2026, 3, 7);
    expect(FormatPrefs.formatDate(date), '07/03/2026');

    FormatPrefs.update(dateFormat: 'monthFirst');
    expect(FormatPrefs.formatDate(date), '03/07/2026');

    FormatPrefs.update(dateFormat: 'iso');
    expect(FormatPrefs.formatDate(date), '2026-03-07');
  });

  test('formatTime and formatDateTime follow the clock preference', () {
    final date = DateTime(2026, 3, 7, 14, 5);
    expect(FormatPrefs.formatTime(date), '14:05');
    expect(FormatPrefs.formatDateTime(date), '07/03/2026 14:05');

    FormatPrefs.update(timeFormat24h: false);
    expect(FormatPrefs.formatTime(date), '2:05 PM');
    expect(FormatPrefs.formatDateTime(date), '07/03/2026 2:05 PM');

    // Composed from the two patterns, so changing one changes both.
    FormatPrefs.update(dateFormat: 'iso');
    expect(FormatPrefs.formatDateTime(date), '2026-03-07 2:05 PM');
  });

  test('long date patterns follow the date format preference', () {
    expect(FormatPrefs.longDate(), 'dd MMM yyyy');
    expect(FormatPrefs.longDate(padded: false), 'd MMM yyyy');
    expect(FormatPrefs.longDateTime(padded: false), 'd MMM yyyy, HH:mm');

    FormatPrefs.update(dateFormat: 'monthFirst');
    expect(FormatPrefs.longDate(), 'MMM dd yyyy');
    expect(FormatPrefs.longDateTime(), 'MMM dd yyyy, HH:mm');

    FormatPrefs.update(dateFormat: 'iso');
    expect(FormatPrefs.longDate(padded: false), 'yyyy-MM-dd');
    expect(FormatPrefs.longDateTime(), 'yyyy-MM-dd HH:mm');

    FormatPrefs.update(dateFormat: 'monthFirst', timeFormat24h: false);
    expect(FormatPrefs.longDateTime(padded: false), 'MMM d yyyy, h:mm a');
  });
}
