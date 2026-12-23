// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
//
// Headless visual harness dedicated to the Finance section report.
// It boots the real application against a temporary encrypted store seeded
// with rich finance demo data and writes phone/desktop PNG renders to
// `screenshots/finance-report/`.
//
// Run with:
//   flutter test tool/visual/finance_report_test.dart
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:second_brain/app_bootstrap.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/models/finance_asset.dart';
import 'package:second_brain/models/finance_category_model.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/models/monthly_budget.dart';
import 'package:second_brain/models/patrimony_snapshot.dart';
import 'package:second_brain/models/recurring_transaction.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:second_brain/features/finance/presentation/finance_screen.dart';
import 'package:second_brain/features/finance/presentation/patrimony/patrimony_screen.dart';
import 'package:second_brain/features/finance/presentation/recurring/recurring_transactions_screen.dart';
import 'package:second_brain/features/finance/presentation/widgets/budget_dialog.dart';
import 'package:second_brain/features/finance/presentation/widgets/category_manager_dialog.dart';
import 'package:second_brain/features/finance/presentation/widgets/expense_analysis_sheet.dart';
import 'package:second_brain/features/finance/presentation/widgets/transaction_dialog.dart';
import 'package:second_brain/screen/home_screen.dart';
import 'package:second_brain/screen/stats/module_stats_screens.dart';
import 'package:second_brain/services/network/sgi_http.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/file_storage_service.dart';
import 'package:second_brain/services/storage/settings_storage.dart';
import 'package:second_brain/widgets/keyboard_aware_padding.dart';
import 'package:second_brain/widgets/navigation_sidebar.dart';

import '../../test/helpers/memory_secure_value_store.dart';

const String kOutDir = 'screenshots/finance-report';
const Key kShotKey = ValueKey<String>('finance-report-root');

final List<String> _renderErrors = <String>[];

