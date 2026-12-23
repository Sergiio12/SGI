// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../../../../models/finance_asset.dart';
import '../../../../models/finance_category_model.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../models/monthly_budget.dart';
import '../../../../models/patrimony_snapshot.dart';
import '../../../../models/recurring_transaction.dart';
import '../../../../services/interfaces/storage_service_interface.dart';

/// Finance data boundary over the shared encrypted [IStorageService]. Keeps
/// storage contracts, collection names and document formats unchanged.
class FinanceRepository {
  final IStorageService storage;

  const FinanceRepository(this.storage);

  Future<List<FinanceTransaction>> loadTransactions() =>
      storage.loadFinanceTransactions();
  Future<void> saveTransactions(List<FinanceTransaction> transactions) =>
      storage.saveFinanceTransactions(transactions);

  Future<List<FinanceCategoryModel>> loadCategories() =>
      storage.loadFinanceCategories();
  Future<void> saveCategories(List<FinanceCategoryModel> categories) =>
      storage.saveFinanceCategories(categories);

  Future<List<MonthlyBudget>> loadBudgets() => storage.loadMonthlyBudgets();
  Future<void> saveBudgets(List<MonthlyBudget> budgets) =>
      storage.saveMonthlyBudgets(budgets);

  Future<List<RecurringTransaction>> loadRecurring() =>
      storage.loadRecurringTransactions();
  Future<void> saveRecurring(List<RecurringTransaction> recurring) =>
      storage.saveRecurringTransactions(recurring);

  Future<List<FinanceAsset>> loadAssets() => storage.loadFinanceAssets();
  Future<void> saveAssets(List<FinanceAsset> assets) =>
      storage.saveFinanceAssets(assets);

  Future<PatrimonySnapshot?> loadPatrimonySnapshot() =>
      storage.loadPatrimonySnapshot();
  Future<void> savePatrimonySnapshot(PatrimonySnapshot snapshot) =>
      storage.savePatrimonySnapshot(snapshot);

  Future<List<FinanceTransaction>> loadTrashTransactions() =>
      storage.loadTrashFinanceTransactions();
  Future<void> saveTrashTransactions(List<FinanceTransaction> transactions) =>
      storage.saveTrashFinanceTransactions(transactions);

  Future<void> restoreFromTrash(String id) =>
      storage.restoreDocumentFromTrash(id, expectedType: 'finance_transaction');

  Future<void> deleteTrashDocument(String id) =>
      storage.deleteTrashDocument(id);
}
