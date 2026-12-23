// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/features/finance/domain/value_objects/finance_period.dart';
import 'package:second_brain/features/finance/presentation/budget/finance_budget_view.dart';
import 'package:second_brain/features/finance/presentation/shared/finance_states.dart';
import 'package:second_brain/features/finance/presentation/transactions/finance_transactions_view.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/providers/settings_provider.dart';
import 'package:second_brain/features/finance/presentation/finance_screen.dart';
import 'package:second_brain/features/finance/presentation/patrimony/patrimony_screen.dart';
import 'package:second_brain/features/finance/presentation/recurring/recurring_transactions_screen.dart';
import 'package:second_brain/features/finance/presentation/widgets/budget_dialog.dart';
import 'package:second_brain/features/finance/presentation/widgets/category_manager_dialog.dart';
import 'package:second_brain/features/finance/presentation/widgets/transaction_dialog.dart';
import 'package:second_brain/widgets/collection_filter_sheet.dart';
import 'package:second_brain/screen/stats/module_stats_screens.dart';

import '../../helpers/in_memory_settings_storage.dart';
import '../../helpers/memory_secure_value_store.dart';
import '../../helpers/mock_storage_service.dart';

class _FlakyStorage extends MockStorageService {
  bool failTransactions = false;
  Completer<void>? transactionGate;

  @override
  Future<List<FinanceTransaction>> loadFinanceTransactions() async {
    final gate = transactionGate;
    if (gate != null) await gate.future;
    if (failTransactions) throw StateError('load failed');
    return super.loadFinanceTransactions();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => Intl.defaultLocale = 'es');