const String _materialIconsPath =
    r'C:\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  const packageInfoChannel = MethodChannel(
    'dev.fluttercommunity.plus/package_info',
  );

  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = null;
    // ignore: invalid_use_of_visible_for_testing_member
    SgiHttp.setClientForTest(MockClient((_) async => http.Response('', 404)));
    await initializeDateFormatting();
    await _loadAssetFont('Inter', const [
      'assets/fonts/Inter.ttf',
      'assets/fonts/Inter-Italic.ttf',
    ]);
    await _loadAssetFont('Roboto', const [
      'assets/fonts/Roboto.ttf',
      'assets/fonts/Roboto-Italic.ttf',
    ]);
    await _loadAssetFont('Poppins', const [
      'assets/fonts/Poppins-Regular.ttf',
      'assets/fonts/Poppins-SemiBold.ttf',
      'assets/fonts/Poppins-Bold.ttf',
    ]);
    await _loadAssetFont('Nunito', const ['assets/fonts/Nunito.ttf']);
    await _loadAssetFont('Lora', const ['assets/fonts/Lora.ttf']);
    await _loadFileFont('MaterialIcons', _materialIconsPath);
    await _loadFileFont('Segoe UI Emoji', r'C:\Windows\Fonts\seguiemj.ttf');
    Directory(kOutDir).createSync(recursive: true);
  });

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('sgi_finance_report_');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, (call) async {
      final directory = Directory(
        '${tempDir.path}${Platform.pathSeparator}${call.method}',
      )..createSync(recursive: true);
      return directory.path;
    });
    messenger.setMockMethodCallHandler(packageInfoChannel, (call) async {
      if (call.method != 'getAll') return null;
      return <String, String>{
        'appName': 'SGI',
        'packageName': 'es.sgi.system',
        'version': '7.1.0',
        'buildNumber': '1796905844',
      };
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, null);
    messenger.setMockMethodCallHandler(packageInfoChannel, null);
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {
      // A locked temporary directory must not fail the next render.
    }
  });

  BuildContext homeContext(WidgetTester tester) =>
      tester.element(find.byType(HomeScreen));

  FinanceProvider financeOf(BuildContext context) =>
      Provider.of<FinanceProvider>(context, listen: false);

  Future<void> render(
    WidgetTester tester, {
    required String name,
    Size logicalSize = const Size(390, 844),
    bool light = false,
    bool empty = false,
    Future<void> Function(WidgetTester tester)? afterPump,
  }) async {
    _renderErrors.clear();
    final previousErrorWidgetBuilder = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = previousErrorWidgetBuilder);
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = Size(
      logicalSize.width * 2,
      logicalSize.height * 2,
    );
    addTearDown(tester.view.reset);

    final app = await tester.runAsync(() async {
      final store = MemorySecureValueStore();
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: store),
      );
      await engine.init(rootPath: tempDir.path);
      final storage = FileStorageService(
        engine: engine,
        backupManager: BackupManager(engine, secureStore: store),
      );
      await storage.init();
      if (!empty) await _seedFinance(storage);
      await SettingsStorage(engine).setAll(<String, dynamic>{
        'landing_tab_id': 'finance',
        'theme_mode': light ? 'light' : 'dark',
        'language_code': 'es',
        'currency_symbol': '€',
        'official_notifications_fetched_at_ms':
            DateTime.now().millisecondsSinceEpoch,
        'official_notifications_last_check_ms':
            DateTime.now().millisecondsSinceEpoch,
        'changelog_last_seen_build': 9999999999,
        'app_update_alerts_enabled': false,
        'app_update_last_check_ms': DateTime.now().millisecondsSinceEpoch,
      });
      return AppBootstrap.build(injectedStorage: storage, secureStore: store);
    });

    await tester.pumpWidget(RepaintBoundary(key: kShotKey, child: app!));
    await _waitForFinance(tester);
    if (afterPump != null) {
      await afterPump(tester);
      await _pumpFrames(tester, 20);
    }
    await _pumpFrames(tester, 25);
    await _capture(tester, name);
    _writeRenderErrorReport(name);
    expect(
      _hasLayoutErrors,
      isFalse,
      reason: '$name produced framework errors; see $kOutDir/render_errors.txt',
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  Future<void> push(WidgetTester tester, Widget page) async {
    final context = tester.element(find.byType(HomeScreen));
    unawaited(
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
    );
    await _pumpFrames(tester, 35);
  }

  Future<void> openSheet(
    WidgetTester tester,
    WidgetBuilder builder, {
    bool keyboardAware = true,
  }) async {
    final context = homeContext(tester);
    final colors = BrainColors.of(context);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => keyboardAware
            ? KeyboardAwarePadding(child: builder(ctx))
            : builder(ctx),
      ),
    );
    await _pumpFrames(tester, 35);
  }

  Future<void> openTransactionSheet(
    WidgetTester tester, {
    String? description,
  }) async {
    final context = homeContext(tester);
    final provider = financeOf(context);
    FinanceTransaction? transaction;
    if (description != null) {
      for (final item in provider.transactions) {
        if (item.description == description) {
          transaction = item;
          break;
        }
      }
    }
    await openSheet(
      tester,
      (_) => TransactionDialog(provider: provider, transaction: transaction),
    );
  }

  Future<void> scrollMain(WidgetTester tester, double dy) async {
    await tester.drag(find.byType(SingleChildScrollView).first, Offset(0, dy));
    await _pumpFrames(tester, 25);
  }

  testWidgets('finance monthly top dark phone', (tester) async {
    await render(tester, name: '01-finance-monthly-top-dark');
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance monthly light phone', (tester) async {
    await render(tester, name: '02-finance-monthly-top-light', light: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance monthly full dark', (tester) async {
    await render(
      tester,
      name: '03-finance-monthly-full-dark',
      logicalSize: const Size(390, 2350),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance monthly scrolled charts', (tester) async {
    await render(
      tester,
      name: '04-finance-monthly-scrolled-dark',
      afterPump: (tester) => scrollMain(tester, -720),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance daily view', (tester) async {
    await render(
      tester,
      name: '05-finance-daily-dark',
      afterPump: (tester) async {
        await tester.tap(find.text('Día').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance yearly view', (tester) async {
    await render(
      tester,
      name: '06-finance-yearly-dark',
      logicalSize: const Size(390, 1650),
      afterPump: (tester) async {
        await tester.tap(find.text('Año').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance desktop dark', (tester) async {
    await render(
      tester,
      name: '07-finance-desktop-dark',
      logicalSize: const Size(1360, 900),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance transactions register', (tester) async {
    await render(
      tester,
      name: '08-finance-transactions-register-dark',
      afterPump: (tester) =>
          push(tester, const FinanceScreen(transactionsOnly: true)),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance selection header', (tester) async {
    await render(
      tester,
      name: '09-finance-selection-header-dark',
      afterPump: (tester) async {
        await push(tester, const FinanceScreen(transactionsOnly: true));
        await tester.longPress(find.text('Supermercado semanal').first);
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance transaction new sheet', (tester) async {
    await render(
      tester,
      name: '10-finance-transaction-new-dark',
      logicalSize: const Size(390, 1050),
      afterPump: (tester) => openTransactionSheet(tester),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance transaction details sheet', (tester) async {
    await render(
      tester,
      name: '11-finance-transaction-details-dark',
      logicalSize: const Size(390, 1050),
      afterPump: (tester) =>
          openTransactionSheet(tester, description: 'Supermercado semanal'),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance filter sheet', (tester) async {
    await render(
      tester,
      name: '12-finance-filter-sheet-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await tester.tap(find.text('Movimientos').last);
        await _pumpFrames(tester, 25);
        await tester.tap(find.byTooltip('Filtros de la lista').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance expense analysis sheet', (tester) async {
    await render(
      tester,
      name: '13-finance-expense-analysis-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        final now = DateTime.now();
        showExpenseAnalysisSheet(
          homeContext(tester),
          initialDate: DateTime(now.year, now.month),
          initialPeriod: ExpenseAnalysisPeriod.month,
        ).ignore();
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance budget dialog', (tester) async {
    await render(
      tester,
      name: '14-finance-budget-dialog-dark',
      logicalSize: const Size(390, 1250),
      afterPump: (tester) async {
        final context = homeContext(tester);
        final now = DateTime.now();
        await openSheet(
          tester,
          (_) => BudgetDialog(
            provider: financeOf(context),
            year: now.year,
            month: now.month,
          ),
        );
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance category manager', (tester) async {
    await render(
      tester,
      name: '15-finance-category-manager-dark',
      logicalSize: const Size(390, 1250),
      afterPump: (tester) async {
        final context = homeContext(tester);
        await openSheet(
          tester,
          (_) => CategoryManagerDialog(provider: financeOf(context)),
          keyboardAware: false,
        );
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance recurring screen', (tester) async {
    await render(
      tester,
      name: '16-finance-recurring-screen-dark',
      afterPump: (tester) => push(tester, const RecurringTransactionsScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance recurring form', (tester) async {
    await render(
      tester,
      name: '17-finance-recurring-form-dark',
      logicalSize: const Size(390, 1150),
      afterPump: (tester) async {
        await push(tester, const RecurringTransactionsScreen());
        await tester.tap(find.text('Nueva transacción recurrente').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance patrimony top', (tester) async {
    await render(
      tester,
      name: '18-finance-patrimony-top-dark',
      afterPump: (tester) => push(tester, const PatrimonyScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance patrimony full', (tester) async {
    await render(
      tester,
      name: '19-finance-patrimony-full-dark',
      logicalSize: const Size(390, 2300),
      afterPump: (tester) => push(tester, const PatrimonyScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance asset dialog', (tester) async {
    await render(
      tester,
      name: '20-finance-asset-dialog-dark',
      logicalSize: const Size(390, 1000),
      afterPump: (tester) async {
        await push(tester, const PatrimonyScreen());
        await tester.tap(find.text('Añadir activo').first);
        await _pumpFrames(tester, 35);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance stats overview', (tester) async {
    await render(
      tester,
      name: '21-finance-stats-overview-dark',
      logicalSize: const Size(390, 1250),
      afterPump: (tester) => push(tester, const FinanceStatsScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance stats expenses', (tester) async {
    await render(
      tester,
      name: '22-finance-stats-expenses-dark',
      logicalSize: const Size(390, 1250),
      afterPump: (tester) => push(
        tester,
        const FinanceStatsScreen(focus: FinanceStatsFocus.expenses),
      ),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance empty main', (tester) async {
    await render(tester, name: '23-finance-empty-main-dark', empty: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance empty register', (tester) async {
    await render(
      tester,
      name: '24-finance-empty-register-dark',
      empty: true,
      afterPump: (tester) =>
          push(tester, const FinanceScreen(transactionsOnly: true)),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance empty patrimony', (tester) async {
    await render(
      tester,
      name: '25-finance-empty-patrimony-dark',
      empty: true,
      afterPump: (tester) => push(tester, const PatrimonyScreen()),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance budget shell view', (tester) async {
    await render(
      tester,
      name: '26-finance-budget-view-dark',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.tap(find.byKey(const ValueKey('finance-nav-budget')));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance patrimony shell view', (tester) async {
    await render(
      tester,
      name: '27-finance-patrimony-shell-dark',
      afterPump: (tester) async {
        await tester.tap(find.byKey(const ValueKey('finance-nav-patrimony')));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance analytics shell view', (tester) async {
    await render(
      tester,
      name: '28-finance-analytics-shell-dark',
      logicalSize: const Size(390, 1100),
      afterPump: (tester) async {
        await tester.tap(find.byKey(const ValueKey('finance-nav-analytics')));
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('finance desktop transactions', (tester) async {
    await render(
      tester,
      name: '29-finance-desktop-transactions-dark',
      logicalSize: const Size(1360, 900),
      afterPump: (tester) async {
        await tester.tap(
          find.byKey(const ValueKey('finance-nav-transactions')),
        );
        await _pumpFrames(tester, 30);
      },
    );
  }, timeout: const Timeout(Duration(seconds: 120)));
}

Future<void> _seedFinance(FileStorageService storage) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(int daysAgo, [int hour = 10]) =>
      DateTime(today.year, today.month, today.day - daysAgo, hour);

  final categories = <FinanceCategoryModel>[
    ...FinanceCategoryModel.defaults(),
    FinanceCategoryModel(
      id: 'cat_expense_subscriptions',
      name: 'Suscripciones',
      type: TransactionType.expense,
      colorValue: 0xFFEC4899,
      icon: 'music_note',
      createdAt: now,
      updatedAt: now,
    ),
  ];
  await storage.saveFinanceCategories(categories);
  const categoryIdByName = <String, String>{
    'Salario': 'cat_income_salary',
    'Freelance': 'cat_income_freelance',
    'Inversión': 'cat_income_investment',
    'Otro ingreso': 'cat_income_other',
    'Comida': 'cat_expense_food',
    'Transporte': 'cat_expense_transport',
    'Vivienda': 'cat_expense_housing',
    'Servicios': 'cat_expense_utilities',
    'Entretenimiento': 'cat_expense_entertainment',
    'Salud': 'cat_expense_health',
    'Educacion': 'cat_expense_education',
    'Compras': 'cat_expense_shopping',
    'Seguros': 'cat_expense_insurance',
    'Mantenimiento': 'cat_expense_services',
    'Otro gasto': 'cat_expense_other',
    'Suscripciones': 'cat_expense_subscriptions',
  };

  final transactions = <FinanceTransaction>[
    FinanceTransaction(
      id: 'tx-salary',
      amount: 2800,
      type: TransactionType.income,
      category: 'Salario',
      description: 'Nómina mensual',
      date: at(5, 9),
      notes: 'Transferencia recibida',
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-freelance',
      amount: 450,
      type: TransactionType.income,
      category: 'Freelance',
      description: 'Proyecto de diseño web',
      date: at(8, 17),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-dividends',
      amount: 75.20,
      type: TransactionType.income,
      category: 'Inversión',
      description: 'Dividendos cartera',
      date: at(11, 12),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-rent',
      amount: 780,
      type: TransactionType.expense,
      category: 'Vivienda',
      description: 'Alquiler vivienda',
      date: at(10, 8),
      notes: 'Domiciliación mensual',
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-coffee',
      amount: 4.80,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Café y bollería',
      date: at(0, 8),
      notes: 'Desayuno antes del trabajo',
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-groceries',
      amount: 184.35,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Supermercado semanal',
      date: at(1, 19),
      notes: 'Mercado y frutería',
      isFavorite: true,
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-dinner',
      amount: 42.10,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Cena con amigos',
      date: at(2, 21),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-weekly',
      amount: 68.90,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Compra semanal',
      date: at(4, 18),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-monthly-food',
      amount: 126.80,
      type: TransactionType.expense,
      category: 'Comida',
      description: 'Compra mensual',
      date: at(7, 11),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-transport',
      amount: 65,
      type: TransactionType.expense,
      category: 'Transporte',
      description: 'Abono transporte',
      date: at(3, 8),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-taxi',
      amount: 21.50,
      type: TransactionType.expense,
      category: 'Transporte',
      description: 'Taxi noche de lluvia',
      date: at(6, 23),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-utilities',
      amount: 92.40,
      type: TransactionType.expense,
      category: 'Servicios',
      description: 'Luz y agua',
      date: at(6, 10),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-fiber',
      amount: 54.15,
      type: TransactionType.expense,
      category: 'Servicios',
      description: 'Internet fibra',
      date: at(9, 10),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-streaming',
      amount: 14.99,
      type: TransactionType.expense,
      category: 'Entretenimiento',
      description: 'Suscripción streaming',
      date: at(9, 20),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-cinema',
      amount: 59.90,
      type: TransactionType.expense,
      category: 'Entretenimiento',
      description: 'Cine y cena',
      date: at(12, 21),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-concert',
      amount: 48,
      type: TransactionType.expense,
      category: 'Entretenimiento',
      description: 'Entradas concierto',
      date: at(3, 20),
      isFavorite: true,
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-music',
      amount: 11.99,
      type: TransactionType.expense,
      category: 'Suscripciones',
      description: 'Suscripción música',
      date: at(2, 9),
      createdAt: now,
      updatedAt: now,
    ),
    FinanceTransaction(
      id: 'tx-pharmacy',
      amount: 34.50,
      type: TransactionType.expense,
      category: 'Salud',
      description: 'Farmacia',
      date: at(4, 12),
      createdAt: now,
      updatedAt: now,
    ),
  ];

  // Previous eleven months give the yearly charts and previous-period
  // comparisons real movement.
  for (var k = 1; k <= 11; k++) {
    final monthDate = DateTime(now.year, now.month - k, 12, 10);
    final monthKey = '${monthDate.year}-${monthDate.month}';
    final incomeAmount = 2550 + (k % 4) * 90;
    final expenseAmount = 1420 + k * 38;
    transactions.add(
      FinanceTransaction(
        id: 'tx-income-$monthKey',
        amount: incomeAmount.toDouble(),
        type: TransactionType.income,
        category: k.isEven ? 'Salario' : 'Freelance',
        description: 'Ingresos ${monthDate.month}/${monthDate.year}',
        date: monthDate,
        createdAt: now,
        updatedAt: now,
      ),
    );
    transactions.add(
      FinanceTransaction(
        id: 'tx-expense-$monthKey',
        amount: expenseAmount.toDouble(),
        type: TransactionType.expense,
        category: k.isEven ? 'Vivienda' : 'Comida',
        description: 'Gastos ${monthDate.month}/${monthDate.year}',
        date: DateTime(monthDate.year, monthDate.month, 14, 11),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
  await storage.saveFinanceTransactions(
    transactions
        .map(
          (transaction) => transaction.categoryId != null
              ? transaction
              : transaction.copyWith(
                  categoryId: categoryIdByName[transaction.category],
                ),
        )
        .toList(),
  );

  await storage.saveMonthlyBudgets([
    MonthlyBudget(
      id: 'budget-${now.year}-${now.month}',
      year: now.year,
      month: now.month,
      plannedIncome: 3200,
      plannedExpenses: 1500,
      categoryLimits: const {
        'Comida': 350,
        'Transporte': 200,
        'Vivienda': 800,
        'Servicios': 180,
        'Entretenimiento': 110,
        'Suscripciones': 20,
      },
      categoryLimitsById: const {
        'cat_expense_food': 350,
        'cat_expense_transport': 200,
        'cat_expense_housing': 800,
        'cat_expense_utilities': 180,
        'cat_expense_entertainment': 110,
        'cat_expense_subscriptions': 20,
      },
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  DateTime futureOccurrence(int day, {int monthOffset = 1}) {
    final totalMonths = now.year * 12 + (now.month - 1) + monthOffset;
    final year = totalMonths ~/ 12;
    final month = totalMonths % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day > lastDay ? lastDay : day, 9);
  }

  await storage.saveRecurringTransactions([
    RecurringTransaction(
      id: 'rec-salary',
      categoryId: 'cat_income_salary',
      amount: 2800,
      type: TransactionType.income,
      category: 'Salario',
      description: 'Nómina mensual',
      notes: 'Transferencia mensual',
      frequency: RecurrenceFrequency.monthly,
      interval: 1,
      startDate: DateTime(now.year, now.month - 2, 1, 9),
      nextOccurrence: futureOccurrence(1),
      isActive: true,
      createdAt: now,
      updatedAt: now,
    ),
    RecurringTransaction(
      id: 'rec-rent',
      amount: 780,
      type: TransactionType.expense,
      category: 'Vivienda',
      categoryId: 'cat_expense_housing',
      description: 'Alquiler vivienda',
      frequency: RecurrenceFrequency.monthly,
      interval: 1,
      startDate: DateTime(now.year, now.month - 2, 2, 9),
      nextOccurrence: futureOccurrence(2),
      isActive: true,
      createdAt: now,
      updatedAt: now,
    ),
    RecurringTransaction(
      id: 'rec-streaming',
      amount: 14.99,
      type: TransactionType.expense,
      category: 'Entretenimiento',
      categoryId: 'cat_expense_entertainment',
      description: 'Suscripción streaming',
      frequency: RecurrenceFrequency.monthly,
      interval: 1,
      startDate: DateTime(now.year, now.month - 2, 5, 9),
      nextOccurrence: futureOccurrence(5),
      isActive: true,
      createdAt: now,
      updatedAt: now,
    ),
    RecurringTransaction(
      id: 'rec-gym',
      amount: 39.90,
      type: TransactionType.expense,
      category: 'Salud',
      categoryId: 'cat_expense_health',
      description: 'Cuota gimnasio',
      frequency: RecurrenceFrequency.monthly,
      interval: 1,
      startDate: DateTime(now.year, now.month - 2, 7, 9),
      nextOccurrence: futureOccurrence(7),
      isActive: true,
      createdAt: now,
      updatedAt: now,
    ),
    RecurringTransaction(
      id: 'rec-insurance',
      amount: 320,
      type: TransactionType.expense,
      category: 'Seguros',
      categoryId: 'cat_expense_insurance',
      description: 'Seguro del coche',
      frequency: RecurrenceFrequency.yearly,
      interval: 1,
      startDate: DateTime(now.year - 1, 3, 15, 9),
      nextOccurrence: DateTime(now.year + 1, 3, 15, 9),
      isActive: true,
      createdAt: now,
      updatedAt: now,
    ),
    RecurringTransaction(
      id: 'rec-magazine',
      amount: 6.99,
      type: TransactionType.expense,
      category: 'Suscripciones',
      categoryId: 'cat_expense_subscriptions',
      description: 'Revista mensual',
      frequency: RecurrenceFrequency.monthly,
      interval: 1,
      startDate: DateTime(now.year, now.month - 4, 8, 9),
      nextOccurrence: futureOccurrence(8),
      isActive: false,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.saveFinanceAssets([
    FinanceAsset(
      id: 'asset-cash',
      name: 'Efectivo en casa',
      kind: AssetKind.cash,
      place: 'Caja fuerte',
      amount: 350,
      createdAt: now,
      updatedAt: now,
    ),
    FinanceAsset(
      id: 'asset-bank',
      name: 'Cuenta corriente',
      kind: AssetKind.bank,
      place: 'BBVA',
      amount: 4200,
      notes: 'Cuenta nómina',
      createdAt: now,
      updatedAt: now,
    ),
    FinanceAsset(
      id: 'asset-savings',
      name: 'Cuenta ahorro',
      kind: AssetKind.bank,
      place: 'ING',
      amount: 8500,
      createdAt: now,
      updatedAt: now,
    ),
    FinanceAsset(
      id: 'asset-fund',
      name: 'Fondo indexado MSCI World',
      kind: AssetKind.investment,
      place: 'MyInvestor',
      amount: 14200,
      createdAt: now,
      updatedAt: now,
    ),
    FinanceAsset(
      id: 'asset-property',
      name: 'Piso en Madrid',
      kind: AssetKind.property,
      place: 'Valoración propia',
      amount: 198000,
      createdAt: now,
      updatedAt: now,
    ),
    FinanceAsset(
      id: 'asset-pension',
      name: 'Plan de pensiones',
      kind: AssetKind.other,
      place: 'Indexa Capital',
      amount: 9100,
      createdAt: now,
      updatedAt: now,
    ),
  ]);

  await storage.savePatrimonySnapshot(
    PatrimonySnapshot(
      id: 'patrimony',
      valuedAt: now.subtract(const Duration(days: 45)),
      createdAt: now,
      updatedAt: now,
    ),
  );
}

Future<void> _loadAssetFont(String family, List<String> assetPaths) async {
  final loader = FontLoader(family);
  for (final path in assetPaths) {
    loader.addFont(rootBundle.load(path));
  }
  await loader.load();
}

Future<void> _loadFileFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> _waitForFinance(WidgetTester tester) async {
  for (var i = 0; i < 600; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    _collectRenderErrors(tester);
    final home = find.byType(HomeScreen).evaluate().isNotEmpty;
    // Finance owns its own adaptive shell inside SGI and hides the host
    // navigation chrome, so wait for its shell instead of the old nav bar.
    final navReady =
        find.byType(FinanceScreen).evaluate().isNotEmpty ||
        find.byType(BottomNavigationBar).evaluate().isNotEmpty ||
        find.byType(NavigationSidebar).evaluate().isNotEmpty;
    if (home && navReady) {
      final context = tester.element(find.byType(HomeScreen));
      final loaded = context.read<FinanceProvider>().isLoaded;
      if (loaded) {
        // loadTransactions sets isLoaded before finishing category
        // localization and recurring materialization; give those real async
        // steps time to land and notify the tree before capturing.
        for (var j = 0; j < 20; j++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 60));
          _collectRenderErrors(tester);
        }
        return;
      }
    }
  }
  // ignore: avoid_print
  print('warning: home shell or finance provider never appeared');
}

Future<void> _pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    _collectRenderErrors(tester);
  }
}

void _collectRenderErrors(WidgetTester tester) {
  Object? error;
  while ((error = tester.takeException()) != null) {
    _renderErrors.add(error.toString());
  }
}

void _writeRenderErrorReport(String screen) {
  final file = File('$kOutDir/render_errors.txt');
  final buffer = StringBuffer()
    ..writeln('# $screen')
    ..writeln(_renderErrors.isEmpty ? 'no framework errors' : '');
  for (final error in _renderErrors) {
    buffer.writeln('- ${error.replaceAll('\n', ' ')}');
  }
  buffer.writeln();
  file.writeAsStringSync(buffer.toString(), mode: FileMode.append);
}

bool get _hasLayoutErrors =>
    _renderErrors.any((error) => !error.contains('MissingPluginException'));

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(kShotKey),
    );
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) return;
    final file = File('$kOutDir${Platform.pathSeparator}$name.png');
    file.writeAsBytesSync(data.buffer.asUint8List());
    // ignore: avoid_print
    print('captured: ${file.path}');
  });
}
