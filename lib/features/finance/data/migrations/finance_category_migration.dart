// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../../models/finance_category_model.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../models/monthly_budget.dart';
import '../../../../models/recurring_transaction.dart';

enum CategoryReferenceKind { transaction, recurring, budgetLimit }

enum CategoryReferenceProblem { missing, ambiguous }

class UnresolvedCategoryReference {
  final CategoryReferenceKind kind;
  final String entityId;
  final String categoryName;
  final CategoryReferenceProblem problem;
  final TransactionType type;

  const UnresolvedCategoryReference({
    required this.kind,
    required this.entityId,
    required this.categoryName,
    required this.problem,
    required this.type,
  });

  String get key => '${kind.name}|$entityId|$categoryName';
}

class CategoryMigrationResult {
  final List<FinanceTransaction> transactions;
  final List<RecurringTransaction> recurring;
  final List<MonthlyBudget> budgets;
  final List<UnresolvedCategoryReference> issues;
  final bool changed;

  const CategoryMigrationResult({
    required this.transactions,
    required this.recurring,
    required this.budgets,
    required this.issues,
    required this.changed,
  });
}

/// Version 2 identity migration: adds stable categoryId references while
/// keeping name snapshots and legacy limit maps readable. Idempotent: a second
/// run on already-migrated data returns the same lists with changed == false.
class FinanceCategoryMigration {
  const FinanceCategoryMigration._();

  static CategoryMigrationResult migrate({
    required List<FinanceCategoryModel> categories,
    required List<FinanceTransaction> transactions,
    required List<RecurringTransaction> recurring,
    required List<MonthlyBudget> budgets,
  }) {
    final byId = {for (final category in categories) category.id: category};
    final byName = <String, List<FinanceCategoryModel>>{};
    for (final category in categories) {
      byName.putIfAbsent(category.name, () => []).add(category);
    }
    final issues = <UnresolvedCategoryReference>[];
    var changed = false;

    final migratedTransactions = <FinanceTransaction>[];
    for (final transaction in transactions) {
      if (transaction.categoryId != null) {
        if (byId.containsKey(transaction.categoryId)) {
          migratedTransactions.add(transaction);
        } else {
          issues.add(
            UnresolvedCategoryReference(
              kind: CategoryReferenceKind.transaction,
              entityId: transaction.id,
              categoryName: transaction.category,
              problem: CategoryReferenceProblem.missing,
              type: transaction.type,
            ),
          );
          migratedTransactions.add(transaction);
        }
        continue;
      }
      final matches =
          byName[transaction.category] ?? const <FinanceCategoryModel>[];
      if (matches.length == 1) {
        migratedTransactions.add(
          transaction.copyWith(
            categoryId: matches.single.id,
            category: matches.single.name,
          ),
        );
        changed = true;
      } else {
        issues.add(
          UnresolvedCategoryReference(
            kind: CategoryReferenceKind.transaction,
            entityId: transaction.id,
            categoryName: transaction.category,
            problem: matches.isEmpty
                ? CategoryReferenceProblem.missing
                : CategoryReferenceProblem.ambiguous,
            type: transaction.type,
          ),
        );
        migratedTransactions.add(transaction);
      }
    }

    final migratedRecurring = <RecurringTransaction>[];
    for (final rule in recurring) {
      if (rule.categoryId != null) {
        if (byId.containsKey(rule.categoryId)) {
          migratedRecurring.add(rule);
        } else {
          issues.add(
            UnresolvedCategoryReference(
              kind: CategoryReferenceKind.recurring,
              entityId: rule.id,
              categoryName: rule.category,
              problem: CategoryReferenceProblem.missing,
              type: rule.type,
            ),
          );
          migratedRecurring.add(rule);
        }
        continue;
      }
      final matches = byName[rule.category] ?? const <FinanceCategoryModel>[];
      if (matches.length == 1) {
        migratedRecurring.add(
          rule.copyWith(
            categoryId: matches.single.id,
            category: matches.single.name,
          ),
        );
        changed = true;
      } else {
        issues.add(
          UnresolvedCategoryReference(
            kind: CategoryReferenceKind.recurring,
            entityId: rule.id,
            categoryName: rule.category,
            problem: matches.isEmpty
                ? CategoryReferenceProblem.missing
                : CategoryReferenceProblem.ambiguous,
            type: rule.type,
          ),
        );
        migratedRecurring.add(rule);
      }
    }

    final migratedBudgets = <MonthlyBudget>[];
    for (final budget in budgets) {
      final limitsById = Map<String, double>.from(budget.categoryLimitsById);
      final legacy = budget.categoryLimits;
      var budgetChanged = false;
      for (final entry in legacy.entries) {
        final alreadyRepresented = limitsById.keys.any(
          (id) => byId[id]?.name == entry.key,
        );
        if (alreadyRepresented) continue;
        final matches = byName[entry.key] ?? const <FinanceCategoryModel>[];
        if (matches.length == 1) {
          limitsById[matches.single.id] = entry.value;
          budgetChanged = true;
        } else {
          issues.add(
            UnresolvedCategoryReference(
              kind: CategoryReferenceKind.budgetLimit,
              entityId: budget.id,
              categoryName: entry.key,
              problem: matches.isEmpty
                  ? CategoryReferenceProblem.missing
                  : CategoryReferenceProblem.ambiguous,
              type: TransactionType.expense,
            ),
          );
        }
      }
      if (budgetChanged) {
        migratedBudgets.add(budget.copyWith(categoryLimitsById: limitsById));
        changed = true;
      } else {
        migratedBudgets.add(budget);
      }
      // Invalid ids already present in the new map are reported, not dropped.
      for (final id in budget.categoryLimitsById.keys) {
        if (!byId.containsKey(id)) {
          issues.add(
            UnresolvedCategoryReference(
              kind: CategoryReferenceKind.budgetLimit,
              entityId: budget.id,
              categoryName: id,
              problem: CategoryReferenceProblem.missing,
              type: TransactionType.expense,
            ),
          );
        }
      }
    }

    return CategoryMigrationResult(
      transactions: migratedTransactions,
      recurring: migratedRecurring,
      budgets: migratedBudgets,
      issues: issues,
      changed: changed,
    );
  }

  /// Recomputes unresolved references from the current state. Returns the
  /// migration result without mutating the input lists.
  static CategoryMigrationResult audit({
    required List<FinanceCategoryModel> categories,
    required List<FinanceTransaction> transactions,
    required List<RecurringTransaction> recurring,
    required List<MonthlyBudget> budgets,
  }) => migrate(
    categories: categories,
    transactions: transactions,
    recurring: recurring,
    budgets: budgets,
  );
}
