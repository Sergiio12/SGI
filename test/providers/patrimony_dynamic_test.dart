// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/patrimony_snapshot.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FinanceAsset asset({
    String id = 'asset-bank',
    double amount = 1000,
    DateTime? updatedAt,
  }) {
    final now = updatedAt ?? DateTime(2026, 6, 1);
    return FinanceAsset(
      id: id,
      name: 'Cuenta',
      kind: AssetKind.bank,
      amount: amount,
      createdAt: now,
      updatedAt: now,
    );
  }

  FinanceTransaction transaction({
    required String id,
    required double amount,
    required TransactionType type,
    required DateTime date,
    String category = 'Salario',
  }) {
    return FinanceTransaction(
      id: id,
      amount: amount,
      type: type,
      category: category,
      date: date,
      createdAt: date,
      updatedAt: date,
    );
  }

  test(
    'the first snapshot uses the latest holding and ignores older flows',
    () async {
      final storage = MockStorageService();
      final now = DateTime(2026, 11, 20, 12);
      await storage.saveFinanceAssets([asset()]);
      await storage.saveFinanceTransactions([
        transaction(
          id: 'may',
          amount: 100,
          type: TransactionType.income,
          date: DateTime(2026, 5, 1),
        ),
        transaction(
          id: 'july-income',
          amount: 500,
          type: TransactionType.income,
          date: DateTime(2026, 7, 1),
        ),
        transaction(
          id: 'july-expense',
          amount: 200,
          type: TransactionType.expense,
          category: 'Comida',
          date: DateTime(2026, 7, 2),
        ),
      ]);
      final provider = FinanceProvider(storage: storage, clock: () => now);
      addTearDown(provider.dispose);

      await provider.loadTransactions();
      await provider.flush();

      expect(provider.patrimonyValuedAt, DateTime(2026, 6, 1));
      expect(storage.savedPatrimonySnapshot?.valuedAt, DateTime(2026, 6, 1));
      expect(provider.totalPatrimony, 1000);
      expect(provider.patrimonyNetFlowSinceValuation, 300);
      expect(provider.currentPatrimony, 1300);
      expect(provider.transactionsSincePatrimonyValuation, hasLength(2));
      expect(provider.patrimonyIncomeByCategory(), {'Salario': 500});
      expect(provider.patrimonyExpensesByCategory(), {'Comida': 200});
    },
  );

  test(
    'changing the valuation date moves flows in and out of the total',
    () async {
      final storage = MockStorageService();
      final now = DateTime(2026, 11, 20, 12);
      await storage.saveFinanceAssets([asset()]);
      await storage.saveFinanceTransactions([
        transaction(
          id: 'may',
          amount: 100,
          type: TransactionType.income,
          date: DateTime(2026, 5, 1),
        ),
        transaction(
          id: 'july-income',
          amount: 500,
          type: TransactionType.income,
          date: DateTime(2026, 7, 1),
        ),
        transaction(
          id: 'july-expense',
          amount: 200,
          type: TransactionType.expense,
          category: 'Comida',
          date: DateTime(2026, 7, 2),
        ),
      ]);
      final provider = FinanceProvider(storage: storage, clock: () => now);
      addTearDown(provider.dispose);
      await provider.loadTransactions();

      final beforeMay = DateTime(2026, 4, 30, 23, 59, 59, 999);
      expect(await provider.setPatrimonyValuationDate(beforeMay), isTrue);
      expect(provider.currentPatrimony, 1400);
      expect(storage.savedPatrimonySnapshot?.valuedAt, beforeMay);

      final augustStart = DateTime(2026, 8, 1);
      expect(await provider.setPatrimonyValuationDate(augustStart), isTrue);
      expect(provider.currentPatrimony, 1000);

      expect(
        await provider.setPatrimonyValuationDate(DateTime(2027, 1, 1)),
        isTrue,
      );
      expect(provider.patrimonyValuedAt, now);
      expect(provider.currentPatrimony, 1000);
    },
  );

  test('history reconstructs the patrimony around the valuation', () async {
    final storage = MockStorageService();
    final now = DateTime(2026, 11, 20, 12);
    await storage.saveFinanceAssets([asset()]);
    await storage.saveFinanceTransactions([
      transaction(
        id: 'may',
        amount: 100,
        type: TransactionType.income,
        date: DateTime(2026, 5, 1),
      ),
      transaction(
        id: 'july',
        amount: 500,
        type: TransactionType.income,
        date: DateTime(2026, 7, 1),
      ),
      transaction(
        id: 'august',
        amount: 200,
        type: TransactionType.expense,
        category: 'Comida',
        date: DateTime(2026, 8, 1),
      ),
    ]);
    final provider = FinanceProvider(storage: storage, clock: () => now);
    addTearDown(provider.dispose);
    await provider.loadTransactions();

    final history = provider.patrimonyHistory();
    double at(int month) => history
        .firstWhere(
          (point) => point.month.year == 2026 && point.month.month == month,
        )
        .total;

    expect(history, hasLength(12));
    expect(at(6), 1000);
    expect(at(8), 1300);
    expect(history.last.total, provider.currentPatrimony);
  });

  test('a stored snapshot is loaded instead of inventing a date', () async {
    final storage = MockStorageService();
    final now = DateTime(2026, 11, 20, 12);
    final valuedAt = DateTime(2026, 2, 1, 12);
    await storage.saveFinanceAssets([asset()]);
    await storage.savePatrimonySnapshot(
      PatrimonySnapshot(
        id: 'patrimony',
        valuedAt: valuedAt,
        createdAt: valuedAt,
        updatedAt: valuedAt,
      ),
    );
    final provider = FinanceProvider(storage: storage, clock: () => now);
    addTearDown(provider.dispose);

    await provider.loadTransactions();

    expect(provider.patrimonyValuedAt, valuedAt);
  });

  test('the first holding revalues the snapshot to now', () async {
    final storage = MockStorageService();
    final now = DateTime(2026, 11, 20, 12);
    final provider = FinanceProvider(storage: storage, clock: () => now);
    addTearDown(provider.dispose);
    await provider.loadTransactions();

    await provider.addTransaction(
      amount: 200,
      type: TransactionType.income,
      date: DateTime(2026, 11, 1),
    );
    // The load-time valuation is now, so the November 1 movement is already
    // treated as part of the (empty) opening balances.
    expect(provider.currentPatrimony, 0);

    await provider.addAsset(name: 'Cuenta', kind: AssetKind.bank, amount: 1000);

    expect(provider.patrimonyValuedAt, now);
    expect(provider.currentPatrimony, 1000);
  });
}
