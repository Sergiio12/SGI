// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockStorageService storage;
  late FinanceProvider provider;

  setUp(() async {
    Intl.defaultLocale = 'es';
    storage = MockStorageService();
    provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();
  });

  tearDown(() {
    provider.dispose();
  });

  test('seeds default finance categories in English', () async {
    final previous = Intl.defaultLocale ?? 'es';
    Intl.defaultLocale = 'en';
    final english = FinanceProvider(storage: MockStorageService());
    addTearDown(english.dispose);
    try {
      await english.loadTransactions();
      final names = english.expenseCategories.map((c) => c.name);
      expect(names, contains('Food'));
      expect(names, isNot(contains('Comida')));
    } finally {
      Intl.defaultLocale = previous;
    }
  });

  test('reloads categories replaced by a restore', () async {
    final now = DateTime(2026, 10, 1);
    await storage.saveFinanceCategories([
      FinanceCategoryModel(
        id: 'restored',
        name: 'Restored category',
        type: TransactionType.expense,
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    await provider.loadTransactions(force: true);

    expect(provider.expenseCategories.map((c) => c.name), [
      'Restored category',
    ]);
  });

  test('a budget with category limits survives the debounced save', () async {
    provider.setBudgetForMonth(
      MonthlyBudget(
        id: 'b1',
        year: 2026,
        month: 10,
        plannedIncome: 2000,
        plannedExpenses: 1200,
        categoryLimits: const {'Comida': 300, 'Transporte': 120},
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      ),
    );
    await provider.flush();

    final reloaded = FinanceProvider(storage: storage);
    await reloaded.loadTransactions();
    addTearDown(reloaded.dispose);

    final budget = reloaded.getBudgetForMonth(2026, 10);
    expect(budget, isNotNull);
    expect(budget!.categoryLimits, {'Comida': 300.0, 'Transporte': 120.0});
  });

  test('setting the same month replaces the existing budget', () async {
    provider.setBudgetForMonth(
      MonthlyBudget(
        id: 'b1',
        year: 2026,
        month: 10,
        plannedIncome: 2000,
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      ),
    );
    provider.setBudgetForMonth(
      MonthlyBudget(
        id: 'b1',
        year: 2026,
        month: 10,
        plannedIncome: 2500,
        categoryLimits: const {'Comida': 350},
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 2),
      ),
    );

    expect(provider.budgets, hasLength(1));
    expect(provider.getBudgetForMonth(2026, 10)!.plannedIncome, 2500);
  });

  test('expensesByCategory sums expenses and ignores income', () async {
    final month = DateTime(2026, 10, 15);
    await provider.addTransaction(
      amount: 20,
      type: TransactionType.expense,
      category: 'Comida',
      date: month,
    );
    await provider.addTransaction(
      amount: 30,
      type: TransactionType.expense,
      category: 'Comida',
      date: month,
    );
    await provider.addTransaction(
      amount: 40,
      type: TransactionType.expense,
      category: 'Transporte',
      date: month,
    );
    await provider.addTransaction(
      amount: 1000,
      type: TransactionType.income,
      category: 'Salario',
      date: month,
    );

    final grouped = provider.expensesByCategory(
      provider.getTransactionsForMonth(2026, 10),
    );

    expect(grouped, {'Comida': 50.0, 'Transporte': 40.0});
  });

  test('exceedsLimit ignores binary floating-point noise', () {
    expect(FinanceProvider.exceedsLimit(0.10 + 0.10 + 0.10, 0.30), isFalse);
    expect(FinanceProvider.exceedsLimit(0.31, 0.30), isTrue);
  });

  test('a failed category rename keeps the old name and limits', () async {
    final date = DateTime(2026, 10, 15);
    await provider.addTransaction(
      amount: 10,
      type: TransactionType.expense,
      category: 'Comida',
      date: date,
    );
    provider.setBudgetForMonth(
      MonthlyBudget(
        id: 'b1',
        year: 2026,
        month: 10,
        categoryLimits: const {'Comida': 300},
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      ),
    );
    await provider.flush();

    storage.financeCategorySaveError = StateError('disk full');
    final category = provider.getCategoryByName('Comida')!;
    await provider.updateCategory(category.copyWith(name: 'Alimentación'));

    expect(provider.getCategoryByName('Alimentación'), isNull);
    expect(provider.getCategoryByName('Comida'), isNotNull);
    expect(
      provider.getTransactionsForMonth(2026, 10).single.category,
      'Comida',
    );
    expect(provider.getBudgetForMonth(2026, 10)!.categoryLimits, {
      'Comida': 300.0,
    });

    final reloaded = FinanceProvider(storage: storage);
    await reloaded.loadTransactions();
    addTearDown(reloaded.dispose);
    expect(
      reloaded.getTransactionsForMonth(2026, 10).single.category,
      'Comida',
    );
    expect(reloaded.getBudgetForMonth(2026, 10)!.categoryLimits, {
      'Comida': 300.0,
    });
  });

  test('a failed category creation rolls back memory', () async {
    final now = DateTime(2026, 10, 1);
    storage.financeCategorySaveError = StateError('disk full');

    final saved = await provider.addCategory(
      FinanceCategoryModel(
        id: 'new-category',
        name: 'Café',
        type: TransactionType.expense,
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(saved, isFalse);
    expect(provider.getCategoryByName('Café'), isNull);
    expect(
      storage.savedFinanceCategories.any((c) => c.id == 'new-category'),
      isFalse,
    );
  });

  test('renaming a category updates its trashed transactions', () async {
    final created = await provider.addTransaction(
      amount: 12.5,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Lunch',
      date: DateTime(2026, 10, 2),
    );
    final transaction = created.unwrap();
    expect(await provider.deleteTransaction(transaction.id), isTrue);
    expect(storage.trashFinanceTransactions, hasLength(1));

    final category = provider.getCategoryByName('Comida')!;
    await provider.updateCategory(category.copyWith(name: 'Alimentación'));

    expect(storage.trashFinanceTransactions.single.category, 'Alimentación');
    final trashed = storage.trashFinanceTransactions.single;
    expect(await provider.restoreTransaction(trashed), isTrue);
    expect(
      provider.getTransactionById(transaction.id)!.category,
      'Alimentación',
    );
  });

  test('renaming a category moves transactions and budget limits', () async {
    final date = DateTime(2026, 10, 15);
    await provider.addTransaction(
      amount: 10,
      type: TransactionType.expense,
      category: 'Comida',
      date: date,
    );
    provider.setBudgetForMonth(
      MonthlyBudget(
        id: 'b1',
        year: 2026,
        month: 10,
        categoryLimits: const {'Comida': 300},
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      ),
    );

    final category = provider.getCategoryByName('Comida')!;
    await provider.updateCategory(category.copyWith(name: 'Alimentación'));

    expect(
      provider.getTransactionsForMonth(2026, 10).single.category,
      'Alimentación',
    );
    expect(provider.getBudgetForMonth(2026, 10)!.categoryLimits, {
      'Alimentación': 300.0,
    });

    final reloaded = FinanceProvider(storage: storage);
    await reloaded.loadTransactions();
    addTearDown(reloaded.dispose);
    expect(
      reloaded.getTransactionsForMonth(2026, 10).single.category,
      'Alimentación',
    );
    expect(reloaded.getBudgetForMonth(2026, 10)!.categoryLimits, {
      'Alimentación': 300.0,
    });
  });

  test('refuses to change the type of a referenced category', () async {
    final category = provider.getCategoryByName('Comida')!;
    await provider.addTransaction(
      amount: 10,
      type: TransactionType.expense,
      category: category.name,
      date: DateTime(2026, 10, 15),
    );

    await provider.updateCategory(
      category.copyWith(type: TransactionType.income),
    );

    final after = provider.categoryById(category.id)!;
    expect(after.type, TransactionType.expense);
    expect(after.name, 'Comida');
  });
}
