// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/result.dart';
import '../l10n/app_localizations.dart';
import '../models/finance_asset.dart';
import '../models/finance_category_model.dart';
import '../models/finance_transaction.dart';
import '../models/monthly_budget.dart';
import '../models/patrimony_snapshot.dart';
import '../models/recurring_transaction.dart';
import '../models/recurrence_rule.dart' show RecurrenceRule;
import '../services/interfaces/storage_service_interface.dart';
import '../utils/debouncer.dart';
import '../utils/localization.dart';
import '../utils/haptic_helper.dart';
import '../utils/load_guard.dart';
import '../utils/logging.dart';
import '../utils/save_guard.dart';
import '../utils/notification_service_v2.dart';
import '../features/finance/domain/calculators/finance_metrics.dart';
import '../features/finance/domain/calculators/patrimony_calculator.dart';
import '../features/finance/domain/policies/transaction_query.dart';
import '../features/finance/domain/value_objects/finance_period.dart';
import '../features/finance/domain/value_objects/money.dart';
import '../features/finance/data/category_defaults.dart';
import '../features/finance/data/finance_import_parser.dart';
import '../features/finance/data/migrations/finance_category_migration.dart';
import '../features/finance/data/repositories/finance_repository.dart';

class FinanceProvider extends ChangeNotifier with LoadGuard {
  final FinanceRepository _repository;
  final Future<void> Function()? _beforeCategoryMigration;
  List<UnresolvedCategoryReference> _categoryIssues = const [];
  bool _categoryMigrationDeferred = false;
  List<FinanceTransaction> _transactions = [];
  List<FinanceCategoryModel> _categories = [];
  List<MonthlyBudget> _budgets = [];
  List<RecurringTransaction> _recurring = [];
  List<FinanceAsset> _assets = [];
  PatrimonySnapshot? _patrimonySnapshot;
  final _uuid = const Uuid();
  final DateTime Function() _now;
  static const int _maxBackfillOccurrences = 1000;
  bool _isLoaded = false;
  bool _loadFailed = false;
  Future<void>? _loadInFlight;
  Future<void> _materializeTail = Future<void>.value();
  final _saveDebouncer = Debouncer(delay: const Duration(milliseconds: 100));
  Timer? _dayRolloverTimer;

  bool _dirtyTransactions = false;
  bool _dirtyCategories = false;
  bool _dirtyBudgets = false;
  bool _dirtyRecurring = false;
  bool _dirtyAssets = false;
  bool _dirtyPatrimony = false;

  FinanceProvider({
    required IStorageService storage,
    DateTime Function()? clock,
    Future<void> Function()? beforeCategoryMigration,
  }) : _repository = FinanceRepository(storage),
       _beforeCategoryMigration = beforeCategoryMigration,
       _now = clock ?? DateTime.now;

  List<FinanceTransaction> get transactions => _transactions;
  List<FinanceCategoryModel> get categories => _categories;
  List<MonthlyBudget> get budgets => _budgets;
  List<RecurringTransaction> get recurringTransactions => _recurring;
  List<FinanceAsset> get assets => _assets;

  /// Legacy category references that could not be resolved unambiguously.
  /// They are kept with their legacy name and surfaced for manual resolution.
  List<UnresolvedCategoryReference> get categoryIssues =>
      List.unmodifiable(_categoryIssues);

  /// True when the migration was needed but the safety backup could not be
  /// created, so legacy documents were left untouched.
  bool get categoryMigrationDeferred => _categoryMigrationDeferred;

  bool get isLoading => !_isLoaded && !_loadFailed;

  /// Everything the user owns, added up. Money is stored as cents-rounded
  /// doubles, so the total is rounded once at the end, not per item.
  double get totalPatrimony => PatrimonyCalculator.declaredTotal(_assets);

  /// The point the declared holdings describe. Movements before it are
  /// considered part of those balances and are not added again.
  DateTime get patrimonyValuedAt => _patrimonySnapshot?.valuedAt ?? _now();

  /// Net income minus expenses strictly after [patrimonyValuedAt].
  double get patrimonyNetFlowSinceValuation =>
      PatrimonyCalculator.netFlowBetween(
        _transactions,
        patrimonyValuedAt,
        _now(),
      );

  /// Declared holdings plus the movements recorded after the valuation.
  double get currentPatrimony =>
      Money.roundToCents(totalPatrimony + patrimonyNetFlowSinceValuation);

  /// Movements that explain the difference between the declared and current
  /// total. Future-dated transactions are excluded until their date arrives.
  Iterable<FinanceTransaction> get transactionsSincePatrimonyValuation {
    final valuedAt = patrimonyValuedAt;
    final now = _now();
    return _transactions.where(
      (transaction) =>
          transaction.date.isAfter(valuedAt) && !transaction.date.isAfter(now),
    );
  }

  Map<String, double> patrimonyIncomeByCategory() =>
      incomeByCategory(transactionsSincePatrimonyValuation);

  Map<String, double> patrimonyExpensesByCategory() =>
      expensesByCategory(transactionsSincePatrimonyValuation);

  /// Twelve monthly points ending today. Each point is the declared total plus
  /// the flow between the valuation and that month end. Months before the
  /// valuation subtract the flows already reflected in the declared balances,
  /// so the line starts from an estimate instead of duplicating them.
  List<({DateTime month, double total})> patrimonyHistory({int months = 12}) {
    return PatrimonyCalculator.history(
      assets: _assets,
      transactions: _transactions,
      snapshot: _patrimonySnapshot,
      now: _now(),
      months: months,
    );
  }

  bool get isLoaded => _isLoaded;
  bool get loadFailed => _loadFailed;

  List<FinanceCategoryModel> get incomeCategories =>
      _categories.where((c) => c.type == TransactionType.income).toList();

  List<FinanceCategoryModel> get expenseCategories =>
      _categories.where((c) => c.type == TransactionType.expense).toList();

  FinanceCategoryModel? getCategoryByName(String name) {
    final matches = _categories.where((c) => c.name == name).toList();
    return matches.isEmpty ? null : matches.first;
  }

