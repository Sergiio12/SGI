// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Money stored as integer cents so comparisons and arithmetic at trust
/// boundaries never depend on binary floating-point noise.
class Money {
  final int cents;

  const Money.cents(this.cents);

  factory Money.fromAmount(num value) => Money.cents(centsFrom(value));

  /// Normalizes a stored amount to cents. Non-finite values become zero.
  static double roundToCents(num value) {
    if (!value.isFinite) return 0;
    final scaled = value * 100;
    if (!scaled.isFinite) return 0;
    return scaled.round() / 100;
  }

  static int centsFrom(num value) {
    if (!value.isFinite) return 0;
    final scaled = value * 100;
    if (!scaled.isFinite) return 0;
    return scaled.round();
  }

  double get amount => cents / 100;

  Money operator +(Money other) => Money.cents(cents + other.cents);
  Money operator -(Money other) => Money.cents(cents - other.cents);
  Money operator -() => Money.cents(-cents);

  bool get isZero => cents == 0;
  bool get isNegative => cents < 0;
  bool get isPositive => cents > 0;

  /// Exact comparison in cents: 0.10 + 0.10 + 0.10 never exceeds 0.30.
  bool exceeds(Money limit) => cents > limit.cents;

  @override
  bool operator ==(Object other) => other is Money && other.cents == cents;

  @override
  int get hashCode => cents.hashCode;

  @override
  String toString() => 'Money.cents($cents)';
}
