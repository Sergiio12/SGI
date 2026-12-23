// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  late MockStorageService storage;
  late FinanceProvider provider;

  setUp(() async {
    storage = MockStorageService();
    provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();
  });

  Future<String> addTransaction(String description) async {
    final result = await provider.addTransaction(
      amount: 12.5,
      type: TransactionType.expense,
      description: description,
      date: DateTime(2026, 10, 8),
    );
    final transaction = result.unwrap();
    await provider.flush();
    return transaction.id;
  }

  test('transaction delete and undo wait for persistence', () async {
    final id = await addTransaction('Taxi');
    final transaction = provider.getTransactionById(id)!;

    expect(await provider.deleteTransaction(id), isTrue);
    expect(provider.getTransactionById(id), isNull);
    expect(
      storage.savedFinanceTransactions.any((item) => item.id == id),
      isFalse,
    );

    expect(await provider.restoreTransaction(transaction), isTrue);
    expect(provider.getTransactionById(id), same(transaction));
    expect(
      storage.savedFinanceTransactions.any((item) => item.id == id),
      isTrue,
    );
  });

  test('failed transaction deletion rolls back memory and storage', () async {
    final id = await addTransaction('Groceries');
    storage.trashSaveError = StateError('disk full');

    expect(await provider.deleteTransaction(id), isFalse);
    expect(provider.getTransactionById(id), isNotNull);
    expect(
      storage.savedFinanceTransactions.any((item) => item.id == id),
      isTrue,
    );
  });

  test('failed transaction undo leaves it deleted', () async {
    final id = await addTransaction('Bus ticket');
    final transaction = provider.getTransactionById(id)!;
    expect(await provider.deleteTransaction(id), isTrue);
    storage.financeTransactionSaveError = StateError('disk full');

    expect(await provider.restoreTransaction(transaction), isFalse);
    expect(provider.getTransactionById(id), isNull);
    expect(
      storage.savedFinanceTransactions.any((item) => item.id == id),
      isFalse,
    );
  });

  test('bulk transaction delete and undo persist as a single update', () async {
    final firstId = await addTransaction('First');
    final secondId = await addTransaction('Second');
    final deleted = provider.transactions.toList();

    expect(await provider.deleteTransactions([firstId, secondId]), isTrue);
    expect(provider.transactions, isEmpty);
    expect(storage.savedFinanceTransactions, isEmpty);

    expect(await provider.restoreTransactions(deleted), isTrue);
    expect(provider.transactions.map((item) => item.id).toSet(), {
      firstId,
      secondId,
    });
    expect(storage.savedFinanceTransactions, hasLength(2));
  });

  test('an old transaction gets a fresh trash timestamp', () async {
    final old = DateTime.now().subtract(const Duration(days: 40));
    await storage.saveFinanceTransactions([
      FinanceTransaction(
        id: 'old-transaction',
        amount: 5,
        type: TransactionType.expense,
        date: old,
        createdAt: old,
        updatedAt: old,
      ),
    ]);
    final loaded = FinanceProvider(storage: storage);
    await loaded.loadTransactions();
    expect(await loaded.deleteTransaction('old-transaction'), isTrue);

    final trash = await storage.loadTrashFinanceTransactions();
    expect(trash.single.updatedAt.isAfter(old), isTrue);
    loaded.dispose();
  });

  test('a category still used by a transaction is not deleted', () async {
    final category = provider.categories.first;
    await provider.addTransaction(
      amount: 1,
      type: TransactionType.expense,
      category: category.name,
      date: DateTime(2026, 10, 1),
    );

    expect(await provider.deleteCategory(category.id), isFalse);
    expect(provider.categories.any((item) => item.id == category.id), isTrue);
  });

  test(
    'a category still used by a trashed transaction is not deleted',
    () async {
      final category = provider.expenseCategories.first;
      final added = await provider.addTransaction(
        amount: 1,
        type: TransactionType.expense,
        category: category.name,
        categoryId: category.id,
        date: DateTime(2026, 10, 1),
      );
      final transaction = added.unwrap();
      expect(await provider.deleteTransaction(transaction.id), isTrue);

      expect(await provider.deleteCategory(category.id), isFalse);
      expect(provider.categories.any((item) => item.id == category.id), isTrue);
    },
  );

  test('category delete and undo persist, with failure rollback', () async {
    final category = provider.categories.first;
    expect(await provider.deleteCategory(category.id), isTrue);
    expect(provider.categories.any((item) => item.id == category.id), isFalse);
    expect(
      storage.savedFinanceCategories.any((item) => item.id == category.id),
      isFalse,
    );

    expect(await provider.restoreCategory(category), isTrue);
    expect(provider.categories.any((item) => item.id == category.id), isTrue);
    expect(
      storage.savedFinanceCategories.any((item) => item.id == category.id),
      isTrue,
    );

    storage.financeCategorySaveError = StateError('disk full');
    expect(await provider.deleteCategory(category.id), isFalse);
    expect(provider.categories.any((item) => item.id == category.id), isTrue);
    expect(
      storage.savedFinanceCategories.any((item) => item.id == category.id),
      isTrue,
    );
  });
}