  FinanceCategoryModel? categoryById(String? id) {
    if (id == null) return null;
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  /// Resolves a transaction's category by stable id first, then by a unique
  /// legacy name. Returns null when the legacy name is ambiguous or missing.
  FinanceCategoryModel? categoryForTransaction(FinanceTransaction transaction) {
    final byId = categoryById(transaction.categoryId);
    if (byId != null) return byId;
    final matches = _categories
        .where((c) => c.name == transaction.category)
        .toList();
    return matches.length == 1 ? matches.single : null;
  }

  FinanceCategoryModel? categoryForRecurring(RecurringTransaction rule) {
    final byId = categoryById(rule.categoryId);
    if (byId != null) return byId;
    final matches = _categories.where((c) => c.name == rule.category).toList();
    return matches.length == 1 ? matches.single : null;
  }

  FinanceTransaction? getTransactionById(String id) {
    try {
      return _transactions.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  List<FinanceTransaction> getTransactionsForMonth(int year, int month) =>
      _periodTransactions(FinancePeriod.month(year, month));

  List<FinanceTransaction> getTransactionsForYear(int year) =>
      _periodTransactions(FinancePeriod.year(year));

  List<FinanceTransaction> getTransactionsForDay(DateTime day) =>
      _periodTransactions(FinancePeriod.day(day));

  List<FinanceTransaction> transactionsForPeriod(FinancePeriod period) =>
      _periodTransactions(period);

  List<FinanceTransaction> _periodTransactions(FinancePeriod period) {
    final result = period
        .whereInPeriod(_transactions, (transaction) => transaction.date)
        .toList();
    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  List<FinanceTransaction> filterTransactions(
    List<FinanceTransaction> source, {
    String searchQuery = '',
    TransactionType? typeFilter,
    Set<String> categoryFilters = const {},
    Set<String> categoryIdFilters = const {},
    DateTime? startDate,
    DateTime? endDate,
    bool favoritesOnly = false,
  }) {
    return TransactionQuery(
      searchQuery: searchQuery,
      typeFilter: typeFilter,
      categoryFilters: categoryFilters,
      categoryIdFilters: categoryIdFilters,
      startDate: startDate,
      endDate: endDate,
      favoritesOnly: favoritesOnly,
    ).apply(source);
  }

  double getTotalIncome(List<FinanceTransaction> items) =>
      FinanceMetrics.totalIncome(items);

  double getTotalExpenses(List<FinanceTransaction> items) =>
      FinanceMetrics.totalExpenses(items);

  double getBalance(List<FinanceTransaction> items) =>
      FinanceMetrics.balance(items);

  /// Money is stored as doubles, so 0.1 + 0.1 + 0.1 is 0.30000000000000004.
  /// Compare rounded cents at the budget boundary instead of the raw values.
  static bool exceedsLimit(double actual, double limit) =>
      Money.centsFrom(actual) > Money.centsFrom(limit);

  double get allTimeBalance => getBalance(_transactions);

  Map<int, double> getMonthlyTotals(
    int year, {
    required TransactionType type,
  }) => FinanceMetrics.monthlyTotals(_transactions, year, type: type);

  /// Savings rate of the given transactions, or null when there is no income
  /// to compare against (the UI must show a neutral state instead of 0 %).
  double? getSavingsRateFor(List<FinanceTransaction> items) =>
      FinanceMetrics.totals(items).savingsRate;

  Map<int, double> getMonthlyBalance(int year) =>
      FinanceMetrics.monthlyBalance(_transactions, year);

  /// Expense total per category, shared by the pie chart, the budget card and
  /// the category-limit editor so three screens cannot group the same month
  /// differently.
  Map<String, double> expensesByCategory(
    Iterable<FinanceTransaction> transactions,
  ) =>
      FinanceMetrics.sumByCategory(transactions, type: TransactionType.expense);

  Map<String, double> expensesByCategoryId(
    Iterable<FinanceTransaction> transactions,
  ) => FinanceMetrics.sumByCategory(
    transactions,
    type: TransactionType.expense,
    keyOf: (transaction) {
      final category = categoryForTransaction(transaction);
      return category?.id ?? transaction.category;
    },
  );

  Map<String, double> incomeByCategory(
    Iterable<FinanceTransaction> transactions,
  ) => FinanceMetrics.sumByCategory(transactions, type: TransactionType.income);

  /// Spending attributed to [category] using the stable id first, falling back
  /// to unresolved legacy names of the same category.
  double expenseForCategory(
    Iterable<FinanceTransaction> transactions,
    FinanceCategoryModel category,
  ) {
    var cents = 0;
    for (final transaction in transactions) {
      if (transaction.type != TransactionType.expense) continue;
      final matches =
          transaction.categoryId == category.id ||
          (transaction.categoryId == null &&
              transaction.category == category.name);
      if (matches) cents += Money.centsFrom(transaction.amount);
    }
    return Money.roundToCents(cents / 100);
  }

  double? categoryLimitFor(
    MonthlyBudget? budget,
    FinanceCategoryModel category,
  ) {
    if (budget == null) return null;
    final byId = budget.categoryLimitsById[category.id];
    if (byId != null && byId > 0) return byId;
    // Legacy fallback only applies while the category is not represented by id.
    final legacy = budget.categoryLimits[category.name];
    if (legacy != null && legacy > 0) return legacy;
    return null;
  }

  FinanceCategoryModel? _resolveCategory({
    String? categoryId,
    required String name,
    required TransactionType type,
  }) {
    final byId = categoryById(categoryId);
    if (byId != null) return byId;
    final matches = _categories
        .where((c) => c.name == name && c.type == type)
        .toList();
    if (matches.length == 1) return matches.single;
    final byName = _categories.where((c) => c.name == name).toList();
    return byName.length == 1 ? byName.single : null;
  }

  MonthlyBudget? getBudgetForMonth(int year, int month) {
    try {
      return _budgets.firstWhere((b) => b.year == year && b.month == month);
    } catch (_) {
      return null;
    }
  }

  Future<void> loadTransactions({bool force = false}) {
    if (_isLoaded && !force) return Future<void>.value();
    if (!force) {
      final inFlight = _loadInFlight;
      if (inFlight != null) return inFlight;
    }
    final generation = beginLoad();
    late final Future<void> result;
    result = _loadTransactionsInternal(generation).whenComplete(() {
      if (identical(_loadInFlight, result)) _loadInFlight = null;
    });
    _loadInFlight = result;
    return result;
  }

  Future<void> _loadTransactionsInternal(int generation) async {
    try {
      await _loadFromStorage(generation);
      if (!isCurrentLoad(generation)) return;
      _loadFailed = false;
      AppLogger().info(
        'FinanceProvider: loaded ${_transactions.length} transactions',
        category: LogCategory.provider,
      );
    } catch (e, st) {
      if (!isCurrentLoad(generation)) return;
      // A failed reload must not leave the previous list usable: the next
      // whole-list save would write it over the store that failed to load.
      _isLoaded = false;
      _loadFailed = true;
      AppLogger().error(
        'FinanceProvider: load failed',
        error: e,
        stack: st,
        category: LogCategory.provider,
      );
    }
    if (isCurrentLoad(generation)) notifyListeners();
  }

  Future<void> _loadFromStorage(int generation) async {
    final transactions = await _repository.loadTransactions();
    // Categories are read on every load, not once per session: a restore or a
    // full delete replaces the stored documents while the provider stays alive.
    var categories = await _repository.loadCategories();
    if (!isCurrentLoad(generation)) return;
    if (categories.isEmpty) {
      categories = FinanceCategoryDefaults.localizedDefaults(
        currentLocalizations(),
      );
      await _repository.saveCategories(categories);
    }
    final budgets = await _repository.loadBudgets();
    final recurring = await _repository.loadRecurring();
    final assets = await _repository.loadAssets();
    final snapshot = await _repository.loadPatrimonySnapshot();
    if (!isCurrentLoad(generation)) return;
    _transactions = transactions;
    _categories = categories;
    _budgets = budgets;
    _recurring = recurring;
    _assets = assets;
    _patrimonySnapshot = snapshot;
    if (_patrimonySnapshot == null) {
      // Existing holdings become the first valuation so the movements already
      // reflected in their balances are not counted a second time.
      _patrimonySnapshot = _newPatrimonySnapshot(_initialValuation(assets));
      _dirtyPatrimony = true;
    }
    _isLoaded = true;
    await _runCategoryMigration(generation);
    await _localizeDefaultCategories();
    if (!isCurrentLoad(generation)) return;
    _categoryIssues = _auditCategoryIssues();
    await _materializeRecurring();
    _scheduleDayRollover();
    if (_dirtyPatrimony) _scheduleSave();
  }

  /// Version 2 category identity migration. Applies only after the optional
  /// safety backup succeeds and writes the three affected collections with
  /// rollback; repeated runs are idempotent.
  Future<void> _runCategoryMigration(int generation) async {
    final result = FinanceCategoryMigration.migrate(
      categories: _categories,
      transactions: _transactions,
      recurring: _recurring,
      budgets: _budgets,
    );
    if (!result.changed) {
      _categoryIssues = result.issues;
      _categoryMigrationDeferred = false;
      return;
    }
    if (_beforeCategoryMigration != null) {
      try {
        await _beforeCategoryMigration();
      } catch (error, stack) {
        _categoryMigrationDeferred = true;
        _categoryIssues = result.issues;
        AppLogger().warning(
          'FinanceProvider: category migration deferred because the safety backup failed',
          category: LogCategory.provider,
          zone: LogZone.finance,
          error: error,
          stack: stack,
        );
        return;
      }
    }
    if (!isCurrentLoad(generation)) return;
    final originalTransactions = _transactions;
    final originalRecurring = _recurring;
    final originalBudgets = _budgets;
    var savedTransactions = false;
    var savedRecurring = false;
    var savedBudgets = false;
    try {
      await _repository.saveTransactions(result.transactions);
      savedTransactions = true;
      await _repository.saveRecurring(result.recurring);
      savedRecurring = true;
      await _repository.saveBudgets(result.budgets);
      savedBudgets = true;
      if (!isCurrentLoad(generation)) return;
      _transactions = result.transactions;
      _recurring = result.recurring;
      _budgets = result.budgets;
      _categoryIssues = result.issues;
      _categoryMigrationDeferred = false;
      AppLogger().info(
        'FinanceProvider: categoryId migration completed',
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
    } catch (error, stack) {
      // Restore any collection already written so a failed migration never
      // leaves half-migrated documents.
      try {
        if (savedBudgets) await _repository.saveBudgets(originalBudgets);
        if (savedRecurring) await _repository.saveRecurring(originalRecurring);
        if (savedTransactions) {
          await _repository.saveTransactions(originalTransactions);
        }
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: category migration rollback failed',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      _categoryIssues = result.issues;
      AppLogger().error(
        'FinanceProvider: categoryId migration could not be persisted',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
    }
  }

  List<UnresolvedCategoryReference> _auditCategoryIssues() {
    try {
      return FinanceCategoryMigration.audit(
        categories: _categories,
        transactions: _transactions,
        recurring: _recurring,
        budgets: _budgets,
      ).issues;
    } catch (_) {
      return const [];
    }
  }

  DateTime _initialValuation(List<FinanceAsset> assets) {
    if (assets.isEmpty) return _now();
    var latest = assets.first.updatedAt;
    for (final asset in assets.skip(1)) {
      if (asset.updatedAt.isAfter(latest)) latest = asset.updatedAt;
    }
    return latest;
  }

  PatrimonySnapshot _newPatrimonySnapshot(DateTime valuedAt) {
    final now = _now();
    return PatrimonySnapshot(
      id: 'patrimony',
      valuedAt: valuedAt,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Built-in categories saved by an older build carry Spanish names. Rename
  /// only names that still match a built-in default and carry the change into
  /// transactions, recurring rules and monthly budget limits.
  Future<void> _localizeDefaultCategories() async {
    final l10n = currentLocalizations();
    final en = lookupAppLocalizations(const Locale('en'));
    final es = lookupAppLocalizations(const Locale('es'));
    final renames = <String, String>{};
    _categories = _categories.map((category) {
      final target = FinanceCategoryDefaults.localizedDefaultCategoryName(
        category.id,
        l10n,
      );
      final english = FinanceCategoryDefaults.localizedDefaultCategoryName(
        category.id,
        en,
      );
      final spanish = FinanceCategoryDefaults.localizedDefaultCategoryName(
        category.id,
        es,
      );
      if (target != null &&
          category.name != target &&
          (category.name == english || category.name == spanish)) {
        renames[category.name] = target;
        return category.copyWith(name: target);
      }
      return category;
    }).toList();
    if (renames.isEmpty) return;

    _transactions = _transactions.map((transaction) {
      final target = renames[transaction.category];
      return target == null
          ? transaction
          : transaction.copyWith(category: target);
    }).toList();
    _recurring = _recurring.map((rule) {
      final target = renames[rule.category];
      return target == null ? rule : rule.copyWith(category: target);
    }).toList();
    _budgets = _budgets.map((budget) {
      var limits = budget.categoryLimits;
      var changed = false;
      for (final rename in renames.entries) {
        if (!limits.containsKey(rename.key)) continue;
        limits = Map<String, double>.from(limits);
        final value = limits.remove(rename.key)!;
        limits.putIfAbsent(rename.value, () => value);
        changed = true;
      }
      return changed ? budget.copyWith(categoryLimits: limits) : budget;
    }).toList();
    for (final rename in renames.entries) {
      await _renameTrashFinanceCategory(rename.key, rename.value);
    }
    _dirtyCategories = true;
    _dirtyTransactions = true;
    _dirtyRecurring = true;
    _dirtyBudgets = true;
    _scheduleSave();
  }

  /// Category names are stored on each transaction, including the recoverable
  /// copies in the trash. Keep those copies in step when a category is renamed
  /// so restoring one cannot bring back a name the UI no longer offers.
  Future<void> _renameTrashFinanceCategory(
    String oldName,
    String newName,
  ) async {
    try {
      final trash = await _repository.loadTrashTransactions();
      var changed = false;
      final renamed = trash.map((transaction) {
        if (transaction.category != oldName) return transaction;
        changed = true;
        return transaction.copyWith(category: newName);
      }).toList();
      if (changed) {
        await _repository.saveTrashTransactions(renamed);
      }
    } catch (error, stack) {
      // The active rename already succeeded. A stale trash copy is recoverable
      // and must not turn a successful rename into a failed edit.
      AppLogger().warning(
        'FinanceProvider: could not rename the category in the trash',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
    }
  }

  Future<bool> _materializeRecurring() {
    // Two callers can arrive together (resume and the midnight timer, or a new
    // rule while the background refresh is reading the trash). Serialise them:
    // both would otherwise build the same missing-day set and insert the same
    // occurrence twice.
    final result = _materializeTail.then((_) => _materializeRecurringOnce());
    _materializeTail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> _materializeRecurringOnce() async {
    if (_recurring.isEmpty) return false;
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    var materialized = false;
    var addedTransaction = false;
    // Building the keys once keeps a long-overdue series linear instead of
    // scanning the whole transaction list for every missing day.
    final existingDays = <String>{
      for (final transaction in _transactions)
        if (transaction.recurrenceId != null)
          _recurringDayKey(transaction.recurrenceId!, transaction.date),
    };
    // Deleted occurrences still count: they live in the trash, and without
    // their day keys the next midnight run would recreate an entry the user
    // removed (the same rule _nextOccurrenceForSchedule already applies when
    // a rule is rescheduled).
    try {
      final trash = await _repository.loadTrashTransactions();
      for (final transaction in trash) {
        if (transaction.recurrenceId != null) {
          existingDays.add(
            _recurringDayKey(transaction.recurrenceId!, transaction.date),
          );
        }
      }
    } catch (error, stack) {
      // Best effort: if the trash cannot be read the worst case is the old
      // behavior (one deleted occurrence recreated at the next run).
      AppLogger().warning(
        'FinanceProvider: could not read the trash while materializing recurring rules',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
    }

    for (var i = 0; i < _recurring.length; i++) {
      final rule = _recurring[i];
      if (!rule.isActive) continue;
      var cursor = rule.nextOccurrence;
      var created = 0;
      final ruleAddedIds = <String>[];
      FinanceTransaction buildTransaction(DateTime date) => FinanceTransaction(
        id: _uuid.v4(),
        amount: rule.amount,
        type: rule.type,
        category: rule.category,
        categoryId: rule.categoryId,
        description: rule.description,
        date: date,
        notes: rule.notes,
        recurrenceId: rule.id,
        createdAt: now,
        updatedAt: now,
      );
      while (_isOnOrBeforeDay(cursor, today)) {
        if (rule.endDate != null &&
            _dayOnly(cursor).isAfter(_dayOnly(rule.endDate!))) {
          break;
        }
        // A previous run may have committed the transactions but not the
        // advanced nextOccurrence. Skip dates that already exist instead of
        // creating the same rent/salary entry twice.
        final dayKey = _recurringDayKey(rule.id, cursor);
        String? createdId;
        if (!existingDays.contains(dayKey)) {
          existingDays.add(dayKey);
          final transaction = buildTransaction(cursor);
          createdId = transaction.id;
          ruleAddedIds.add(transaction.id);
          _transactions.add(transaction);
          addedTransaction = true;
        }
        if (created >= _maxBackfillOccurrences) {
          // Do not turn a very old rule into thousands of rows on every load.
          // Drop everything created for this rule in this run, but keep
          // today's occurrence if it already exists or the rule lands on it.
          final keepToday = createdId != null && _isSameDay(cursor, today);
          if (ruleAddedIds.isNotEmpty) {
            final dropped = ruleAddedIds
                .where((id) => !keepToday || id != createdId)
                .toSet();
            _transactions.removeWhere((t) => dropped.contains(t.id));
          }
          // Resume at the next scheduled occurrence after today. Moving the
          // cursor to `today` would invent a row when today is not an
          // occurrence and would slide a weekly series to a new weekday.
          var nextCursor = rule.advanceFrom(cursor, anchor: rule.startDate);
          while (_isOnOrBeforeDay(nextCursor, today)) {
            if (_isSameDay(nextCursor, today)) {
              final dayKey = _recurringDayKey(rule.id, nextCursor);
              final withinEnd =
                  rule.endDate == null ||
                  !_dayOnly(nextCursor).isAfter(_dayOnly(rule.endDate!));
              if (withinEnd && !existingDays.contains(dayKey)) {
                existingDays.add(dayKey);
                _transactions.add(buildTransaction(nextCursor));
                addedTransaction = true;
              }
            }
            cursor = nextCursor;
            nextCursor = rule.advanceFrom(cursor, anchor: rule.startDate);
          }
          cursor = nextCursor;
          materialized = true;
          AppLogger().warning(
            'FinanceProvider: capped recurring backfill at '
            '$_maxBackfillOccurrences occurrences for ${rule.id}',
            category: LogCategory.provider,
            zone: LogZone.finance,
          );
          break;
        }
        cursor = rule.advanceFrom(cursor, anchor: rule.startDate);
        created++;
        materialized = true;
      }
      final finished =
          rule.endDate != null &&
          _dayOnly(cursor).isAfter(_dayOnly(rule.endDate!));
      if (created > 0 || (finished && rule.isActive)) {
        _recurring[i] = rule.copyWith(
          nextOccurrence: cursor,
          isActive: finished ? false : rule.isActive,
        );
        materialized = true;
      }
    }

    if (materialized) {
      _dirtyRecurring = true;
      if (addedTransaction) _dirtyTransactions = true;
      _scheduleSave();
    }
    return materialized;
  }

  /// Re-runs the recurring rules after midnight or after the app returns to
  /// the foreground, so a long-running session still creates today's entries.
  Future<void> refreshRecurring() async {
    if (!_isLoaded) return;
    final changed = await _materializeRecurring();
    if (changed) notifyListeners();
  }

  void _scheduleDayRollover() {
    _dayRolloverTimer?.cancel();
    final now = _now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _dayRolloverTimer = Timer(nextMidnight.difference(now), () async {
      await refreshRecurring();
      _scheduleDayRollover();
    });
  }

  static DateTime _dayOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  static bool _isOnOrBeforeDay(DateTime value, DateTime day) =>
      !_dayOnly(value).isAfter(_dayOnly(day));

  String _recurringDayKey(String ruleId, DateTime date) =>
      '$ruleId\u0000${date.year}-${date.month}-${date.day}';

  /// When the cadence changes, the stored `nextOccurrence` was calculated with
  /// the old rule and can be months or years away. Resume from the last
  /// occurrence already materialized so the new cadence applies immediately.
  ///
  /// Occurrences the user deleted (they live in the trash) count too:
  /// resuming from the last live one would silently recreate them.
  Future<DateTime> _nextOccurrenceForSchedule(RecurringTransaction rule) async {
    DateTime? latest;
    for (final transaction in _transactions) {
      if (transaction.recurrenceId != rule.id) continue;
      if (latest == null || transaction.date.isAfter(latest)) {
        latest = transaction.date;
      }
    }
    try {
      final trash = await _repository.loadTrashTransactions();
      for (final transaction in trash) {
        if (transaction.recurrenceId != rule.id) continue;
        if (latest == null || transaction.date.isAfter(latest)) {
          latest = transaction.date;
        }
      }
    } catch (error, stack) {
      AppLogger().warning(
        'FinanceProvider: could not read trash while rescheduling a recurring rule',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
    }
    if (latest == null || latest.isBefore(rule.startDate)) {
      return rule.startDate;
    }
    return rule.advanceFrom(latest, anchor: rule.startDate);
  }

  void _scheduleSave() {
    _saveDebouncer.call(() async {
      // The lists are saved whole: persisting them before they were read
      // would delete every stored document of these types. The check runs
      // when the debounced save fires, not when it is scheduled, and the
      // dirty flags below are left untouched so a later save still picks
      // the changes up.
      if (!await maySave(who: 'FinanceProvider', isLoaded: _isLoaded)) return;
      final saveTx = _dirtyTransactions;
      final saveCategories = _dirtyCategories;
      final saveBudgets = _dirtyBudgets;
      final saveRecurring = _dirtyRecurring;
      final saveAssets = _dirtyAssets;
      final savePatrimony = _dirtyPatrimony;
      _dirtyTransactions = false;
      _dirtyCategories = false;
      _dirtyBudgets = false;
      _dirtyRecurring = false;
      _dirtyAssets = false;
      _dirtyPatrimony = false;
      try {
        if (saveTx) await _repository.saveTransactions(_transactions);
        if (saveCategories) await _repository.saveCategories(_categories);
        if (saveBudgets) await _repository.saveBudgets(_budgets);
        if (saveRecurring) {
          await _repository.saveRecurring(_recurring);
        }
        if (saveAssets) await _repository.saveAssets(_assets);
        final snapshot = _patrimonySnapshot;
        if (savePatrimony && snapshot != null) {
          await _repository.savePatrimonySnapshot(snapshot);
        }
      } catch (_) {
        // A later write may fail after an earlier collection has already been
        // committed. Keep every requested collection dirty so retrying flush
        // reconciles the full finance snapshot instead of silently losing the
        // writes that followed the first failure.
        _dirtyTransactions = _dirtyTransactions || saveTx;
        _dirtyCategories = _dirtyCategories || saveCategories;
        _dirtyBudgets = _dirtyBudgets || saveBudgets;
        _dirtyRecurring = _dirtyRecurring || saveRecurring;
        _dirtyAssets = _dirtyAssets || saveAssets;
        _dirtyPatrimony = _dirtyPatrimony || savePatrimony;
        rethrow;
      }
    });
  }

  void _notifyTransactionsChanged() {
    _dirtyTransactions = true;
    _categoryIssues = _auditCategoryIssues();
    notifyListeners();
    _scheduleSave();
  }

  void _notifyCategoriesChanged() {
    _dirtyCategories = true;
    _categoryIssues = _auditCategoryIssues();
    notifyListeners();
    _scheduleSave();
  }

  void _notifyBudgetsChanged() {
    _dirtyBudgets = true;
    _categoryIssues = _auditCategoryIssues();
    notifyListeners();
    _scheduleSave();
  }

  void _notifyRecurringChanged() {
    _dirtyRecurring = true;
    _categoryIssues = _auditCategoryIssues();
    notifyListeners();
    _scheduleSave();
  }

  void _notifyAssetsChanged() {
    _dirtyAssets = true;
    notifyListeners();
    _scheduleSave();
  }

  /// Money is stored as doubles, so every write point normalizes to cents.
  /// Without this, 0.1 + 0.1 + 0.1 becomes 0.30000000000000004 in the ledger.
  static double _roundToCents(double value) => Money.roundToCents(value);

  Future<Result<FinanceTransaction>> addTransaction({
    required double amount,
    required TransactionType type,
    String category = 'Otro gasto',
    String? categoryId,
    String description = '',
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    bool isFavorite = false,
  }) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    try {
      final now = DateTime.now();
      final resolved = _resolveCategory(
        categoryId: categoryId,
        name: category,
        type: type,
      );
      final transaction = FinanceTransaction(
        id: _uuid.v4(),
        amount: _roundToCents(amount),
        type: type,
        category: resolved?.name ?? category,
        categoryId: resolved?.id ?? categoryId,
        description: description,
        date: date,
        notes: notes,
        tags: List<String>.from(tags),
        isFavorite: isFavorite,
        createdAt: now,
        updatedAt: now,
      );
      _transactions.add(transaction);
      _notifyTransactionsChanged();
      try {
        await _saveDebouncer.flush();
      } catch (error, stack) {
        _transactions.removeWhere((item) => item.id == transaction.id);
        _notifyTransactionsChanged();
        try {
          await _saveDebouncer.flush();
        } catch (_) {
          // The rollback write can fail too; the provider stays dirty and the
          // next save retries the full snapshot.
        }
        final failure = AppException(
          message: currentLocalizations().notificationErrorTransactionCreate,
          code: 'ADD_TRANSACTION',
          stackTrace: stack,
        );
        failure.log();
        AppLogger().error(
          'FinanceProvider: transaction create failed',
          error: error,
          stack: stack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
        showErrorDialog(failure.message);
        return Result.failure(failure);
      }
      HapticHelper.light();
      return Result.success(transaction);
    } catch (e, s) {
      final error = AppException(
        message: currentLocalizations().notificationErrorTransactionCreate,
        code: 'ADD_TRANSACTION',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  /// Adds a validated batch with a single save, creating any category name
  /// that does not exist yet. On failure both lists and storage roll back.
  Future<Result<int>> importTransactions(List<FinanceImportRow> rows) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    if (rows.isEmpty) {
      return Result.failure(
        AppException(
          message: currentLocalizations().financeImportNoValidRows,
          code: 'IMPORT_EMPTY',
        ),
      );
    }
    final previousTransactions = List<FinanceTransaction>.from(_transactions);
    final previousCategories = List<FinanceCategoryModel>.from(_categories);
    var categoriesChanged = false;
    try {
      final now = _now();
      final created = <FinanceTransaction>[];
      for (final row in rows) {
        final amount = _roundToCents(row.amount);
        if (!amount.isFinite || amount <= 0) continue;
        final type = row.type;
        var categoryName = row.category.trim();
        if (categoryName.isEmpty) {
          categoryName = type == TransactionType.income
              ? currentLocalizations().defaultCategoryOtherIncome
              : currentLocalizations().defaultCategoryOtherExpense;
        }
        var resolved = _resolveCategory(name: categoryName, type: type);
        if (resolved != null && resolved.type != type) resolved = null;
        if (resolved == null) {
          final lower = categoryName.toLowerCase();
          final matches = _categories
              .where(
                (category) =>
                    category.type == type &&
                    category.name.toLowerCase() == lower,
              )
              .toList();
          if (matches.length == 1) resolved = matches.single;
        }
        if (resolved == null) {
          resolved = FinanceCategoryModel(
            id: _uuid.v4(),
            name: categoryName,
            type: type,
            colorValue: type == TransactionType.income
                ? 0xFF22C55E
                : 0xFF6B7280,
            icon: type == TransactionType.income ? 'payments' : 'inventory_2',
            createdAt: now,
            updatedAt: now,
          );
          _categories.add(resolved);
          categoriesChanged = true;
        }
        created.add(
          FinanceTransaction(
            id: _uuid.v4(),
            amount: amount,
            type: type,
            category: resolved.name,
            categoryId: resolved.id,
            description: row.description.trim(),
            date: row.date,
            notes: row.notes.trim(),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      if (created.isEmpty) {
        return Result.failure(
          AppException(
            message: currentLocalizations().financeImportNoValidRows,
            code: 'IMPORT_EMPTY',
          ),
        );
      }
      _transactions.addAll(created);
      _notifyTransactionsChanged();
      if (categoriesChanged) _notifyCategoriesChanged();
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(created.length);
    } catch (error, stack) {
      _transactions = previousTransactions;
      _categories = previousCategories;
      _notifyTransactionsChanged();
      if (categoriesChanged) _notifyCategoriesChanged();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: import rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      AppLogger().error(
        'FinanceProvider: transaction import failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      return Result.failure(
        AppException(
          message: currentLocalizations().financeImportFailed,
          code: 'IMPORT_TRANSACTIONS',
          stackTrace: stack,
        ),
      );
    }
  }

  Future<Result<FinanceTransaction>> updateTransaction(
    FinanceTransaction transaction,
  ) async {
    final index = _transactions.indexWhere((t) => t.id == transaction.id);
    if (index == -1) {
      return Result.failure(
        AppException(message: currentLocalizations().transactionNotFound),
      );
    }
    var normalized = transaction.copyWith(
      amount: _roundToCents(transaction.amount),
    );
    final resolved = normalized.categoryId != null
        ? categoryById(normalized.categoryId)
        : _resolveCategory(name: normalized.category, type: normalized.type);
    if (resolved != null) {
      normalized = normalized.copyWith(
        categoryId: resolved.id,
        category: resolved.name,
      );
    }
    transaction = normalized;

    final previous = _transactions[index];
    _transactions[index] = transaction;
    _notifyTransactionsChanged();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _transactions[index] = previous;
      _notifyTransactionsChanged();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // Keep the rollback dirty for the next save.
      }
      final failure = AppException(
        message: currentLocalizations().notificationErrorTransactionUpdate,
        code: 'UPDATE_TRANSACTION',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'FinanceProvider: transaction update failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }
    return Result.success(transaction);
  }

  Future<bool> deleteTransaction(String transactionId) =>
      deleteTransactions([transactionId]);

  Future<bool> deleteTransactions(Iterable<String> transactionIds) async {
    if (!_isLoaded) return false;
    final ids = transactionIds.toSet();
    final removed = _transactions
        .where((transaction) => ids.contains(transaction.id))
        .toList();
    if (removed.isEmpty) return false;

    final previous = List<FinanceTransaction>.from(_transactions);
    var trashCommitted = false;
    try {
      final trash = List<FinanceTransaction>.from(
        await _repository.loadTrashTransactions(),
      );
      for (final transaction in removed) {
        if (!trash.any((item) => item.id == transaction.id)) {
          // The trash age is measured from updatedAt; stamp the move so an old
          // transaction is not purged immediately.
          trash.add(transaction.copyWith());
        }
      }
      // Persist pending edits before removing anything: a queued full-list save
      // that runs during the trash write would see the removed rows and delete
      // their active documents before the recoverable copies exist.
      await _saveDebouncer.flush();
      _transactions.removeWhere((transaction) => ids.contains(transaction.id));
      notifyListeners();
      // Trash first: it writes the recoverable copy and removes the active
      // documents. Flushing the active list first left a crash window where the
      // transaction was gone from both namespaces.
      await _repository.saveTrashTransactions(trash);
      trashCommitted = true;
      _dirtyTransactions = true;
      _scheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (error, stack) {
        // The rows are already in trash and gone from the active documents;
        // keep the in-memory removal instead of resurrecting them.
        AppLogger().error(
          'FinanceProvider: transaction delete finished but its remaining list could not be saved',
          error: error,
          stack: stack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      if (!trashCommitted) {
        _transactions = previous;
        _notifyTransactionsChanged();
        try {
          await _saveDebouncer.flush();
        } catch (rollbackError, rollbackStack) {
          AppLogger().error(
            'FinanceProvider: transaction delete rollback could not be persisted',
            error: rollbackError,
            stack: rollbackStack,
            category: LogCategory.provider,
            zone: LogZone.finance,
          );
        }
      }
      AppLogger().error(
        'FinanceProvider: transaction delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      AppException(
        message: currentLocalizations().notificationErrorTransactionDelete,
        code: 'DELETE_TRANSACTION',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorTransactionDelete,
      );
      return false;
    }
  }

  Future<bool> restoreTransaction(FinanceTransaction transaction) =>
      restoreTransactions([transaction]);

  Future<bool> restoreTransactions(
    Iterable<FinanceTransaction> transactions,
  ) async {
    if (!_isLoaded) return false;
    final additions = transactions
        .where(
          (transaction) =>
              !_transactions.any((existing) => existing.id == transaction.id),
        )
        .map((transaction) {
          if (transaction.categoryId != null) return transaction;
          final resolved = _resolveCategory(
            name: transaction.category,
            type: transaction.type,
          );
          return resolved == null
              ? transaction
              : transaction.copyWith(
                  categoryId: resolved.id,
                  category: resolved.name,
                );
        })
        .toList();
    if (additions.isEmpty) return true;
    try {
      for (final transaction in additions) {
        await _repository.restoreFromTrash(transaction.id);
      }
      _transactions.addAll(additions);
      _notifyTransactionsChanged();
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      final restoredIds = additions.map((item) => item.id).toSet();
      _transactions.removeWhere((item) => restoredIds.contains(item.id));
      _notifyTransactionsChanged();
      // The active write failed, so put the records back in the trash instead
      // of leaving them only in memory.
      try {
        final trash = List<FinanceTransaction>.from(
          await _repository.loadTrashTransactions(),
        );
        for (final transaction in additions) {
          if (!trash.any((item) => item.id == transaction.id)) {
            trash.add(transaction.copyWith());
          }
        }
        await _repository.saveTrashTransactions(trash);
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: transaction restore rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      AppLogger().error(
        'FinanceProvider: transaction restore failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      AppException(
        message: currentLocalizations().notificationErrorTransactionRestore,
        code: 'RESTORE_TRANSACTION',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorTransactionRestore,
      );
      return false;
    }
  }

  Future<bool> permanentDeleteTransaction(String transactionId) async {
    try {
      await _repository.deleteTrashDocument(transactionId);
      return true;
    } catch (error, stack) {
      AppLogger().error(
        'FinanceProvider: permanent transaction deletion failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      showErrorDialog(
        currentLocalizations().notificationErrorTransactionDelete,
      );
      return false;
    }
  }

  Result<FinanceTransaction> duplicateTransaction(String transactionId) {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    try {
      final index = _transactions.indexWhere((t) => t.id == transactionId);
      if (index == -1) {
        return Result.failure(
          AppException(message: currentLocalizations().transactionNotFound),
        );
      }
      final original = _transactions[index];
      final now = DateTime.now();
      final copy = FinanceTransaction(
        id: _uuid.v4(),
        amount: original.amount,
        type: original.type,
        category: original.category,
        categoryId: original.categoryId,
        description: original.description,
        // Keep the original's date: a duplicate made to correct an old entry
        // must stay in the month view the user is looking at.
        date: original.date,
        notes: original.notes,
        tags: original.tags,
        isFavorite: original.isFavorite,
        createdAt: now,
        updatedAt: now,
      );
      _transactions.add(copy);
      _notifyTransactionsChanged();
      HapticHelper.light();
      return Result.success(copy);
    } catch (e, s) {
      final error = AppException(
        message: currentLocalizations().notificationErrorTransactionDuplicate,
        code: 'DUPLICATE_TRANSACTION',
        stackTrace: s,
      );
      error.log();
      return Result.failure(error);
    }
  }

  Future<void> toggleFavorite(String transactionId) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) return;
    try {
      final index = _transactions.indexWhere((t) => t.id == transactionId);
      if (index != -1) {
        final tx = _transactions[index];
        _transactions[index] = tx.copyWith(isFavorite: !tx.isFavorite);
        _notifyTransactionsChanged();
        HapticHelper.selection();
      }
    } catch (e, s) {
      AppException(
        message: currentLocalizations().notificationErrorTransactionFavorite,
        code: 'TOGGLE_FAVORITE_TRANSACTION',
        stackTrace: s,
      ).log();
    }
  }

  Future<bool> addCategory(FinanceCategoryModel category) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final previous = List<FinanceCategoryModel>.from(_categories);
    _categories.add(category);
    _notifyCategoriesChanged();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _categories = previous;
      _notifyCategoriesChanged();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // Keep the rollback queued for the next save.
      }
      AppLogger().error(
        'FinanceProvider: category creation could not be persisted',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
      return false;
    }
    HapticHelper.light();
    return true;
  }

  Future<void> updateCategory(FinanceCategoryModel category) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) return;
    final index = _categories.indexWhere((c) => c.id == category.id);
    if (index == -1) return;

    final previousCategories = List<FinanceCategoryModel>.from(_categories);
    final previousTransactions = _transactions;
    final previousRecurring = _recurring;
    final previousBudgets = _budgets;
    final previous = _categories[index];
    if (category.type != previous.type &&
        await _isCategoryReferencedAnywhere(previous)) {
      AppLogger().warning(
        'FinanceProvider: category type change refused while referenced',
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      return;
    }
    final nameChanged = previous.name != category.name;
    _categories[index] = category;

    var transactionsChanged = false;
    var recurringChanged = false;
    var budgetsChanged = false;
    if (nameChanged) {
      // Transactions, recurring rules and budget limits store the category
      // name, not its id. Renaming only the category document would split the
      // history into two names and strand the monthly limit on the old one.
      _transactions = _transactions.map((transaction) {
        final referencesCategory =
            transaction.categoryId == previous.id ||
            (transaction.categoryId == null &&
                transaction.category == previous.name);
        if (!referencesCategory || transaction.category == category.name) {
          return transaction;
        }
        transactionsChanged = true;
        return transaction.copyWith(
          category: category.name,
          categoryId: previous.id,
        );
      }).toList();
      _recurring = _recurring.map((rule) {
        final referencesCategory =
            rule.categoryId == previous.id ||
            (rule.categoryId == null && rule.category == previous.name);
        if (!referencesCategory || rule.category == category.name) return rule;
        recurringChanged = true;
        return rule.copyWith(category: category.name, categoryId: previous.id);
      }).toList();
      _budgets = _budgets.map((budget) {
        if (!budget.categoryLimits.containsKey(previous.name)) return budget;
        budgetsChanged = true;
        final limits = Map<String, double>.from(budget.categoryLimits);
        limits[category.name] = limits.remove(previous.name)!;
        return budget.copyWith(categoryLimits: limits);
      }).toList();
    }

    _dirtyCategories = true;
    if (transactionsChanged) _dirtyTransactions = true;
    if (recurringChanged) _dirtyRecurring = true;
    if (budgetsChanged) _dirtyBudgets = true;
    notifyListeners();
    _scheduleSave();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _categories = previousCategories;
      _transactions = previousTransactions;
      _recurring = previousRecurring;
      _budgets = previousBudgets;
      _dirtyCategories = true;
      if (transactionsChanged) _dirtyTransactions = true;
      if (recurringChanged) _dirtyRecurring = true;
      if (budgetsChanged) _dirtyBudgets = true;
      notifyListeners();
      _scheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: category rename rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      AppLogger().error(
        'FinanceProvider: category rename could not be persisted',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
      return;
    }
    if (nameChanged) {
      await _renameTrashFinanceCategory(previous.name, category.name);
    }
    HapticHelper.light();
  }

  bool _isCategoryReferenced(FinanceCategoryModel category) =>
      _transactions.any(
        (item) =>
            item.categoryId == category.id ||
            (item.categoryId == null && item.category == category.name),
      ) ||
      _recurring.any(
        (item) =>
            item.categoryId == category.id ||
            (item.categoryId == null && item.category == category.name),
      ) ||
      _budgets.any(
        (item) =>
            item.categoryLimitsById.containsKey(category.id) ||
            item.categoryLimits.containsKey(category.name),
      );

  Future<bool> _isCategoryReferencedAnywhere(
    FinanceCategoryModel category,
  ) async {
    if (_isCategoryReferenced(category)) return true;
    try {
      final trash = await _repository.loadTrashTransactions();
      return trash.any(
        (item) =>
            item.categoryId == category.id ||
            (item.categoryId == null && item.category == category.name),
      );
    } catch (error, stack) {
      // If the trash cannot be read, keep the category: deleting it could
      // leave hidden references that appear again after a restore.
      AppLogger().warning(
        'FinanceProvider: could not check trashed category references',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      return true;
    }
  }

  Future<bool> deleteCategory(String categoryId) async {
    if (!_isLoaded) return false;
    final index = _categories.indexWhere(
      (category) => category.id == categoryId,
    );
    if (index == -1) return false;

    final category = _categories[index];
    final remainingOfType = _categories
        .where((item) => item.type == category.type && item.id != categoryId)
        .length;
    if (remainingOfType == 0) return false;

    // Deleting the category document would leave transactions, recurring
    // rules and budget limits pointing at a name the UI can no longer select,
    // including items currently in the trash that can later be restored.
    if (await _isCategoryReferencedAnywhere(category)) {
      showErrorDialog(
        currentLocalizations().notificationErrorFinanceCategoryDelete,
      );
      return false;
    }

    final previous = List<FinanceCategoryModel>.from(_categories);
    _categories.removeAt(index);
    _notifyCategoriesChanged();
    try {
      await _saveDebouncer.flush();
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      _categories = previous;
      _notifyCategoriesChanged();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: category delete rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      AppLogger().error(
        'FinanceProvider: category delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      AppException(
        message: currentLocalizations().notificationErrorFinanceCategoryDelete,
        code: 'DELETE_FINANCE_CATEGORY',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorFinanceCategoryDelete,
      );
      return false;
    }
  }

  Future<bool> restoreCategory(FinanceCategoryModel category) async {
    if (!_isLoaded) return false;
    if (_categories.any((existing) => existing.id == category.id)) return true;
    _categories.add(category);
    _notifyCategoriesChanged();
    try {
      await _saveDebouncer.flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      _categories.removeWhere((existing) => existing.id == category.id);
      _notifyCategoriesChanged();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: category restore rollback could not be persisted',
          error: rollbackError,
          stack: rollbackStack,
          category: LogCategory.provider,
          zone: LogZone.finance,
        );
      }
      AppLogger().error(
        'FinanceProvider: category restore failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      AppException(
        message: currentLocalizations().notificationErrorFinanceCategoryRestore,
        code: 'RESTORE_FINANCE_CATEGORY',
        stackTrace: stack,
      ).log();
      showErrorDialog(
        currentLocalizations().notificationErrorFinanceCategoryRestore,
      );
      return false;
    }
  }

  /// Manually resolves a legacy/ambiguous category reference to [category].
  /// Uses the aggregate save/rollback path so references are never rewritten
  /// without persistence guarantees.
  Future<bool> resolveCategoryIssue(
    UnresolvedCategoryReference issue,
    FinanceCategoryModel category,
  ) async {
    if (!_isLoaded) return false;
    if (categoryById(category.id) == null) return false;
    bool ok = false;
    switch (issue.kind) {
      case CategoryReferenceKind.transaction:
        final transaction = getTransactionById(issue.entityId);
        if (transaction == null) return false;
        final result = await updateTransaction(
          transaction.copyWith(
            categoryId: category.id,
            category: category.name,
            type: category.type,
          ),
        );
        ok = result.isSuccess;
        break;
      case CategoryReferenceKind.recurring:
        final index = _recurring.indexWhere((r) => r.id == issue.entityId);
        if (index == -1) return false;
        final result = await updateRecurring(
          _recurring[index].copyWith(
            categoryId: category.id,
            category: category.name,
            type: category.type,
          ),
        );
        ok = result.isSuccess;
        break;
      case CategoryReferenceKind.budgetLimit:
        final index = _budgets.indexWhere((b) => b.id == issue.entityId);
        if (index == -1) return false;
        final budget = _budgets[index];
        // ID-based issues reference an old id in categoryLimitsById; legacy
        // issues reference an old category-name snapshot in categoryLimits.
        final idLimit = budget.categoryLimitsById[issue.categoryName];
        final legacyLimit = budget.categoryLimits[issue.categoryName];
        final limit = idLimit ?? legacyLimit;
        if (limit == null) return false;
        final legacy = Map<String, double>.from(budget.categoryLimits);
        final byId = Map<String, double>.from(budget.categoryLimitsById);
        if (idLimit != null) byId.remove(issue.categoryName);
        if (legacyLimit != null) legacy.remove(issue.categoryName);
        byId[category.id] = limit;
        legacy[category.name] = limit;
        ok = await setBudgetForMonth(
          budget.copyWith(categoryLimits: legacy, categoryLimitsById: byId),
        );
        break;
    }
    if (ok) {
      _categoryIssues = _auditCategoryIssues();
      notifyListeners();
    }
    return ok;
  }

  // ---------------------------------------------------------------------------
  // Patrimony
  // ---------------------------------------------------------------------------

  Future<Result<FinanceAsset>> addAsset({
    required String name,
    required AssetKind kind,
    String place = '',
    required double amount,
    String notes = '',
  }) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    final rounded = amount.isFinite ? _roundToCents(amount) : double.nan;
    if (name.trim().isEmpty || rounded <= 0) {
      return Result.failure(
        AppException(
          message: currentLocalizations().financePatrimonySaveError,
          code: 'INVALID_FINANCE_ASSET',
        ),
      );
    }
    final now = _now();
    final firstAsset = _assets.isEmpty;
    final previousSnapshot = _patrimonySnapshot;
    final asset = FinanceAsset(
      id: _uuid.v4(),
      name: name.trim(),
      kind: kind,
      place: place.trim(),
      amount: rounded,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );
    _assets.add(asset);
    if (firstAsset) {
      // The first holdings are a fresh snapshot: movements recorded before
      // them are already part of the declared balances.
      _patrimonySnapshot = (_patrimonySnapshot ?? _newPatrimonySnapshot(now))
          .copyWith(valuedAt: now, updatedAt: now);
      _dirtyPatrimony = true;
    }
    _notifyAssetsChanged();
    try {
      await _saveDebouncer.flush();
      HapticHelper.light();
      return Result.success(asset);
    } catch (error, stack) {
      _assets.removeWhere((item) => item.id == asset.id);
      if (firstAsset) _patrimonySnapshot = previousSnapshot;
      _notifyAssetsChanged();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // The rollback write can fail too; the provider stays dirty and the
        // next save retries the full snapshot.
      }
      final failure = AppException(
        message: currentLocalizations().financePatrimonySaveError,
        code: 'ADD_FINANCE_ASSET',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'FinanceProvider: asset create failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }
  }

  Future<Result<FinanceAsset>> updateAsset(FinanceAsset asset) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    final index = _assets.indexWhere((item) => item.id == asset.id);
    if (index == -1) {
      return Result.failure(
        AppException(message: currentLocalizations().financePatrimonySaveError),
      );
    }
    final rounded = asset.amount.isFinite
        ? _roundToCents(asset.amount)
        : double.nan;
    if (asset.name.trim().isEmpty || rounded <= 0) {
      return Result.failure(
        AppException(
          message: currentLocalizations().financePatrimonySaveError,
          code: 'INVALID_FINANCE_ASSET',
        ),
      );
    }
    final updated = asset.copyWith(
      name: asset.name.trim(),
      place: asset.place.trim(),
      notes: asset.notes.trim(),
      amount: rounded,
    );
    final previous = _assets[index];
    _assets[index] = updated;
    _notifyAssetsChanged();
    try {
      await _saveDebouncer.flush();
      return Result.success(updated);
    } catch (error, stack) {
      _assets[index] = previous;
      _notifyAssetsChanged();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // Keep the rollback dirty for the next save.
      }
      final failure = AppException(
        message: currentLocalizations().financePatrimonySaveError,
        code: 'UPDATE_FINANCE_ASSET',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'FinanceProvider: asset update failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      showErrorDialog(failure.message);
      return Result.failure(failure);
    }
  }

  Future<bool> deleteAsset(String assetId) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final index = _assets.indexWhere((asset) => asset.id == assetId);
    if (index == -1) return false;
    final removed = _assets.removeAt(index);
    _notifyAssetsChanged();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _assets.insert(index, removed);
      _notifyAssetsChanged();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // Keep the rollback dirty for the next save.
      }
      final failure = AppException(
        message: currentLocalizations().financePatrimonyDeleteError,
        code: 'DELETE_FINANCE_ASSET',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'FinanceProvider: asset delete failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      showErrorDialog(failure.message);
      return false;
    }
  }

  Future<bool> setPatrimonyValuationDate(DateTime date) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final now = _now();
    final valuedAt = date.isAfter(now) ? now : date;
    final previous = _patrimonySnapshot;
    if (previous != null && previous.valuedAt == valuedAt) return true;
    final snapshot = (previous ?? _newPatrimonySnapshot(valuedAt)).copyWith(
      valuedAt: valuedAt,
      updatedAt: now,
    );
    _patrimonySnapshot = snapshot;
    _dirtyPatrimony = true;
    notifyListeners();
    _scheduleSave();
    try {
      await _saveDebouncer.flush();
      return true;
    } catch (error, stack) {
      _patrimonySnapshot = previous ?? snapshot;
      _dirtyPatrimony = true;
      notifyListeners();
      _scheduleSave();
      final failure = AppException(
        message: currentLocalizations().financePatrimonySaveError,
        code: 'UPDATE_PATRIMONY_VALUATION',
        stackTrace: stack,
      );
      failure.log();
      AppLogger().error(
        'FinanceProvider: patrimony valuation update failed',
        error: error,
        stack: stack,
        category: LogCategory.provider,
        zone: LogZone.finance,
      );
      showErrorDialog(failure.message);
      return false;
    }
  }

  Future<bool> setBudgetForMonth(MonthlyBudget budget) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final snapshotLimits = budget.categoryLimits.map(
      (category, limit) => MapEntry(category, _roundToCents(limit)),
    );
    final limitsById = <String, double>{
      for (final entry in budget.categoryLimitsById.entries)
        entry.key: _roundToCents(entry.value),
    };
    for (final entry in snapshotLimits.entries) {
      final alreadyRepresented = limitsById.keys.any(
        (id) => categoryById(id)?.name == entry.key,
      );
      if (alreadyRepresented) continue;
      final matches = _categories
          .where(
            (c) => c.name == entry.key && c.type == TransactionType.expense,
          )
          .toList();
      if (matches.length == 1) {
        limitsById[matches.single.id] = entry.value;
      }
    }
    final normalized = budget.copyWith(
      plannedIncome: _roundToCents(budget.plannedIncome),
      plannedExpenses: _roundToCents(budget.plannedExpenses),
      categoryLimits: snapshotLimits,
      categoryLimitsById: limitsById,
    );
    final index = _budgets.indexWhere(
      (b) => b.year == normalized.year && b.month == normalized.month,
    );
    final previous = List<MonthlyBudget>.from(_budgets);
    if (index != -1) {
      _budgets[index] = normalized;
    } else {
      _budgets.add(normalized);
    }
    _notifyBudgetsChanged();
    try {
      await _saveDebouncer.flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      _budgets = previous;
      _notifyBudgetsChanged();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: budget rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.finance,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppLogger().error(
        'FinanceProvider: budget save failed',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
      return false;
    }
  }

  Future<Result<RecurringTransaction>> addRecurring({
    required double amount,
    required TransactionType type,
    String category = 'Otro gasto',
    String? categoryId,
    String description = '',
    String notes = '',
    required RecurrenceFrequency frequency,
    int interval = 1,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    final previousRecurring = List<RecurringTransaction>.from(_recurring);
    final previousTransactions = List<FinanceTransaction>.from(_transactions);
    try {
      final now = DateTime.now();
      final resolved = _resolveCategory(
        categoryId: categoryId,
        name: category,
        type: type,
      );
      final recurring = RecurringTransaction(
        id: _uuid.v4(),
        amount: _roundToCents(amount),
        type: type,
        category: resolved?.name ?? category,
        categoryId: resolved?.id ?? categoryId,
        description: description,
        notes: notes,
        frequency: frequency,
        interval: RecurrenceRule.safeInterval(interval),
        startDate: startDate,
        endDate: endDate,
        nextOccurrence: startDate,
        createdAt: now,
        updatedAt: now,
      );
      _recurring.add(recurring);
      _notifyRecurringChanged();
      await _materializeRecurring();
      // Do not report a payment schedule as created until its rule and any
      // generated transactions are on disk.
      await _saveDebouncer.flush();
      notifyListeners();
      HapticHelper.light();
      return Result.success(recurring);
    } catch (e, s) {
      // The rule and the generated rows are one logical change: leave neither
      // half in memory when the write fails.
      _recurring = previousRecurring;
      _transactions = previousTransactions;
      _dirtyRecurring = true;
      _dirtyTransactions = true;
      _notifyRecurringChanged();
      try {
        await _saveDebouncer.flush();
      } catch (_) {
        // The rollback stays queued like any other failed save.
      }
      final error = AppException(
        message: currentLocalizations().notificationErrorRecurringCreate,
        code: 'ADD_RECURRING',
        stackTrace: s,
      );
      error.log();
      showErrorDialog(error.message);
      return Result.failure(error);
    }
  }

  Future<Result<RecurringTransaction>> updateRecurring(
    RecurringTransaction recurring,
  ) async {
    if (!ensureLoaded(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return Result.failure(
        AppException(
          message: currentLocalizations().saveBlockedUnreadable,
          code: 'FINANCE_NOT_LOADED',
        ),
      );
    }
    final index = _recurring.indexWhere((r) => r.id == recurring.id);
    if (index == -1) {
      return Result.failure(
        AppException(
          message: currentLocalizations().recurringTransactionNotFound,
        ),
      );
    }

    var normalized = recurring.copyWith(
      amount: _roundToCents(recurring.amount),
    );
    final resolved = normalized.categoryId != null
        ? categoryById(normalized.categoryId)
        : _resolveCategory(name: normalized.category, type: normalized.type);
    if (resolved != null) {
      normalized = normalized.copyWith(
        categoryId: resolved.id,
        category: resolved.name,
      );
    }
    recurring = normalized;
    final previous = _recurring[index];
    final scheduleChanged =
        recurring.frequency != previous.frequency ||
        recurring.interval != previous.interval ||
        !recurring.startDate.isAtSameMomentAs(previous.startDate);
    final updated = scheduleChanged
        ? recurring.copyWith(
            nextOccurrence: await _nextOccurrenceForSchedule(recurring),
          )
        : recurring;
    _recurring[index] = updated;
    _notifyRecurringChanged();
    try {
      await _saveDebouncer.flush();
    } catch (error, stack) {
      _recurring[index] = previous;
      _dirtyRecurring = true;
      notifyListeners();
      _scheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: recurring update rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.finance,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppLogger().error(
        'FinanceProvider: recurring update failed',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      final failure = AppException(
        message: currentLocalizations().notificationErrorRecurringUpdate,
        code: 'UPDATE_RECURRING',
        stackTrace: stack,
      );
      failure.log();
      return Result.failure(failure);
    }

    // Extending an ended series must generate the occurrences that were
    // skipped while it was inactive.
    await _materializeRecurring();
    HapticHelper.light();
    return Result.success(updated);
  }

  Future<bool> deleteRecurring(String recurringId) =>
      deleteRecurrings([recurringId]);

  Future<bool> deleteRecurrings(Iterable<String> recurringIds) async {
    if (!await maySave(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return false;
    }
    final ids = recurringIds.toSet();
    final previous = List<RecurringTransaction>.from(_recurring);
    if (!_recurring.any((item) => ids.contains(item.id))) return false;

    try {
      _recurring.removeWhere((item) => ids.contains(item.id));
      _notifyRecurringChanged();
      await _saveDebouncer.flush();
      HapticHelper.medium();
      return true;
    } catch (error, stack) {
      _recurring = previous;
      _dirtyRecurring = true;
      notifyListeners();
      _scheduleSave();
      try {
        await _saveDebouncer.flush();
      } catch (rollbackError, rollbackStack) {
        AppLogger().error(
          'FinanceProvider: recurring delete rollback could not be persisted',
          category: LogCategory.provider,
          zone: LogZone.finance,
          error: rollbackError,
          stack: rollbackStack,
        );
      }
      AppLogger().error(
        'FinanceProvider: recurring deletion failed',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorRecurringDelete);
      return false;
    }
  }

  Future<bool> restoreRecurring(RecurringTransaction recurring) async {
    if (_recurring.any((item) => item.id == recurring.id)) return true;
    if (!await maySave(who: 'FinanceProvider', isLoaded: _isLoaded)) {
      return false;
    }

    _recurring.add(recurring);
    _notifyRecurringChanged();
    try {
      await _saveDebouncer.flush();
      HapticHelper.light();
      return true;
    } catch (error, stack) {
      _recurring.removeWhere((item) => item.id == recurring.id);
      _dirtyRecurring = true;
      notifyListeners();
      _scheduleSave();
      AppLogger().error(
        'FinanceProvider: recurring restore failed',
        category: LogCategory.provider,
        zone: LogZone.finance,
        error: error,
        stack: stack,
      );
      showErrorDialog(currentLocalizations().notificationErrorRecurringRestore);
      return false;
    }
  }

  Future<void> toggleRecurringActive(String recurringId) async {
    final index = _recurring.indexWhere((r) => r.id == recurringId);
    if (index == -1) return;
    final enable = !_recurring[index].isActive;
    _recurring[index] = _recurring[index].copyWith(isActive: enable);
    _notifyRecurringChanged();
    if (enable) {
      // Re-enabling an old series must generate the occurrences that were
      // skipped while it was inactive, not wait for the next app start.
      await _materializeRecurring();
      notifyListeners();
    }
    HapticHelper.selection();
  }

  Future<void> flush() => _saveDebouncer.flush();

  @override
  void dispose() {
    _dayRolloverTimer?.cancel();
    _saveDebouncer.dispose();
    super.dispose();
  }
}
