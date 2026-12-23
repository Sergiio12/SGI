// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/features/finance/presentation/patrimony/patrimony_screen.dart';
import 'package:second_brain/features/finance/presentation/widgets/asset_dialog.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'es';

  Widget buildApp(
    FinanceProvider finance,
    SettingsProvider settings, {
    ThemeData? theme,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<FinanceProvider>.value(value: finance),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const PatrimonyScreen(),
      ),
    );
  }

  testWidgets('shows the holdings grouped by how they are kept', (
    tester,
  ) async {
    final storage = MockStorageService();
    final now = DateTime(2026, 11, 20);
    await storage.saveFinanceAssets([
      FinanceAsset(
        id: 'asset-bank',
        name: 'Cuenta',
        kind: AssetKind.bank,
        place: 'Santander',
        amount: 1500,
        createdAt: now,
        updatedAt: now,
      ),
      FinanceAsset(
        id: 'asset-flat',
        name: 'Piso',
        kind: AssetKind.property,
        amount: 145000,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(buildApp(finance, settings));
    await tester.pumpAndSettle();

    expect(find.text('Patrimonio estimado'), findsOneWidget);
    expect(find.text('Patrimonio declarado'), findsWidgets);
    expect(find.text('Evolución del patrimonio'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('Dónde está'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Cuenta'), 300);
    expect(find.text('Cuenta'), findsOneWidget);
    expect(find.text('Cuenta bancaria'), findsWidgets);
    expect(find.text('Santander'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Piso'), 200);
    expect(find.text('Piso'), findsOneWidget);
    expect(find.text('Inmuebles'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('movements after the valuation change the current total', (
    tester,
  ) async {
    final storage = MockStorageService();
    final valuation = DateTime(2026, 1, 1);
    await storage.saveFinanceAssets([
      FinanceAsset(
        id: 'asset-bank',
        name: 'Cuenta',
        kind: AssetKind.bank,
        amount: 1500,
        createdAt: valuation,
        updatedAt: valuation,
      ),
    ]);
    await storage.saveFinanceTransactions([
      FinanceTransaction(
        id: 'tx-income',
        amount: 500,
        type: TransactionType.income,
        category: 'Salario',
        description: 'Nomina',
        date: DateTime(2026, 6, 15),
        createdAt: DateTime(2026, 6, 15),
        updatedAt: DateTime(2026, 6, 15),
      ),
      FinanceTransaction(
        id: 'tx-expense',
        amount: 200,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Compra',
        date: DateTime(2026, 6, 16),
        createdAt: DateTime(2026, 6, 16),
        updatedAt: DateTime(2026, 6, 16),
      ),
    ]);
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(buildApp(finance, settings));
    await tester.pumpAndSettle();

    expect(find.text('Patrimonio estimado'), findsOneWidget);
    expect(find.textContaining('1.800'), findsWidgets);

    await tester.scrollUntilVisible(find.text('Qué lo movió'), 300);
    expect(find.text('Qué lo movió'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Salario'), 200);
    expect(find.text('Salario'), findsOneWidget);
    expect(find.text('Comida'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('the add button opens the holding form', (tester) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );

    await tester.pumpWidget(buildApp(finance, settings));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.text('¿Cómo lo tienes?'), findsOneWidget);
    expect(find.text('¿Dónde?'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('semantic amounts use readable text colours in the light theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800 * 2, 2000 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final storage = MockStorageService();
    final valuation = DateTime(2026, 1, 1);
    await storage.saveFinanceAssets([
      FinanceAsset(
        id: 'asset-bank',
        name: 'Cuenta',
        kind: AssetKind.bank,
        amount: 1000,
        createdAt: valuation,
        updatedAt: valuation,
      ),
    ]);
    await storage.saveFinanceTransactions([
      FinanceTransaction(
        id: 'tx-income',
        amount: 500,
        type: TransactionType.income,
        category: 'Salario',
        description: 'Nomina',
        date: DateTime(2026, 6, 15),
        createdAt: DateTime(2026, 6, 15),
        updatedAt: DateTime(2026, 6, 15),
      ),
      FinanceTransaction(
        id: 'tx-expense',
        amount: 200,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Compra',
        date: DateTime(2026, 6, 16),
        createdAt: DateTime(2026, 6, 16),
        updatedAt: DateTime(2026, 6, 16),
      ),
    ]);
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();

    await tester.pumpWidget(
      buildApp(finance, settings, theme: BrainTheme.lightTheme),
    );
    await tester.pumpAndSettle();

    final colors = BrainColors.of(tester.element(find.byType(PatrimonyScreen)));
    final textColors = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.style?.color)
        .whereType<Color>()
        .toSet();
    expect(textColors, isNot(contains(colors.green)));
    expect(textColors, isNot(contains(colors.red)));
    expect(textColors, contains(colors.readableText(colors.green)));
    expect(textColors, contains(colors.readableText(colors.red)));

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('asset dialog updates the currency symbol while open', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    await settings.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          theme: BrainTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: AssetDialog(provider: finance)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    String? prefix() => tester
        .widgetList<TextField>(find.byType(TextField))
        .firstWhere((field) => field.decoration?.prefixText != null)
        .decoration
        ?.prefixText;

    expect(prefix(), r'$ ');
    await settings.setCurrencySymbol('€');
    await tester.pump();
    expect(prefix(), '€ ');

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });
}