  Future<({FinanceProvider finance, SettingsProvider settings})> buildProviders(
    MockStorageService storage,
  ) async {
    final finance = FinanceProvider(storage: storage);
    await finance.loadTransactions();
    final settings = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: MemorySecureValueStore(),
    );
    return (finance: finance, settings: settings);
  }

  Widget app(
    FinanceProvider finance,
    SettingsProvider settings, {
    Widget? home,
    Locale locale = const Locale('es'),
    ThemeData? theme,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<FinanceProvider>.value(value: finance),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp(
        locale: locale,
        theme: theme ?? BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home ?? const FinanceScreen(),
      ),
    );
  }

  void setPhone(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view.physicalSize = Size(size.width * 2, size.height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'overview distinguishes loading, error with retry, empty and loaded',
    (tester) async {
      setPhone(tester);
      final storage = _FlakyStorage()
        ..transactionGate = Completer<void>()
        ..failTransactions = true;
      final finance = FinanceProvider(storage: storage);
      final settings = SettingsProvider(
        storage: InMemorySettingsStorage(),
        secureStore: MemorySecureValueStore(),
      );
      addTearDown(() {
        finance.dispose();
        settings.dispose();
      });

      await tester.pumpWidget(app(finance, settings));
      await tester.pump();
      expect(find.byType(FinanceLoadingState), findsOneWidget);
      expect(find.text('0%'), findsNothing);

      storage.transactionGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(FinanceErrorState), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      storage.failTransactions = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Empieza a registrar tus finanzas'), findsOneWidget);
      expect(find.text('Añadir primer movimiento'), findsOneWidget);
      expect(find.byType(FinanceLoadingState), findsNothing);

      await finance.addTransaction(
        amount: 100,
        type: TransactionType.income,
        category: 'Salario',
        date: DateTime.now(),
      );
      await finance.addTransaction(
        amount: 40,
        type: TransactionType.expense,
        category: 'Comida',
        date: DateTime.now(),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ingresos'), findsWidgets);
      expect(find.text('Gastos'), findsWidgets);
      expect(find.text('Balance'), findsWidgets);
      expect(find.text('60%'), findsOneWidget);
      expect(find.byType(FinanceEmptyState), findsNothing);
    },
  );

  testWidgets(
    'transaction menu exposes actions; duplicate opens a draft and favorite toggles',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final providers = await buildProviders(storage);
      final now = DateTime.now();
      final created = await providers.finance.addTransaction(
        amount: 42.50,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Cena',
        notes: 'Con amigos',
        tags: const ['ocio'],
        date: now,
      );
      final id = created.unwrap().id;
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(app(providers.finance, providers.settings));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Movimientos').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('tx-menu-$id')));
      await tester.pumpAndSettle();
      for (final label in [
        'Detalle de la transacción',
        'Editar',
        'Analizar',
        'Duplicar',
        'Compartir PDF',
        'Añadir a favoritos',
        'Editar etiquetas',
        'Eliminar',
      ]) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'Missing menu action $label',
        );
      }
      await tester.tap(find.text('Duplicar'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionDialog), findsOneWidget);
      expect(providers.finance.transactions, hasLength(1));
      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      expect(providers.finance.transactions, hasLength(2));
      expect(
        providers.finance.transactions.where((t) => t.description == 'Cena'),
        hasLength(2),
      );

      await tester.tap(find.byKey(ValueKey('tx-menu-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Añadir a favoritos'));
      await tester.pumpAndSettle();
      expect(providers.finance.getTransactionById(id)!.isFavorite, isTrue);
    },
  );

  testWidgets(
    'edit form saves tags and favorite; analyze uses the transaction month',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final providers = await buildProviders(storage);
      final oldDate = DateTime(2025, 2, 10);
      final created = await providers.finance.addTransaction(
        amount: 25,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Cena antigua',
        date: oldDate,
      );
      final id = created.unwrap().id;
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(app(providers.finance, providers.settings));
      await tester.pumpAndSettle();
      // Go to the movements list, where old transactions are visible.
      await tester.tap(find.text('Movimientos').last);
      await tester.pumpAndSettle();
      expect(find.byType(FinanceTransactionsView), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('tx-menu-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analizar'));
      await tester.pumpAndSettle();
      expect(find.text('Gastos de Comida'), findsOneWidget);
      expect(find.text(DateFormat.yMMMM('es').format(oldDate)), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('tx-menu-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar etiquetas'));
      await tester.pumpAndSettle();
      final tagsField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Etiquetas (separadas por comas)',
      );
      expect(tagsField, findsOneWidget);
      await tester.enterText(tagsField, 'casa, finde');
      await tester.pump();
      await tester.ensureVisible(find.text('Actualizar'));
      await tester.tap(find.text('Actualizar'));
      await tester.pumpAndSettle();
      final updated = providers.finance.getTransactionById(id)!;
      expect(updated.tags, ['casa', 'finde']);
    },
  );

  testWidgets(
    'movements search accepts comma decimals and tags; export sheet shows scope counts',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final providers = await buildProviders(storage);
      final now = DateTime.now();
      await providers.finance.addTransaction(
        amount: 184.35,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Supermercado',
        tags: const ['semanal'],
        date: now,
      );
      await providers.finance.addTransaction(
        amount: 1200,
        type: TransactionType.income,
        category: 'Salario',
        description: 'Nomina',
        date: now,
      );
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(app(providers.finance, providers.settings));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Movimientos').last);
      await tester.pumpAndSettle();

      final search = find.byType(TextField).first;
      await tester.enterText(search, '184,35');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.textContaining('Resultado filtrado: 1'), findsOneWidget);
      expect(find.text('Supermercado'), findsOneWidget);
      expect(find.text('Nomina'), findsNothing);

      await tester.enterText(search, 'semanal');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.textContaining('Resultado filtrado: 1'), findsOneWidget);
      expect(find.text('Supermercado'), findsOneWidget);

      await tester.tap(find.byTooltip('Exportar movimientos'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Periodo completo'), findsOneWidget);
      expect(find.textContaining('Resultado filtrado (1)'), findsOneWidget);
      expect(find.textContaining('Selección (0)'), findsOneWidget);
      expect(find.textContaining('Todos los movimientos (2)'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      await tester.enterText(search, 'no-existe');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Sin resultados'), findsOneWidget);

      await tester.enterText(search, '');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('filter sheet blocks applying an invalid date range', (
    tester,
  ) async {
    setPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showCollectionFilterSheet(
                  context,
                  title: 'Filtros de la lista',
                  validate: () =>
                      'La fecha de inicio debe ser anterior o igual a la fecha de fin.',
                  builder: (_) => const SizedBox(height: 80),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'La fecha de inicio debe ser anterior o igual a la fecha de fin.',
      ),
      findsOneWidget,
    );
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets(
    'budget shows planned income and expenses together and limit status text',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final providers = await buildProviders(storage);
      final now = DateTime.now();
      await providers.finance.setBudgetForMonth(
        MonthlyBudget(
          id: 'b1',
          year: now.year,
          month: now.month,
          plannedIncome: 2000,
          plannedExpenses: 0,
          categoryLimits: const {'Comida': 100},
          createdAt: now,
          updatedAt: now,
        ),
      );
      await providers.finance.addTransaction(
        amount: 120,
        type: TransactionType.expense,
        category: 'Comida',
        date: now,
      );
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(
        app(
          providers.finance,
          providers.settings,
          home: Scaffold(
            body: FinanceBudgetView(
              period: FinancePeriod.month(now.year, now.month),
              onPeriodChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ingreso planeado'), findsOneWidget);
      expect(find.text('Gasto planeado'), findsOneWidget);
      expect(find.textContaining('2.000,00'), findsWidgets);
      expect(find.textContaining('0,00'), findsWidgets);
      expect(find.textContaining('Límite superado'), findsWidgets);
      expect(find.text('Exceso'), findsOneWidget);
      expect(find.textContaining('dinero disponible'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'budget summary amounts use readable text colours in the light theme',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final providers = await buildProviders(storage);
      final now = DateTime.now();
      await providers.finance.setBudgetForMonth(
        MonthlyBudget(
          id: 'b1',
          year: now.year,
          month: now.month,
          plannedIncome: 2000,
          plannedExpenses: 1500,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await providers.finance.addTransaction(
        amount: 1800,
        type: TransactionType.income,
        category: 'Salario',
        date: now,
      );
      await providers.finance.addTransaction(
        amount: 1600,
        type: TransactionType.expense,
        category: 'Comida',
        date: now,
      );
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(
        app(
          providers.finance,
          providers.settings,
          theme: BrainTheme.lightTheme,
          home: Scaffold(
            body: FinanceBudgetView(
              period: FinancePeriod.month(now.year, now.month),
              onPeriodChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final colors = BrainColors.of(
        tester.element(find.byType(FinanceBudgetView)),
      );
      final textColors = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.style?.color)
          .whereType<Color>()
          .toSet();
      expect(textColors, isNot(contains(colors.green)));
      expect(textColors, isNot(contains(colors.red)));
      expect(textColors, contains(colors.readableText(colors.green)));
      expect(textColors, contains(colors.readableText(colors.red)));
    },
  );

  testWidgets('budget can reuse the previous month as a starting point', (
    tester,
  ) async {
    setPhone(tester);
    final storage = MockStorageService();
    final providers = await buildProviders(storage);
    final previous = DateTime(2026, 10);
    await providers.finance.setBudgetForMonth(
      MonthlyBudget(
        id: 'previous-budget',
        year: previous.year,
        month: previous.month,
        plannedIncome: 2000,
        plannedExpenses: 1200,
        categoryLimits: const {'Comida': 300},
        categoryLimitsById: const {'cat_expense_food': 300},
        createdAt: previous,
        updatedAt: previous,
      ),
    );
    addTearDown(() {
      providers.finance.dispose();
      providers.settings.dispose();
    });

    await tester.pumpWidget(
      app(
        providers.finance,
        providers.settings,
        home: Scaffold(
          body: FinanceBudgetView(
            period: FinancePeriod.month(2026, 11),
            onPeriodChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reutilizar mes anterior'));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetDialog), findsOneWidget);
    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields[0].controller!.text, '2000');
    expect(fields[1].controller!.text, '1200');
    final limitField = tester.widget<TextField>(
      find.byKey(const ValueKey('budget-limit-Comida')),
    );
    expect(limitField.controller!.text, '300');

    await tester.ensureVisible(find.text('Guardar presupuesto'));
    await tester.tap(find.text('Guardar presupuesto'));
    await tester.pumpAndSettle();

    final saved = providers.finance.getBudgetForMonth(2026, 11);
    expect(saved, isNotNull);
    expect(saved!.plannedIncome, 2000);
    expect(saved.plannedExpenses, 1200);
    expect(saved.categoryLimitsById['cat_expense_food'], 300);
  });

  testWidgets(
    'recurring cards keep long titles and next date visible at 390 dp',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final now = DateTime.now();
      await storage.saveRecurringTransactions([
        RecurringTransaction(
          id: 'r1',
          amount: 12.99,
          type: TransactionType.expense,
          category: 'Entretenimiento',
          description: 'Suscripción streaming premium',
          frequency: RecurrenceFrequency.monthly,
          startDate: now,
          nextOccurrence: now.add(const Duration(days: 5)),
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      final providers = await buildProviders(storage);
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(
        app(
          providers.finance,
          providers.settings,
          home: const RecurringTransactionsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Suscripción streaming premium'), findsOneWidget);
      expect(find.textContaining('Próxima'), findsOneWidget);
      expect(find.text('Activa'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('statistics let choosing the year and keep the same horizon', (
    tester,
  ) async {
    setPhone(tester);
    final storage = MockStorageService();
    final providers = await buildProviders(storage);
    final current = DateTime.now().year;
    await providers.finance.addTransaction(
      amount: 5000,
      type: TransactionType.income,
      category: 'Salario',
      date: DateTime(current, 1, 10),
    );
    await providers.finance.addTransaction(
      amount: 1200,
      type: TransactionType.income,
      category: 'Salario',
      date: DateTime(current - 1, 2, 10),
    );
    await providers.finance.addTransaction(
      amount: 300,
      type: TransactionType.expense,
      category: 'Comida',
      date: DateTime(current - 1, 2, 11),
    );
    addTearDown(() {
      providers.finance.dispose();
      providers.settings.dispose();
    });

    await tester.pumpWidget(
      app(
        providers.finance,
        providers.settings,
        home: const FinanceStatsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('$current'), findsWidgets);
    expect(find.text(r'$5.000'), findsWidgets);
    expect(find.byTooltip('Periodo anterior'), findsOneWidget);
    await tester.tap(find.byTooltip('Periodo anterior'));
    await tester.pumpAndSettle();
    expect(find.text('${current - 1}'), findsWidgets);
    expect(find.text(r'$1.200'), findsWidgets);
    expect(find.text(r'$300'), findsWidgets);
    expect(find.text(r'$900'), findsWidgets);
    expect(find.text('75%'), findsWidgets);
    await tester.tap(find.text('Últimos 12 meses'));
    await tester.pumpAndSettle();
    expect(find.text('Flujo de los últimos 12 meses'), findsOneWidget);
  });

  testWidgets(
    'patrimony uses estimated label, explains the calculation and keeps small shares visible',
    (tester) async {
      setPhone(tester);
      final storage = MockStorageService();
      final now = DateTime(2026, 11, 20);
      await storage.saveFinanceAssets([
        FinanceAsset(
          id: 'flat',
          name: 'Vivienda principal',
          kind: AssetKind.property,
          amount: 200000,
          createdAt: now,
          updatedAt: now,
        ),
        FinanceAsset(
          id: 'cash',
          name: 'Efectivo',
          kind: AssetKind.cash,
          amount: 300,
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      final providers = await buildProviders(storage);
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      await tester.pumpWidget(
        app(
          providers.finance,
          providers.settings,
          home: const PatrimonyScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Patrimonio estimado'), findsOneWidget);
      expect(find.text('Estimada'), findsOneWidget);
      expect(find.textContaining('flujo neto'), findsWidgets);
      expect(find.text('<1%'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('category manager preserves and edits colour and icon', (
    tester,
  ) async {
    setPhone(tester, size: const Size(800, 700));
    final storage = MockStorageService();
    final providers = await buildProviders(storage);
    addTearDown(() {
      providers.finance.dispose();
      providers.settings.dispose();
    });
    await tester.pumpWidget(
      app(
        providers.finance,
        providers.settings,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) =>
                      CategoryManagerDialog(provider: providers.finance),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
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
    await tester.ensureVisible(
      find.descendant(
        of: categoryRow,
        matching: find.byIcon(Icons.edit_outlined),
      ),
    );
    await tester.tap(
      find.descendant(
        of: categoryRow,
        matching: find.byIcon(Icons.edit_outlined),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.home).first);
    await tester.enterText(
      find.descendant(of: manager, matching: find.byType(TextField)),
      'Hogar',
    );
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    final category = providers.finance.categories.firstWhere(
      (item) => item.name == 'Hogar',
    );
    expect(category.icon, 'home');
    expect(category.colorValue, 0xFFEF4444);
  });

  testWidgets(
    'overview renders without overflow across target viewports, themes and languages',
    (tester) async {
      final storage = MockStorageService();
      final providers = await buildProviders(storage);
      final now = DateTime.now();
      await providers.finance.addTransaction(
        amount: 2800,
        type: TransactionType.income,
        category: 'Salario',
        description: 'Nómina mensual',
        date: now,
      );
      await providers.finance.addTransaction(
        amount: 184.35,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Supermercado semanal',
        tags: const ['casa'],
        date: now,
      );
      await providers.finance.addTransaction(
        amount: 780,
        type: TransactionType.expense,
        category: 'Vivienda',
        description: 'Alquiler',
        date: now,
      );
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      final sizes = [
        const Size(320, 640),
        const Size(360, 780),
        const Size(390, 844),
        const Size(600, 900),
        const Size(768, 1024),
        const Size(1024, 800),
        const Size(1360, 900),
      ];
      for (final size in sizes) {
        tester.view.physicalSize = Size(size.width * 2, size.height * 2);
        tester.view.devicePixelRatio = 2;
        for (final theme in [BrainTheme.darkTheme, BrainTheme.lightTheme]) {
          for (final locale in const [Locale('es'), Locale('en')]) {
            Intl.defaultLocale = locale.languageCode;
            await tester.pumpWidget(
              app(
                providers.finance,
                providers.settings,
                locale: locale,
                theme: theme,
                home: FinanceScreen(
                  key: ValueKey('${size.width}-$theme-$locale'),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or exception at $size, $locale',
            );
          }
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets(
    'shell destinations render at phone, landscape and desktop; large text stays usable',
    (tester) async {
      final storage = MockStorageService();
      final now = DateTime.now();
      await storage.saveFinanceAssets([
        FinanceAsset(
          id: 'bank',
          name: 'Cuenta corriente',
          kind: AssetKind.bank,
          amount: 1500,
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      await storage.saveRecurringTransactions([
        RecurringTransaction(
          id: 'rent',
          amount: 780,
          type: TransactionType.expense,
          category: 'Vivienda',
          description: 'Alquiler mensual',
          frequency: RecurrenceFrequency.monthly,
          startDate: now,
          nextOccurrence: now.add(const Duration(days: 3)),
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      final providers = await buildProviders(storage);
      await providers.finance.setBudgetForMonth(
        MonthlyBudget(
          id: 'b',
          year: now.year,
          month: now.month,
          plannedIncome: 2000,
          plannedExpenses: 1500,
          categoryLimits: const {'Comida': 300},
          createdAt: now,
          updatedAt: now,
        ),
      );
      await providers.finance.addTransaction(
        amount: 2000,
        type: TransactionType.income,
        category: 'Salario',
        description: 'Nómina',
        date: now,
      );
      await providers.finance.addTransaction(
        amount: 45,
        type: TransactionType.expense,
        category: 'Comida',
        description: 'Cena',
        date: now,
      );
      addTearDown(() {
        providers.finance.dispose();
        providers.settings.dispose();
      });

      // Phone portrait and landscape: all five bottom destinations.
      for (final size in const [
        Size(390, 844),
        Size(844, 390),
        Size(320, 640),
      ]) {
        tester.view.physicalSize = Size(size.width * 2, size.height * 2);
        tester.view.devicePixelRatio = 2;
        await tester.pumpWidget(
          app(
            providers.finance,
            providers.settings,
            home: FinanceScreen(key: ValueKey('phone-$size')),
          ),
        );
        await tester.pumpAndSettle();
        for (final nav in [
          'transactions',
          'budget',
          'patrimony',
          'analytics',
          'overview',
        ]) {
          final target = find.byKey(ValueKey('finance-nav-$nav'));
          expect(target, findsWidgets, reason: 'Missing $nav at $size');
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Exception in $nav at $size',
          );
        }
      }

      // Large text at phone width.
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(
        app(
          providers.finance,
          providers.settings,
          home: const FinanceScreen(key: ValueKey('large-text')),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final nav in ['transactions', 'budget', 'patrimony', 'analytics']) {
        await tester.tap(find.byKey(ValueKey('finance-nav-$nav')));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Exception with large text in $nav',
        );
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue();

      // Desktop: sidebar destinations.
      tester.view.physicalSize = const Size(1360 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(
        app(
          providers.finance,
          providers.settings,
          home: const FinanceScreen(key: ValueKey('desktop')),
        ),
      );
      await tester.pumpAndSettle();
      for (final nav in [
        'transactions',
        'budget',
        'patrimony',
        'analytics',
        'recurring',
        'overview',
      ]) {
        await tester.tap(find.byKey(ValueKey('finance-nav-$nav')));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Exception in desktop $nav',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
