// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/features/finance/presentation/recurring/recurring_transactions_screen.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('adds and displays a recurring finance rule', (tester) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RecurringTransactionsScreen(),
        ),
      ),
    );

    expect(find.text('Sin transacciones recurrentes'), findsOneWidget);
    await tester.tap(find.text('Nueva transacción recurrente'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '15.20');
    await tester.ensureVisible(find.text('Agregar').last);
    await tester.tap(find.text('Agregar').last);
    await tester.pumpAndSettle();

    expect(finance.recurringTransactions, hasLength(1));
    expect(
      finance.recurringTransactions.single.frequency,
      RecurrenceFrequency.monthly,
    );
    expect(find.text('Sin transacciones recurrentes'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });
}
