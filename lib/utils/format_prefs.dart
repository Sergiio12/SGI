// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:intl/intl.dart';

class FormatPrefs {
  const FormatPrefs._();

  static const int defaultWeekStart = DateTime.monday;
  static const String defaultDateFormat = 'dayFirst';
  static const bool defaultTimeFormat24h = true;
  static const String defaultMoneySymbolPosition = 'before';
  static const int defaultMoneyDecimals = 2;

  static const List<String> dateFormatIds = ['dayFirst', 'monthFirst', 'iso'];

  static const List<String> moneySymbolPositions = ['before', 'after'];

  static const Map<String, String> _datePatterns = {
    'dayFirst': 'dd/MM/yyyy',
    'monthFirst': 'MM/dd/yyyy',
    'iso': 'yyyy-MM-dd',
  };

  static int weekStart = defaultWeekStart;
  static String dateFormat = defaultDateFormat;
  static bool timeFormat24h = defaultTimeFormat24h;
  static String moneySymbolPosition = defaultMoneySymbolPosition;
  static int moneyDecimals = defaultMoneyDecimals;

  /// Parses a user-entered money amount and rounds it to cents.
  ///
  /// Returns null for empty, non-numeric, NaN and infinite input. A value like
  /// `10.999` becomes `11.0`; the stored amount must be a real finite number,
  /// not whatever the platform's `double.tryParse` accepted.
  ///
  /// shortcut: grouping separators are not understood ("1,000" reads as 1.0).
  /// The amount fields never group, so only pasted text can hit this; parse
  /// with the active locale if grouped input ever becomes possible.
  static double? parseMoney(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final normalized = text.replaceAll(',', '.');
    // shortcut: the comma is always the decimal mark, so "10,999" means
    // 10.999 and a thousands separator is not accepted. Upgrade to a
    // locale-aware parser if English-style grouping must be supported.
    // Two separators can only be grouping + decimal ("1.234,56"): ambiguous.
    if ('.'.allMatches(normalized).length > 1) return null;
    final value = double.tryParse(normalized);
    if (value == null || !value.isFinite) return null;
    final scaled = value * 100;
    // 1e308 is finite but its cents overflow to Infinity.
    if (!scaled.isFinite) return null;
    return scaled.roundToDouble() / 100;
  }

