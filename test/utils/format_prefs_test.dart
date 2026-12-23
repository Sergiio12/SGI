// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/format_prefs.dart';

void main() {
  group('FormatPrefs', () {
    setUp(FormatPrefs.resetToDefaults);

    test('defaults match the historical app behaviour', () {
      expect(FormatPrefs.weekStart, DateTime.monday);
      expect(FormatPrefs.dateFormat, 'dayFirst');
      expect(FormatPrefs.timeFormat24h, isTrue);
      expect(FormatPrefs.moneySymbolPosition, 'before');
      expect(FormatPrefs.moneyDecimals, 2);
      expect(FormatPrefs.timePattern, 'HH:mm');
      expect(FormatPrefs.datePattern, 'dd/MM/yyyy');
    });

    test('update applies valid values', () {
      FormatPrefs.update(
        weekStart: DateTime.sunday,
        dateFormat: 'monthFirst',
        timeFormat24h: false,
        moneySymbolPosition: 'after',
        moneyDecimals: 0,
      );

      expect(FormatPrefs.weekStart, DateTime.sunday);
      expect(FormatPrefs.dateFormat, 'monthFirst');
      expect(FormatPrefs.timeFormat24h, isFalse);
      expect(FormatPrefs.moneySymbolPosition, 'after');
      expect(FormatPrefs.moneyDecimals, 0);
      expect(FormatPrefs.timePattern, 'h:mm a');
      expect(FormatPrefs.datePattern, 'MM/dd/yyyy');
    });

    test('update keeps the current value for invalid input', () {
      FormatPrefs.update(
        weekStart: 0,
        dateFormat: 'not-a-format',
        moneySymbolPosition: 'middle',
        moneyDecimals: 12,
      );

      expect(FormatPrefs.weekStart, DateTime.monday);
      expect(FormatPrefs.dateFormat, 'dayFirst');
      expect(FormatPrefs.moneySymbolPosition, 'before');
      expect(FormatPrefs.moneyDecimals, 2);
    });

    test('iso date pattern', () {
      FormatPrefs.update(dateFormat: 'iso');
      expect(FormatPrefs.datePattern, 'yyyy-MM-dd');
    });

    test('parseMoney rejects non-finite values and rounds to cents', () {
      expect(FormatPrefs.parseMoney('10,999'), 11.0);
      expect(FormatPrefs.parseMoney('10.994'), 10.99);
      expect(FormatPrefs.parseMoney('Infinity'), isNull);
      expect(FormatPrefs.parseMoney('NaN'), isNull);
      expect(FormatPrefs.parseMoney(''), isNull);
      expect(FormatPrefs.parseMoney('not money'), isNull);
    });

    test('compact money upgrades a value that rounds up a unit', () {
      expect(
        FormatPrefs.formatMoneyCompact(999999, symbol: '€'),
        contains('1M'),
      );
      expect(
        FormatPrefs.formatMoneyCompact(999999, symbol: '€'),
        isNot(contains('k')),
      );
      expect(
        FormatPrefs.formatMoneyCompact(999999999, symbol: '€'),
        contains('1B'),
      );
    });

    test('resetToDefaults restores every field', () {
      FormatPrefs.update(
        weekStart: DateTime.wednesday,
        dateFormat: 'iso',
        timeFormat24h: false,
        moneySymbolPosition: 'after',
        moneyDecimals: 3,
      );

      FormatPrefs.resetToDefaults();

      expect(FormatPrefs.weekStart, DateTime.monday);
      expect(FormatPrefs.dateFormat, 'dayFirst');
      expect(FormatPrefs.timeFormat24h, isTrue);
      expect(FormatPrefs.moneySymbolPosition, 'before');
      expect(FormatPrefs.moneyDecimals, 2);
    });
  });
}
