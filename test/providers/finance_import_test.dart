// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/features/finance/data/finance_import_parser.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';

import '../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockStorageService storage;
  late FinanceProvider provider;

  setUp(() async {
    Intl.defaultLocale = 'es';
    storage = MockStorageService();
    provider = FinanceProvider(
      storage: storage,
      clock: () => DateTime(2026, 10, 10, 12),
    );
    await provider.loadTransactions();
  });

  tearDown(() {
    provider.dispose();
  });

  test('imports rows once, resolving known and creating missing categories', () async {
    final result = await provider.importTransactions([
      FinanceImportRow(
        date: DateTime(2026, 10, 1),
        type: TransactionType.income,
        amount: 2000,
        category: 'Salario',
        description: 'Nómina',
      ),
      FinanceImportRow(
        date: DateTime(2026, 10, 2),
        type: TransactionType.expense,
        amount: 12.5,
        category: 'Comida',
        description: 'Menú',
      ),
      FinanceImportRow(
        date: DateTime(2026, 10, 3),
        type: TransactionType.expense,
        amount: 7.25,
        category: 'Mascotas',
        description: 'Pienso',
      ),
      FinanceImportRow(
        date: DateTime(2026, 10, 4),
        type: TransactionType.expense,
        amount: 3.1,
        category: 'mascotas',
        description: 'Juguete',
      ),
      FinanceImportRow(
        date: DateTime(2026, 10, 5),
        type: TransactionType.expense,
        amount: 4.99,
        description: 'Varios',
      ),
    ]);

    expect(result.isSuccess, isTrue);
    expect(result.valueOrNull, 5);
    expect(provider.transactions, hasLength(5));
    expect(provider.categoryIssues, isEmpty);

    FinanceTransaction byDescription(String description) =>
        provider.transactions.singleWhere((t) => t.description == description);

    expect(byDescription('Nómina').categoryId, 'cat_income_salary');
    expect(byDescription('Menú').categoryId, 'cat_expense_food');
    expect(byDescription('Varios').category, 'Otro gasto');
    expect(byDescription('Varios').categoryId, 'cat_expense_other');
    expect(byDescription('Juguete').amount, 3.1);

    final created = provider.categories
        .where((category) => category.name == 'Mascotas')
        .toList();
    expect(created, hasLength(1));
    expect(created.single.type, TransactionType.expense);
    expect(byDescription('Pienso').categoryId, created.single.id);
    expect(byDescription('Juguete').categoryId, created.single.id);

    expect(storage.savedFinanceTransactions, hasLength(5));
    expect(
      storage.savedFinanceCategories.any((category) => category.name == 'Mascotas'),
      isTrue,
    );
  });

  test('does not reuse a category that belongs to the other transaction type', () async {
    final result = await provider.importTransactions([
      FinanceImportRow(
        date: DateTime(2026, 10, 1),
        type: TransactionType.income,
        amount: 50,
        category: 'Comida',
        description: 'Reembolso',
      ),
    ]);

    expect(result.isSuccess, isTrue);
    final transaction = provider.transactions.single;
    final expenseCategory = provider.categories.singleWhere(
      (category) => category.id == 'cat_expense_food',
    );
    expect(transaction.categoryId, isNot(expenseCategory.id));
    final incomeCategory = provider.categories.singleWhere(
      (category) => category.id == transaction.categoryId,
    );
    expect(incomeCategory.type, TransactionType.income);
    expect(incomeCategory.name, 'Comida');
  });

  test('failed import rolls back transactions and categories', () async {
    storage.financeTransactionSaveError = StateError('disk full');

    final result = await provider.importTransactions([
      FinanceImportRow(
        date: DateTime(2026, 10, 1),
        type: TransactionType.expense,
        amount: 10,
        category: 'Nueva categoría',
        description: 'Fallo',
      ),
    ]);

    expect(result.isFailure, isTrue);
    expect(result.errorOrNull?.code, 'IMPORT_TRANSACTIONS');
    expect(provider.transactions, isEmpty);
    expect(
      provider.categories.any((category) => category.name == 'Nueva categoría'),
      isFalse,
    );
    expect(storage.savedFinanceTransactions, isEmpty);
  });

  test('rejects an empty import batch', () async {
    final result = await provider.importTransactions(const []);
    expect(result.isFailure, isTrue);
    expect(result.errorOrNull?.code, 'IMPORT_EMPTY');
  });
}
