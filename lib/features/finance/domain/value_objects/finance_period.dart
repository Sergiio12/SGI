// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

enum FinancePeriodKind { day, month, year }

/// A local calendar period with inclusive start and exclusive end.
class FinancePeriod {
  final FinancePeriodKind kind;
  final int year;
  final int month;
  final int day;

  const FinancePeriod._(this.kind, this.year, this.month, this.day);

  factory FinancePeriod.day(DateTime date) =>
      FinancePeriod._(FinancePeriodKind.day, date.year, date.month, date.day);

  factory FinancePeriod.month(int year, int month) {
    final normalized = DateTime(year, month);
    return FinancePeriod._(
      FinancePeriodKind.month,
      normalized.year,
      normalized.month,
      1,
    );
  }

  factory FinancePeriod.year(int year) =>
      FinancePeriod._(FinancePeriodKind.year, year, 1, 1);

  factory FinancePeriod.forKind(
    FinancePeriodKind kind, {
    required int year,
    int month = 1,
    int day = 1,
  }) => switch (kind) {
    FinancePeriodKind.day => FinancePeriod.day(DateTime(year, month, day)),
    FinancePeriodKind.month => FinancePeriod.month(year, month),
    FinancePeriodKind.year => FinancePeriod.year(year),
  };

  DateTime get start => switch (kind) {
    FinancePeriodKind.day => DateTime(year, month, day),
    FinancePeriodKind.month => DateTime(year, month),
    FinancePeriodKind.year => DateTime(year),
  };

  /// Exclusive upper bound.
  DateTime get end => switch (kind) {
    FinancePeriodKind.day => DateTime(year, month, day + 1),
    FinancePeriodKind.month => DateTime(year, month + 1),
    FinancePeriodKind.year => DateTime(year + 1),
  };

  DateTime get anchor => start;

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);

  FinancePeriod previous() => switch (kind) {
    FinancePeriodKind.day => FinancePeriod.day(DateTime(year, month, day - 1)),
    FinancePeriodKind.month => FinancePeriod.month(year, month - 1),
    FinancePeriodKind.year => FinancePeriod.year(year - 1),
  };

  FinancePeriod next() => switch (kind) {
    FinancePeriodKind.day => FinancePeriod.day(DateTime(year, month, day + 1)),
    FinancePeriodKind.month => FinancePeriod.month(year, month + 1),
    FinancePeriodKind.year => FinancePeriod.year(year + 1),
  };

  Iterable<T> whereInPeriod<T>(
    Iterable<T> items,
    DateTime Function(T item) dateOf,
  ) => items.where((item) => contains(dateOf(item)));

  @override
  bool operator ==(Object other) =>
      other is FinancePeriod &&
      other.kind == kind &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(kind, year, month, day);

  @override
  String toString() => 'FinancePeriod($kind, $year-$month-$day)';
}
