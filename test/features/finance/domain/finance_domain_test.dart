// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/features/finance/domain/calculators/budget_evaluator.dart';
import 'package:second_brain/features/finance/domain/calculators/finance_metrics.dart';
import 'package:second_brain/features/finance/domain/calculators/patrimony_calculator.dart';
import 'package:second_brain/features/finance/domain/policies/transaction_query.dart';
import 'package:second_brain/features/finance/domain/value_objects/finance_period.dart';
import 'package:second_brain/features/finance/domain/value_objects/money.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/models/patrimony_snapshot.dart';

FinanceTransaction tx({
  required String id,
  required double amount,
  required TransactionType type,
  required DateTime date,
  String category = 'Comida',
  String? categoryId,
  String description = '',
  String notes = '',
  List<String> tags = const [],
  bool favorite = false,
}) => FinanceTransaction(
  id: id,
  amount: amount,
  type: type,
  category: category,
  categoryId: categoryId,
  description: description,
  notes: notes,
  tags: tags,
  isFavorite: favorite,
  date: date,
  createdAt: date,
  updatedAt: date,
);

void main() {
  group('Money', () {
    test('rounds and compares in exact cents', () {
      expect(Money.roundToCents(10.999), 11.0);
      expect(
        Money.centsFrom(0.10) + Money.centsFrom(0.10) + Money.centsFrom(0.10),
        30,
      );
      expect(const Money.cents(30).exceeds(const Money.cents(30)), isFalse);
      expect(const Money.cents(31).exceeds(const Money.cents(30)), isTrue);
      expect(Money.roundToCents(double.nan), 0);
    });
  });

  group('FinancePeriod', () {
    test('uses inclusive start and exclusive end and previous/next', () {
      final month = FinancePeriod.month(2026, 12);
      expect(month.start, DateTime(2026, 12));
      expect(month.end, DateTime(2027, 1));
      expect(month.contains(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(month.contains(januaryFirst2027), isFalse);
      expect(month.previous(), FinancePeriod.month(2026, 11));
      expect(month.next(), FinancePeriod.month(2027, 1));

      final day = FinancePeriod.day(DateTime(2026, 3, 1));
      expect(day.previous().start, DateTime(2026, 2, 28));
      expect(day.contains(DateTime(2026, 3, 1, 12)), isTrue);
    });
  });

  group('FinanceMetrics', () {
    test(
      'savings rate is null without income and compares balances in cents',
      () {
        final empty = FinanceMetrics.totals(const []);
        expect(empty.savingsRate, isNull);
        expect(empty.balanceAmount, 0);

        final totals = FinanceMetrics.totals([
          tx(
            id: '1',
            amount: 100,
            type: TransactionType.income,
            date: DateTime(2026),
          ),
          tx(
            id: '2',
            amount: 40,
            type: TransactionType.expense,
            date: DateTime(2026, 2),
          ),
        ]);
        expect(totals.savingsRate, closeTo(0.6, 1e-9));
        expect(totals.balanceAmount, 60);
      },
    );

    test('change percent is null without baseline', () {
      expect(FinanceMetrics.changePercent(100, 0), isNull);
      expect(FinanceMetrics.changePercent(50, 100), closeTo(-50, 1e-9));
      expect(FinanceMetrics.changePercent(150, 100), closeTo(50, 1e-9));
    });

    test('small shares are not rounded down to zero percent', () {
      expect(
        formatSharePercent(FinanceMetrics.sharePercent(3.50, 234350)),
        '<1%',
      );
      expect(formatSharePercent(FinanceMetrics.sharePercent(50, 100)), '50%');
      expect(formatSharePercent(FinanceMetrics.sharePercent(1, 100)), '1.0%');
    });
  });

  group('TransactionQuery', () {
    final items = [
      tx(
        id: 'coffee',
        amount: 184.35,
        type: TransactionType.expense,
        date: DateTime(2026, 10, 5),
        description: 'Supermercado',
        category: 'Comida',
        categoryId: 'cat_expense_food',
        tags: const ['semanal'],
        favorite: true,
      ),
      tx(
        id: 'salary',
        amount: 1500,
        type: TransactionType.income,
        date: DateTime(2026, 10, 25),
        description: 'Nomina',
        category: 'Salario',
        categoryId: 'cat_income_salary',
      ),
    ];

    test('finds amounts with comma or dot and searches tags', () {
      expect(
        TransactionQuery(searchQuery: '184,35').apply(items).single.id,
        'coffee',
      );
      expect(
        TransactionQuery(searchQuery: '184.35').apply(items).single.id,
        'coffee',
      );
      expect(
        TransactionQuery(searchQuery: 'semanal').apply(items).single.id,
        'coffee',
      );
      expect(
        TransactionQuery(searchQuery: 'Nomina').apply(items).single.id,
        'salary',
      );
    });

    test(
      'filters by categoryId and keeps transactions with stale name snapshots',
      () {
        expect(
          TransactionQuery(
            categoryIdFilters: const {'cat_expense_food'},
          ).apply(items).map((t) => t.id),
          ['coffee'],
        );
        final stale = FinanceTransaction(
          id: 'stale',
          amount: 5,
          type: TransactionType.expense,
          category: 'Old food name',
          categoryId: 'cat_expense_food',
          date: DateTime(2026, 10, 20),
          createdAt: DateTime(2026, 10, 20),
          updatedAt: DateTime(2026, 10, 20),
        );
        expect(
          TransactionQuery(
            categoryFilters: const {'Comida'},
            categoryIdFilters: const {'cat_expense_food'},
          ).apply([stale]).map((t) => t.id),
          ['stale'],
        );
        expect(
          TransactionQuery(
            startDate: DateTime(2026, 10, 10),
            endDate: DateTime(2026, 10, 1),
          ).apply(items),
          isEmpty,
        );
        expect(
          TransactionQuery.isValidDateRange(
            DateTime(2026, 10, 10),
            DateTime(2026, 10, 1),
          ),
          isFalse,
        );
      },
    );
  });

  group('BudgetEvaluator', () {
    test('handles partial budgets, exact limits and over-limit spend', () {
      final categories = [
        FinanceCategoryModel(
          id: 'food',
          name: 'Comida',
          type: TransactionType.expense,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
        FinanceCategoryModel(
          id: 'rent',
          name: 'Vivienda',
          type: TransactionType.expense,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ];
      final budget = MonthlyBudget(
        id: 'b',
        year: 2026,
        month: 10,
        plannedExpenses: 100,
        categoryLimitsById: const {'food': 30},
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final transactions = [
        tx(
          id: 'a',
          amount: 0.10,
          type: TransactionType.expense,
          date: DateTime(2026, 10, 1),
          categoryId: 'food',
        ),
        tx(
          id: 'b',
          amount: 0.10,
          type: TransactionType.expense,
          date: DateTime(2026, 10, 2),
          categoryId: 'food',
        ),
        tx(
          id: 'c',
          amount: 0.10,
          type: TransactionType.expense,
          date: DateTime(2026, 10, 3),
          categoryId: 'food',
        ),
        tx(
          id: 'd',
          amount: 50,
          type: TransactionType.expense,
          date: DateTime(2026, 10, 4),
          categoryId: 'rent',
        ),
      ];
      final ev = BudgetEvaluator.evaluate(
        year: 2026,
        month: 10,
        budget: budget,
        transactions: transactions,
        spendingByCategoryId: const {'food': 0.30, 'rent': 50},
        spendingByCategoryName: const {'Comida': 0.30, 'Vivienda': 50},
        categoryNamesById: {for (final c in categories) c.id: c.name},
      );
      expect(ev.hasBudget, isTrue);
      expect(ev.plannedIncome.isZero, isTrue);
      expect(ev.actualExpenses.amount, 50.30);
      final food = ev.limits.single;
      expect(food.isOverLimit, isFalse);
      expect(food.remaining.amount, 29.70);
      expect(ev.overLimitCount, 0);

      final over = MonthlyBudget(
        id: 'b2',
        year: 2026,
        month: 10,
        categoryLimitsById: const {'food': 0.30},
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final evaluatedOver = BudgetEvaluator.evaluate(
        year: 2026,
        month: 10,
        budget: over,
        transactions: transactions,
        spendingByCategoryId: const {'food': 0.31},
        spendingByCategoryName: const {'Comida': 0.31},
        categoryNamesById: const {'food': 'Comida'},
      );
      expect(evaluatedOver.limits.single.isOverLimit, isTrue);
      expect(evaluatedOver.overLimitCount, 1);
    });
  });

  group('PatrimonyCalculator', () {
    test('adds only flows strictly after valuation and before now', () {
      final valuation = DateTime(2026, 6, 1);
      final now = DateTime(2026, 6, 30);
      final assets = [
        FinanceAsset(
          id: 'a',
          name: 'Cuenta',
          kind: AssetKind.bank,
          amount: 1500,
          createdAt: valuation,
          updatedAt: valuation,
        ),
      ];
      final transactions = [
        tx(
          id: 'old',
          amount: 999,
          type: TransactionType.income,
          date: DateTime(2026, 5, 1),
        ),
        tx(
          id: 'in',
          amount: 500,
          type: TransactionType.income,
          date: DateTime(2026, 6, 15),
        ),
        tx(
          id: 'out',
          amount: 200,
          type: TransactionType.expense,
          date: DateTime(2026, 6, 16),
        ),
        tx(
          id: 'future',
          amount: 1000,
          type: TransactionType.income,
          date: DateTime(2026, 7, 1),
        ),
      ];
      final snapshot = PatrimonySnapshot(
        id: 'p',
        valuedAt: valuation,
        createdAt: valuation,
        updatedAt: valuation,
      );
      expect(
        PatrimonyCalculator.currentTotal(
          assets: assets,
          transactions: transactions,
          snapshot: snapshot,
          now: now,
        ),
        1800,
      );
      final history = PatrimonyCalculator.history(
        assets: assets,
        transactions: transactions,
        snapshot: snapshot,
        now: now,
        months: 3,
      );
      expect(history, hasLength(3));
      expect(history.first.total, 1500 - 999);
      expect(history.last.total, 1500 + 300);
    });
  });
}

final januaryFirst2027 = DateTime(2027, 1, 1);
