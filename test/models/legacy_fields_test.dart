// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';

/// `FinanceCategoryModel.isDefault` was removed because no branch consulted
/// it; documents written before the removal still carry the key, and ignoring
/// it is what keeps them loading.
///
/// `MonthlyBudget.categoryLimits` travelled the same road and came back when
/// the budget dialog started setting and showing per-category limits. Old
/// documents already had the key, so the round trip has to preserve it and
/// tolerate values that were stored by a different version.
void main() {
  Map<String, dynamic> budgetJson() => {
        'id': 'b1',
        'year': 2026,
        'month': 3,
        'plannedIncome': 2000.0,
        'plannedExpenses': 1500.0,
        'categoryLimits': {'Comida': 300.0, 'Transporte': 120.0},
        'tags': ['casa'],
        'createdAt': '2026-03-01T00:00:00.000',
        'updatedAt': '2026-03-02T00:00:00.000',
      };

  Map<String, dynamic> categoryJson() => {
        'id': 'cat_expense_food',
        'name': 'Comida',
        'type': 'expense',
        'colorValue': 0xFFEF4444,
        'icon': 'restaurant',
        'isDefault': true,
        'tags': <String>[],
        'createdAt': '2024-01-01T00:00:00.000',
        'updatedAt': '2024-01-01T00:00:00.000',
      };

  test('an old budget loads its category limits', () {
    final budget = MonthlyBudget.fromJson(budgetJson());

    expect(budget.id, 'b1');
    expect(budget.plannedIncome, 2000);
    expect(budget.plannedExpenses, 1500);
    expect(budget.categoryLimits, {'Comida': 300.0, 'Transporte': 120.0});
    expect(budget.tags, ['casa']);
    expect(budget.createdAt, DateTime.parse('2026-03-01T00:00:00.000'));
  });

  test('a budget writes the category limits back', () {
    final json = MonthlyBudget.fromJson(budgetJson()).toJson();

    expect(json['categoryLimits'], {'Comida': 300.0, 'Transporte': 120.0});
    expect(json['plannedIncome'], 2000);
  });

  test('invalid category limits are skipped instead of breaking the budget',
      () {
    final json = budgetJson()
      ..['categoryLimits'] = {
        'Comida': 300,
        'Rota': 'no es un número',
        'Cero': 0,
        'Negativa': -5,
      };

    final budget = MonthlyBudget.fromJson(json);

    expect(budget.categoryLimits, {'Comida': 300.0});
  });

  test('copyWith can replace and clear the category limits', () {
    final budget = MonthlyBudget.fromJson(budgetJson());

    expect(
      budget.copyWith(categoryLimits: {'Ocio': 80}).categoryLimits,
      {'Ocio': 80},
    );
    expect(budget.copyWith(categoryLimits: {}).categoryLimits, isEmpty);
  });

  test('a category written before the removal still loads', () {
    final category = FinanceCategoryModel.fromJson(categoryJson());

    expect(category.name, 'Comida');
    expect(category.type, TransactionType.expense);
    expect(category.icon, 'restaurant');
    expect(category.colorValue, 0xFFEF4444);
  });

  test('a category no longer writes the removed key', () {
    final json = FinanceCategoryModel.fromJson(categoryJson()).toJson();

    expect(json.containsKey('isDefault'), isFalse);
    expect(json['name'], 'Comida');
  });

  test('the seeded categories still load as documents', () {
    // defaults() lost its `isDefault: true` lines; what matters is that each
    // seed is a complete category that survives its own round trip.
    final seeds = FinanceCategoryModel.defaults();
    expect(seeds, isNotEmpty);
    for (final seed in seeds) {
      final restored = FinanceCategoryModel.fromJson(seed.toJson());
      expect(restored.id, seed.id);
      expect(restored.name, seed.name);
      expect(restored.type, seed.type);
      expect(restored.icon, seed.icon);
    }
  });
}