  /// Parses a user-entered finite number. Returns null for empty, non-numeric,
  /// NaN and infinite input: `jsonEncode` cannot store a non-finite double, so
  /// accepting one would break the save of the whole collection.
  static double? parseFiniteDouble(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null || !value.isFinite) return null;
    return value;
  }

  static String get timePattern => timeFormat24h ? 'HH:mm' : 'h:mm a';

  static String get datePattern => _datePatterns[dateFormat]!;

  // `DateFormat` parses its pattern on construction; these lists rebuild once
  // per row, so the formatters are kept by pattern and locale. The locale is
  // part of the key because `Intl.defaultLocale` changes with the app language
  // and a cached formatter would otherwise keep the old month names/AM-PM.
  static final Map<String, DateFormat> _formatters = {};

  static DateFormat _formatter(String pattern) => _formatters.putIfAbsent(
    '$pattern|${Intl.defaultLocale ?? ''}',
    () => DateFormat(pattern),
  );

  /// Numeric date in the configured order (`dd/MM/yyyy`, `MM/dd/yyyy` or
  /// `yyyy-MM-dd`). Use this instead of composing `day/month/year` by hand,
  /// which quietly ignores the preference.
  static String formatDate(DateTime value) =>
      _formatter(datePattern).format(value);

  /// Time of day in the configured pattern (`HH:mm` or `h:mm a`).
  static String formatTime(DateTime value) =>
      _formatter(timePattern).format(value);

  /// [formatDate] and [formatTime] joined, in the configured patterns.
  static String formatDateTime(DateTime value) =>
      '${formatDate(value)} ${formatTime(value)}';

  /// Long date with month names ordered by the date format preference.
  /// [padded] zero-pads the day when it comes first.
  static String longDate({bool padded = true}) {
    final day = padded ? 'dd' : 'd';
    return switch (dateFormat) {
      'monthFirst' => 'MMM $day yyyy',
      'iso' => 'yyyy-MM-dd',
      _ => '$day MMM yyyy',
    };
  }

  /// [longDate] combined with the configured time pattern.
  static String longDateTime({bool padded = true}) {
    final date = longDate(padded: padded);
    return dateFormat == 'iso' ? '$date $timePattern' : '$date, $timePattern';
  }

  /// Blank cells before [firstOfMonth] when a grid week starts on [weekStart].
  static int leadingBlanks(DateTime firstOfMonth, int weekStart) =>
      (firstOfMonth.weekday - weekStart + 7) % 7;

  /// Weekday (1 = Monday … 7 = Sunday) shown in grid column [column].
  static int weekdayForColumn(int column, int weekStart) =>
      (weekStart - 1 + column) % 7 + 1;

  /// Number formatters kept by pattern and locale. `formatMoney` runs once per
  /// row in the finance lists, and building a `NumberFormat` parses the pattern
  /// every time. The locale is part of the key: it is read explicitly instead
  /// of relying on `Intl.defaultLocale` at construction time, so a language
  /// change cannot keep the previous decimal separator.
  static final Map<String, NumberFormat> _moneyFormatters = {};

  /// The number without the symbol, with the decimal separator and localized
  /// grouping of the app language (es: 1.234,56; en: 1,234.56).
  static String _amountText(num amount, int decimals) {
    if (!amount.isFinite) return amount.toString();
    final pattern = decimals <= 0 ? '#,##0' : '#,##0.${'0' * decimals}';
    final locale = Intl.defaultLocale ?? 'en_US';
    final formatter = _moneyFormatters.putIfAbsent(
      '$pattern|$locale',
      () => NumberFormat(pattern, locale),
    );
    return formatter.format(amount);
  }

  /// Formats [amount] with the configured decimals and symbol position.
  static String formatMoney(num amount, {required String symbol}) =>
      _money(_amountText(amount, moneyDecimals), symbol);

  /// [formatMoney] with no cents, for totals in charts, chips and progress
  /// bars where the exact decimals do not fit but the symbol still has to sit
  /// where the user asked for it.
  static String formatMoneyWhole(num amount, {required String symbol}) =>
      _money(_amountText(amount, 0), symbol);

  /// Short money for chart axes: `1234` becomes `€1.2k` and `1200000` becomes
  /// `€1.2M`. Keeps the configured symbol position and decimal separator, so
  /// it still matches the rest of the finance screen.
  static String formatMoneyCompact(num amount, {required String symbol}) {
    if (!amount.isFinite) return _money(amount.toString(), symbol);
    final abs = amount.abs();
    var divisor = 1.0;
    var suffix = '';
    if (abs >= 1000000000 || (abs >= 1000000 && abs / 1000000 >= 999.5)) {
      divisor = 1000000000;
      suffix = 'B';
    } else if (abs >= 1000000 || (abs >= 1000 && abs / 1000 >= 999.5)) {
      divisor = 1000000;
      suffix = 'M';
    } else if (abs >= 1000) {
      divisor = 1000;
      suffix = 'k';
    }
    final scaled = amount / divisor;
    final roundedTenth = (scaled * 10).roundToDouble() / 10;
    final decimals =
        scaled.abs() < 10 && roundedTenth != roundedTenth.roundToDouble()
        ? 1
        : 0;
    return _money('${_amountText(scaled, decimals)}$suffix', symbol);
  }

  /// A plain count or measurement: whole values print without a trailing
  /// ".0" ("3", not "3.0") and the rest keep one decimal. Goal progress and
  /// task hours are stored as doubles but read as counts, and the same text
  /// is shown on cards, detail screens and exports.
  static String formatNumber(num value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(1);
  }

  static String _money(String value, String symbol) =>
      moneySymbolPosition == 'after' ? '$value$symbol' : '$symbol$value';

  static void update({
    int? weekStart,
    String? dateFormat,
    bool? timeFormat24h,
    String? moneySymbolPosition,
    int? moneyDecimals,
  }) {
    if (weekStart != null && weekStart >= 1 && weekStart <= 7) {
      FormatPrefs.weekStart = weekStart;
    }
    if (dateFormat != null && _datePatterns.containsKey(dateFormat)) {
      FormatPrefs.dateFormat = dateFormat;
    }
    if (timeFormat24h != null) {
      FormatPrefs.timeFormat24h = timeFormat24h;
    }
    if (moneySymbolPosition != null &&
        moneySymbolPositions.contains(moneySymbolPosition)) {
      FormatPrefs.moneySymbolPosition = moneySymbolPosition;
    }
    if (moneyDecimals != null && moneyDecimals >= 0 && moneyDecimals <= 4) {
      FormatPrefs.moneyDecimals = moneyDecimals;
    }
  }

  static void resetToDefaults() {
    weekStart = defaultWeekStart;
    dateFormat = defaultDateFormat;
    timeFormat24h = defaultTimeFormat24h;
    moneySymbolPosition = defaultMoneySymbolPosition;
    moneyDecimals = defaultMoneyDecimals;
  }
}
