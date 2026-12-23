// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/features/finance/presentation/widgets/expense_analysis_sheet.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('expense analysis groups by the selected day, month and year', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    Future<void> addExpense(double amount, String category, DateTime date) =>
        finance.addTransaction(
          amount: amount,
          type: TransactionType.expense,
          category: category,
          description: category,
          date: date,
        );

    await addExpense(10, 'Comida', DateTime(2026, 10, 15));
    await addExpense(100, 'Vivienda', DateTime(2026, 10, 20));
    await addExpense(50, 'Ocio', DateTime(2026, 9, 10));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ExpenseAnalysisSheet(
              initialDate: DateTime(2026, 10, 15),
              initialPeriod: ExpenseAnalysisPeriod.day,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Vivienda'), findsNothing);
    expect(find.text('Ocio'), findsNothing);

    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Vivienda'), findsOneWidget);
    expect(find.text('Ocio'), findsNothing);

    await tester.tap(find.text('Año'));
    await tester.pumpAndSettle();

    expect(find.text('Ocio'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });
}
