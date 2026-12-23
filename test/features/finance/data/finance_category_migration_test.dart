// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/features/finance/data/migrations/finance_category_migration.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => Intl.defaultLocale = 'es');

  FinanceTransaction legacyTx(String id) => FinanceTransaction(
    id: id,
    amount: 10.50,
    type: TransactionType.expense,
    category: 'Comida',
    description: 'Cafe',
    notes: 'nota',
    tags: const ['tag1'],
    isFavorite: true,
    date: DateTime(2026, 10, 1),
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );

  test(
    'migrates transaction, recurring and budget limits to categoryId and is idempotent',
    () async {
      final storage = MockStorageService();
      final now = DateTime(2026, 10, 1);
      await storage.saveFinanceCategories(FinanceCategoryModel.defaults());
      await storage.saveFinanceTransactions([legacyTx('t1')]);
      await storage.saveRecurringTransactions([
        RecurringTransaction(
          id: 'r1',
          amount: 100,
          type: TransactionType.expense,
          category: 'Vivienda',
          description: 'Alquiler',
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2027, 11, 1),
          nextOccurrence: DateTime(2027, 11, 1),
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      await storage.saveMonthlyBudgets([
        MonthlyBudget(
          id: 'b1',
          year: 2026,
          month: 10,
          categoryLimits: const {'Comida': 300},
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      var backupCalls = 0;
      final provider = FinanceProvider(
        storage: storage,
        beforeCategoryMigration: () async {
          backupCalls++;
          // First write must not have happened yet.
          expect(storage.savedFinanceTransactions.single.categoryId, isNull);
        },
      );
      await provider.loadTransactions();
      await provider.flush();

      expect(backupCalls, 1);
      expect(provider.categoryIssues, isEmpty);
      final tx = provider.getTransactionById('t1')!;
      expect(tx.categoryId, 'cat_expense_food');
      expect(tx.category, 'Comida');
      expect(tx.amount, 10.50);
      expect(tx.tags, ['tag1']);
      expect(tx.isFavorite, isTrue);
      expect(
        provider.recurringTransactions.single.categoryId,
        'cat_expense_housing',
      );
      final budget = provider.getBudgetForMonth(2026, 10)!;
      expect(budget.categoryLimitsById['cat_expense_food'], 300);
      expect(budget.categoryLimits['Comida'], 300);

      // Persisted documents carry ids and snapshots.
      expect(
        storage.savedFinanceTransactions.single.categoryId,
        'cat_expense_food',
      );
      expect(
        storage.savedRecurringTransactions.single.categoryId,
        'cat_expense_housing',
      );
      expect(
        storage
            .savedMonthlyBudgets
            .single
            .categoryLimitsById['cat_expense_food'],
        300,
      );
      provider.dispose();

      // Second run sees migrated documents and does not create another backup.
      var secondBackup = 0;
      final reloaded = FinanceProvider(
        storage: storage,
        beforeCategoryMigration: () async => secondBackup++,
      );
      await reloaded.loadTransactions();
      expect(secondBackup, 0);
      expect(reloaded.getTransactionById('t1')!.categoryId, 'cat_expense_food');
      reloaded.dispose();
    },
  );

  test('ambiguous legacy names are kept and resolved explicitly', () async {
    final storage = MockStorageService();
    final now = DateTime(2026, 10, 1);
    await storage.saveFinanceCategories([
      ...FinanceCategoryModel.defaults(),
      FinanceCategoryModel(
        id: 'cat_expense_food_custom',
        name: 'Comida',
        type: TransactionType.expense,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    await storage.saveFinanceTransactions([legacyTx('ambiguous')]);

    final provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();

    final unresolved = provider.getTransactionById('ambiguous')!;
    expect(unresolved.categoryId, isNull);
    expect(unresolved.category, 'Comida');
    final issue = provider.categoryIssues.single;
    expect(issue.entityId, 'ambiguous');
    expect(issue.categoryName, 'Comida');

    final target = provider.categoryById('cat_expense_food_custom')!;
    expect(await provider.resolveCategoryIssue(issue, target), isTrue);
    expect(
      provider.getTransactionById('ambiguous')!.categoryId,
      'cat_expense_food_custom',
    );
    expect(provider.categoryIssues, isEmpty);
    provider.dispose();
  });

  test('resolves a missing budget category referenced only by id', () async {
    final storage = MockStorageService();
    final now = DateTime(2026, 10, 1);
    await storage.saveFinanceCategories(FinanceCategoryModel.defaults());
    await storage.saveMonthlyBudgets([
      MonthlyBudget(
        id: 'b1',
        year: 2026,
        month: 10,
        categoryLimitsById: const {'deleted_cat': 150},
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    final provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();

    final issue = provider.categoryIssues.single;
    expect(issue.kind, CategoryReferenceKind.budgetLimit);
    expect(issue.categoryName, 'deleted_cat');
    final target = provider.categoryById('cat_expense_food')!;
    expect(await provider.resolveCategoryIssue(issue, target), isTrue);

    final budget = provider.getBudgetForMonth(2026, 10)!;
    expect(budget.categoryLimitsById.containsKey('deleted_cat'), isFalse);
    expect(budget.categoryLimitsById['cat_expense_food'], 150);
    expect(provider.categoryIssues, isEmpty);
    provider.dispose();
  });

  test('skips persistence when the safety backup fails', () async {
    final storage = MockStorageService();
    await storage.saveFinanceCategories(FinanceCategoryModel.defaults());
    await storage.saveFinanceTransactions([legacyTx('t1')]);
    var backupCalls = 0;
    final provider = FinanceProvider(
      storage: storage,
      beforeCategoryMigration: () async {
        backupCalls++;
        throw StateError('backup failed');
      },
    );
    await provider.loadTransactions();
    expect(backupCalls, 1);
    expect(provider.categoryMigrationDeferred, isTrue);
    expect(storage.savedFinanceTransactions.single.categoryId, isNull);
    expect(provider.getTransactionById('t1')!.categoryId, isNull);
    provider.dispose();
  });

  test(
    'rolls back collections already written when a mid-migration save fails',
    () async {
      final storage = MockStorageService();
      final now = DateTime(2026, 10, 1);
      await storage.saveFinanceCategories(FinanceCategoryModel.defaults());
      await storage.saveFinanceTransactions([legacyTx('t1')]);
      await storage.saveRecurringTransactions([
        RecurringTransaction(
          id: 'r1',
          amount: 100,
          type: TransactionType.expense,
          category: 'Vivienda',
          frequency: RecurrenceFrequency.monthly,
          startDate: DateTime(2027, 11, 1),
          nextOccurrence: DateTime(2027, 11, 1),
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      await storage.saveMonthlyBudgets([
        MonthlyBudget(
          id: 'b1',
          year: 2026,
          month: 10,
          categoryLimits: const {'Comida': 300},
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      storage.financeBudgetSaveError = StateError('disk full mid migration');

      final provider = FinanceProvider(storage: storage);
      await provider.loadTransactions();

      // Transactions and recurring were written before the budget failed, then
      // restored to their original legacy documents.
      expect(storage.savedFinanceTransactions.single.categoryId, isNull);
      expect(storage.savedRecurringTransactions.single.categoryId, isNull);
      expect(storage.savedMonthlyBudgets.single.categoryLimitsById, isEmpty);
      expect(provider.getTransactionById('t1')!.categoryId, isNull);
      expect(provider.getBudgetForMonth(2026, 10)!.categoryLimitsById, isEmpty);
      provider.dispose();
    },
  );
}
