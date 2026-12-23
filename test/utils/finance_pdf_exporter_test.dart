// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/utils/finance_pdf_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('builds one listing PDF with every transaction', (tester) async {
    await initializeDateFormatting();
    Intl.defaultLocale = 'es';
    final now = DateTime(2026, 10, 28, 12);
    final transactions = [
      FinanceTransaction(
        id: 'income',
        amount: 2000,
        type: TransactionType.income,
        category: 'Salario',
        description: 'Nómina',
        date: DateTime(2026, 10, 1),
        createdAt: now,
        updatedAt: now,
      ),
      FinanceTransaction(
        id: 'expense',
        amount: 750,
        type: TransactionType.expense,
        category: 'Vivienda',
        description: 'Alquiler',
        date: DateTime(2026, 10, 2),
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final document = await FinancePdfExporter.buildDocument(
      transactions: transactions,
      currencySymbol: '€',
      periodLabel: 'octubre de 2026',
    );
    final bytes = await document.save();

    expect(bytes.length, greaterThan(1000));
  });
}
