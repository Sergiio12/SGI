// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/utils/finance_exporter.dart';

void main() {
  test(
    'builds a workbook with a styled data sheet and a summary cover',
    () async {
      await initializeDateFormatting();
      Intl.defaultLocale = 'es';
      const labels = FinanceExportLabels(
        sheetName: 'Finanzas',
        date: 'Fecha',
        type: 'Tipo',
        income: 'Ingreso',
        expense: 'Gasto',
        category: 'Categoría',
        description: 'Descripción',
        amount: 'Monto',
        notes: 'Notas',
      );
      final transactions = [
        FinanceTransaction(
          id: 'income',
          amount: 2000,
          type: TransactionType.income,
          category: 'Salario',
          description: 'Nómina',
          date: DateTime(2026, 10, 1),
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 1),
        ),
        FinanceTransaction(
          id: 'expense',
          amount: 750,
          type: TransactionType.expense,
          category: 'Vivienda',
          description: 'Alquiler',
          date: DateTime(2026, 10, 2),
          createdAt: DateTime(2026, 10, 2),
          updatedAt: DateTime(2026, 10, 2),
        ),
      ];

      final bytes = FinanceExporter.buildTransactionsWorkbook(
        transactions: transactions,
        currencySymbol: '€',
        labels: labels,
      );

      expect(bytes, isNotNull);
      expect(bytes!.length, greaterThan(1000));

      final decoded = Excel.decodeBytes(bytes);
      expect(decoded.tables.keys, containsAll(['Finanzas', 'Resumen']));
      final summary = decoded.tables['Resumen']!;
      expect(summary.rows.first.first?.value.toString(), 'Informe financiero');
      final data = decoded.tables['Finanzas']!;
      expect(data.rows.first.first?.value.toString(), 'Fecha');
      expect(data.rows.first[3]?.value.toString(), 'Descripción');
    },
  );

  test('renders budget limits stored by category id', () async {
    await initializeDateFormatting();
    Intl.defaultLocale = 'es';
    const labels = FinanceExportLabels(
      sheetName: 'Finanzas',
      date: 'Fecha',
      type: 'Tipo',
      income: 'Ingreso',
      expense: 'Gasto',
      category: 'Categoría',
      description: 'Descripción',
      amount: 'Monto',
      notes: 'Notas',
    );
    final budget = MonthlyBudget(
      id: 'budget',
      year: 2026,
      month: 10,
      categoryLimitsById: const {'cat_food': 250},
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );
    final bytes = FinanceExporter.buildTransactionsWorkbook(
      transactions: const [],
      currencySymbol: '€',
      labels: labels,
      budget: budget,
      categoryNamesById: const {'cat_food': 'Comida'},
    );
    final decoded = Excel.decodeBytes(bytes!);
    final cells = decoded.tables.values
        .expand((table) => table.rows)
        .expand((row) => row)
        .map((cell) => cell?.value.toString() ?? '')
        .toList();
    expect(cells, contains('Comida'));
    expect(cells.any((cell) => cell == '250' || cell == '250.0'), isTrue);
  });
}
