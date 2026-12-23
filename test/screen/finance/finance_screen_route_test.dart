// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/features/finance/presentation/finance_screen.dart';
import 'package:second_brain/features/finance/presentation/widgets/category_manager_dialog.dart';
import 'package:second_brain/features/finance/presentation/widgets/transaction_dialog.dart';
import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'es';

  testWidgets('the finance screen builds without a scaffold above it', (
    tester,
  ) async {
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
          home: FinanceScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      tester.takeException(),
      isNull,
      reason: 'The screen reported a layout or build exception',
    );
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);

    final field = tester.element(find.byType(TextField).first);
    expect(
      field.findAncestorWidgetOfExactType<Material>(),
      isNotNull,
      reason: 'The search field must sit inside a Material ancestor',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('the view selector stays on one row at phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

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
          home: FinanceScreen(),
        ),
      ),
    );
    await tester.pump();

    final labels = ['Día', 'Mes', 'Año'];
    final rows = labels
        .map((label) => tester.getCenter(find.text(label)).dy)
        .toSet();
    expect(
      rows,
      hasLength(1),
      reason:
          'the period segments and the date navigation must stay on one row '
          'at phone width',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('the savings KPI shows the percent sign after the number', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final now = DateTime.now();
    await finance.addTransaction(
      amount: 100,
      type: TransactionType.income,
      date: now,
    );
    await finance.addTransaction(
      amount: 40,
      type: TransactionType.expense,
      date: now,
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
    await tester.pump();

    expect(find.text('60%'), findsOneWidget);
    expect(find.text('%60'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('an initial transaction opens read-only and can be edited', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final created = await finance.addTransaction(
      amount: 12,
      type: TransactionType.expense,
      description: 'Coffee',
      date: DateTime.now(),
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
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FinanceScreen(initialTransactionId: created.unwrap().id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Transaction details'), findsOneWidget);
    expect(find.text('Edit transaction'), findsNothing);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit transaction'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('the category manager keeps the transaction draft', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final created = await finance.addTransaction(
      amount: 12,
      type: TransactionType.expense,
      description: 'Coffee',
      date: DateTime.now(),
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
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FinanceScreen(initialTransactionId: created.unwrap().id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final amountField = find
        .descendant(
          of: find.byType(TransactionDialog),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(amountField, '25');
    await tester.pump();

    await tester.ensureVisible(find.text('Manage'));
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryManagerDialog), findsOneWidget);
    expect(find.byType(TransactionDialog), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(CategoryManagerDialog),
        matching: find.byIcon(Icons.close),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit transaction'), findsOneWidget);
    expect(tester.widget<TextField>(amountField).controller?.text, '25');

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('renaming the selected category follows it in the draft', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final created = await finance.addTransaction(
      amount: 12,
      type: TransactionType.expense,
      description: 'Coffee',
      date: DateTime.now(),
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
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FinanceScreen(initialTransactionId: created.unwrap().id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Comida'));
    await tester.tap(find.text('Comida'));
    await tester.pump();
    await tester.ensureVisible(find.text('Manage'));
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();

    final manager = find.byType(CategoryManagerDialog);
    final categoryRow = find
        .descendant(
          of: manager,
          matching: find.ancestor(
            of: find.text('Comida'),
            matching: find.byType(Row),
          ),
        )
        .first;
    await tester.tap(
      find.descendant(
        of: categoryRow,
        matching: find.byIcon(Icons.edit_outlined),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: manager, matching: find.byType(TextField)),
      'Nueva categoria',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(of: manager, matching: find.byIcon(Icons.close)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit transaction'), findsOneWidget);
    final chip = find.widgetWithText(ChoiceChip, 'Nueva categoria');
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('closing an edited transaction asks before discarding', (
    tester,
  ) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    final created = await finance.addTransaction(
      amount: 12,
      type: TransactionType.expense,
      description: 'Coffee',
      date: DateTime.now(),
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
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FinanceScreen(initialTransactionId: created.unwrap().id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(TransactionDialog),
            matching: find.byType(TextField),
          )
          .first,
      '25',
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaction'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaction'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('a category limit is saved from the budget dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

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
          home: FinanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Presupuesto mensual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Presupuesto mensual'));
    await tester.pumpAndSettle();

    final comidaLimit = find.byKey(const ValueKey('budget-limit-Comida'));
    expect(comidaLimit, findsOneWidget);
    await tester.enterText(comidaLimit, '300');

    final save = find.widgetWithText(FilledButton, 'Guardar presupuesto');
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final budget = finance.getBudgetForMonth(now.year, now.month);
    expect(budget, isNotNull);
    expect(budget!.categoryLimits['Comida'], 300);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('a new transaction is added instead of updated', (tester) async {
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
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => TransactionDialog(provider: finance),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find
          .descendant(
            of: find.byType(TransactionDialog),
            matching: find.byType(TextField),
          )
          .first,
      '25',
    );
    await tester.pump();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.byType(TransactionDialog), findsNothing);
    expect(finance.transactions, hasLength(1));
    expect(finance.transactions.single.amount, 25);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });

  testWidgets('the transactions card opens the full register', (tester) async {
    final finance = FinanceProvider(storage: MockStorageService());
    await finance.loadTransactions();
    await finance.addTransaction(
      amount: 10,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Cafe',
      date: DateTime.now(),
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

    final seeAll = find.text('Ver todas');
    await tester.ensureVisible(seeAll);
    await tester.pumpAndSettle();
    // Content scrolls under the pinned search header; pull the list back a
    // little so the button sits below the header before tapping it.
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 120));
    await tester.pumpAndSettle();
    await tester.tap(seeAll);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Agregar'), findsOneWidget);
    expect(find.text('Movimientos'), findsWidgets);
    expect(find.text('Filtros de la lista'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    finance.dispose();
    settings.dispose();
  });
}
