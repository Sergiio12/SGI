// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../../models/finance_transaction.dart';
import '../../../../models/monthly_budget.dart';
import '../value_objects/money.dart';
import 'finance_metrics.dart';

enum BudgetLimitStatus { withinLimit, overLimit }

class BudgetLimitEvaluation {
  final String categoryId;
  final String categoryName;
  final Money actual;
  final Money limit;

  const BudgetLimitEvaluation({
    required this.categoryId,
    required this.categoryName,
    required this.actual,
    required this.limit,
  });

  bool get isOverLimit => actual.exceeds(limit);
  Money get remaining => limit - actual;
  Money get excess => actual - limit;

  /// Percentage of the limit consumed, or null when no positive limit exists.
  double? get consumedRatio =>
      limit.cents > 0 ? actual.cents / limit.cents : null;

  BudgetLimitStatus get status =>
      isOverLimit ? BudgetLimitStatus.overLimit : BudgetLimitStatus.withinLimit;

  int get consumedPercent =>
      limit.cents > 0 ? (actual.cents / limit.cents * 100).round() : 0;
}

class BudgetEvaluation {
  final int year;
  final int month;
  final Money plannedIncome;
  final Money plannedExpenses;
  final Money actualIncome;
  final Money actualExpenses;
  final List<BudgetLimitEvaluation> limits;

  const BudgetEvaluation({
    required this.year,
    required this.month,
    required this.plannedIncome,
    required this.plannedExpenses,
    required this.actualIncome,
    required this.actualExpenses,
    required this.limits,
  });

  bool get hasBudget =>
      plannedIncome.isPositive ||
      plannedExpenses.isPositive ||
      limits.isNotEmpty;

  bool get isOverPlannedExpenses =>
      plannedExpenses.isPositive && actualExpenses.exceeds(plannedExpenses);

  Money get plannedExpenseRemaining => plannedExpenses - actualExpenses;
  Money get plannedExpenseExcess => actualExpenses - plannedExpenses;

  int? get plannedExpensesPercent => plannedExpenses.isPositive
      ? (actualExpenses.cents / plannedExpenses.cents * 100).round()
      : null;

  int get overLimitCount => limits.where((limit) => limit.isOverLimit).length;

  List<BudgetLimitEvaluation> get limitsByConsumption =>
      [...limits]..sort((a, b) => b.actual.cents.compareTo(a.actual.cents));

  List<BudgetLimitEvaluation> get limitsByExcess =>
      [...limits]..sort((a, b) => b.excess.cents.compareTo(a.excess.cents));
}

class BudgetEvaluator {
  const BudgetEvaluator._();

  static BudgetEvaluation evaluate({
    required int year,
    required int month,
    required MonthlyBudget? budget,
    required Iterable<FinanceTransaction> transactions,
    required Map<String, double> spendingByCategoryId,
    required Map<String, double> spendingByCategoryName,
    required Map<String, String> categoryNamesById,
  }) {
    final inMonth = transactions.where(
      (t) => t.date.year == year && t.date.month == month,
    );
    final totals = FinanceMetrics.totals(inMonth);
    final limits = <BudgetLimitEvaluation>[];
    final budgetLimits = budget?.categoryLimitsById ?? const <String, double>{};
    for (final entry in budgetLimits.entries) {
      final id = entry.key;
      final name = categoryNamesById[id] ?? id;
      final actual = spendingByCategoryId[id] ?? 0;
      limits.add(
        BudgetLimitEvaluation(
          categoryId: id,
          categoryName: name,
          actual: Money.fromAmount(actual),
          limit: Money.fromAmount(entry.value),
        ),
      );
    }
    // Legacy limits without a resolved categoryId stay visible and are flagged
    // by the migration audit instead of being silently discarded.
    final legacyLimits = budget?.categoryLimits ?? const <String, double>{};
    for (final entry in legacyLimits.entries) {
      final alreadyResolved = budgetLimits.keys.any(
        (id) => categoryNamesById[id] == entry.key,
      );
      if (alreadyResolved) continue;
      final actual = spendingByCategoryName[entry.key] ?? 0;
      limits.add(
        BudgetLimitEvaluation(
          categoryId: '',
          categoryName: entry.key,
          actual: Money.fromAmount(actual),
          limit: Money.fromAmount(entry.value),
        ),
      );
    }
    return BudgetEvaluation(
      year: year,
      month: month,
      plannedIncome: Money.fromAmount(budget?.plannedIncome ?? 0),
      plannedExpenses: Money.fromAmount(budget?.plannedExpenses ?? 0),
      actualIncome: totals.income,
      actualExpenses: totals.expenses,
      limits: limits,
    );
  }
}
