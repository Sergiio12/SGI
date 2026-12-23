// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/features/finance/presentation/finance_screen.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'es';

  testWidgets('finance renders its three charts and switches to the year', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    final now = DateTime.now();
    await finance.addTransaction(
      amount: 1200,
      type: TransactionType.income,
      category: 'Salario',
      description: 'Nomina',
      date: DateTime(now.year, now.month, 5),
    );
    await finance.addTransaction(
      amount: 300,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Compra',
      date: DateTime(now.year, now.month, 6),
    );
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
          home: FinanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Gastos por categoría'), findsOneWidget);
    expect(find.text('Año'), findsOneWidget);

    await tester.tap(find.text('Año'));
    await tester.pumpAndSettle();

    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Gastos por categoría'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });
}
