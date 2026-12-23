// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../../models/finance_transaction.dart';
import '../value_objects/money.dart';

class FinanceTotals {
  final Money income;
  final Money expenses;

  const FinanceTotals({required this.income, required this.expenses});

  Money get balance => income - expenses;

  /// Null when there is no income to compare against. Callers must show a
  /// neutral state instead of inventing a 0 % savings rate.
  double? get savingsRate {
    if (income.cents <= 0) return null;
    final rate = balance.cents / income.cents;
    return rate.clamp(-1.0, 1.0).toDouble();
  }

  double get incomeAmount => income.amount;
  double get expensesAmount => expenses.amount;
  double get balanceAmount => balance.amount;
}

class FinanceMetrics {
  const FinanceMetrics._();

  static FinanceTotals totals(Iterable<FinanceTransaction> transactions) {
    var income = 0;
    var expenses = 0;
    for (final transaction in transactions) {
      final cents = Money.centsFrom(transaction.amount);
      if (transaction.type == TransactionType.income) {
        income += cents;
      } else {
        expenses += cents;
      }
    }
    return FinanceTotals(
      income: Money.cents(income),
      expenses: Money.cents(expenses),
    );
  }

  static double totalIncome(Iterable<FinanceTransaction> transactions) =>
      Money.roundToCents(
        transactions
                .where((t) => t.type == TransactionType.income)
                .fold<int>(0, (sum, t) => sum + Money.centsFrom(t.amount)) /
            100,
      );

  static double totalExpenses(Iterable<FinanceTransaction> transactions) =>
      Money.roundToCents(
        transactions
                .where((t) => t.type == TransactionType.expense)
                .fold<int>(0, (sum, t) => sum + Money.centsFrom(t.amount)) /
            100,
      );

  static double balance(Iterable<FinanceTransaction> transactions) =>
      Money.roundToCents(
        totalIncome(transactions) - totalExpenses(transactions),
      );

  /// Relative change against a previous value. Returns null when there is no
  /// valid baseline (including both values being zero).
  static double? changePercent(num current, num previous) {
    final previousCents = Money.centsFrom(previous);
    if (previousCents == 0) return null;
    final currentCents = Money.centsFrom(current);
    return (currentCents - previousCents) / previousCents.abs() * 100;
  }

  /// Positive percentage for a share, with enough precision that tiny
  /// holdings never collapse to 0 %. Returns null when total is not positive.
  static double? sharePercent(num part, num total) {
    final totalCents = Money.centsFrom(total);
    if (totalCents <= 0) return null;
    return Money.centsFrom(part) / totalCents * 100;
  }

  static Map<int, double> monthlyTotals(
    Iterable<FinanceTransaction> transactions,
    int year, {
    required TransactionType type,
  }) {
    final cents = <int, int>{for (var m = 1; m <= 12; m++) m: 0};
    for (final t in transactions) {
      if (t.date.year != year || t.type != type) continue;
      cents[t.date.month] =
          (cents[t.date.month] ?? 0) + Money.centsFrom(t.amount);
    }
    return {for (final e in cents.entries) e.key: e.value / 100};
  }

  static Map<int, double> monthlyBalance(
    Iterable<FinanceTransaction> transactions,
    int year,
  ) {
    final cents = <int, int>{for (var m = 1; m <= 12; m++) m: 0};
    for (final t in transactions) {
      if (t.date.year != year) continue;
      final delta = t.type == TransactionType.income
          ? Money.centsFrom(t.amount)
          : -Money.centsFrom(t.amount);
      cents[t.date.month] = (cents[t.date.month] ?? 0) + delta;
    }
    return {for (final e in cents.entries) e.key: e.value / 100};
  }

  static Map<String, double> sumByCategory(
    Iterable<FinanceTransaction> transactions, {
    required TransactionType type,
    String Function(FinanceTransaction transaction)? keyOf,
  }) {
    final cents = <String, int>{};
    for (final t in transactions) {
      if (t.type != type) continue;
      final key = keyOf?.call(t) ?? t.category;
      cents[key] = (cents[key] ?? 0) + Money.centsFrom(t.amount);
    }
    return {for (final e in cents.entries) e.key: e.value / 100};
  }
}

/// Formats a percentage share without collapsing small positive shares to 0 %.
String formatSharePercent(double? percent) {
  if (percent == null) return '—';
  if (percent <= 0) return '0%';
  if (percent < 1) return '<1%';
  if (percent < 10) return '${percent.toStringAsFixed(1)}%';
  return '${percent.round()}%';
}
