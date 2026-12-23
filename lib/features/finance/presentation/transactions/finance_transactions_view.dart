// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_category_model.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../models/monthly_budget.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../../../utils/status_helpers.dart';
import '../../../../widgets/collection_filter_sheet.dart';
import '../../../../widgets/collection_ui.dart';
import '../../../../widgets/pagination_bar.dart';
import '../../../../widgets/selection_header.dart';
import '../../domain/calculators/finance_metrics.dart';
import '../../domain/policies/transaction_query.dart';
import '../../domain/value_objects/finance_period.dart';
import '../shared/finance_category_ui.dart';
import '../shared/finance_export_sheet.dart';
import '../shared/finance_form_field.dart';
import '../shared/finance_states.dart';
import '../shared/finance_transaction_actions.dart';
import '../shared/finance_transaction_tile.dart';
import '../shared/money_text.dart';

class FinanceTransactionsView extends StatefulWidget {
  final FinancePeriod period;
  final String periodLabel;
  final List<FinanceTransaction> periodTransactions;
  final MonthlyBudget? budgetForPeriod;
  final String? initialCategoryId;

  const FinanceTransactionsView({
    super.key,
    required this.period,
    required this.periodLabel,
    required this.periodTransactions,
    this.budgetForPeriod,
    this.initialCategoryId,
  });

  @override
  State<FinanceTransactionsView> createState() =>
      FinanceTransactionsViewState();
}

class FinanceTransactionsViewState extends State<FinanceTransactionsView> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';
  TransactionType? _typeFilter;
  final Set<String> _categoryIds = {};
  DateTime? _startDate;
  DateTime? _endDate;
  bool _favoritesOnly = false;
  int _page = 0;
  int _pageSize = 20;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _typeFilter != null ||
      _categoryIds.isNotEmpty ||
      _startDate != null ||
      _endDate != null ||
      _favoritesOnly;

  int get _activeFilterCount {
    var count = 0;
    if (_typeFilter != null) count++;
    if (_categoryIds.isNotEmpty) count++;
    if (_startDate != null || _endDate != null) count++;
    if (_favoritesOnly) count++;
    return count;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCategoryId;
    if (initial != null && initial.isNotEmpty) _categoryIds.add(initial);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Current filtered result, shared with the shell export menu so an export
  /// never ignores active list filters silently.
  List<FinanceTransaction> filteredTransactionsFor(FinanceProvider provider) {
    final names = provider.categories
        .where((category) => _categoryIds.contains(category.id))
        .map((category) => category.name)
        .toSet();
    return provider.filterTransactions(
      provider.transactions,
      searchQuery: _searchQuery,
      typeFilter: _typeFilter,
      categoryFilters: names,
      categoryIdFilters: _categoryIds,
      startDate: _startDate,
      endDate: _endDate,
      favoritesOnly: _favoritesOnly,
    );
  }

  List<FinanceTransaction> selectedTransactionsFor(FinanceProvider provider) =>
      provider.transactions
          .where((transaction) => _selectedIds.contains(transaction.id))
          .toList();

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _typeFilter = null;
      _categoryIds.clear();
      _startDate = null;
      _endDate = null;
      _favoritesOnly = false;
      _page = 0;
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value;
        _page = 0;
      });
    });
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<FinanceTransaction> visible) {
    setState(() {
      final allSelected =
          visible.isNotEmpty &&
          visible.every((transaction) => _selectedIds.contains(transaction.id));
      if (allSelected) {
        _selectedIds.removeAll(visible.map((transaction) => transaction.id));
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectionMode = true;
        _selectedIds.addAll(visible.map((transaction) => transaction.id));
      }
    });
  }

  Future<void> _deleteSelected(FinanceProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDeleteConfirmation(context);
    if (confirm != true) return;
    final ids = _selectedIds.toList();
    final removed = provider.transactions
        .where((transaction) => ids.contains(transaction.id))
        .toList();
    final deleted = await provider.deleteTransactions(ids);
    if (!deleted || !mounted) return;
    showSuccessNotification(
      l10n.financeDeleted,
      actionLabel: l10n.financeUndo,
      onAction: () => unawaited(provider.restoreTransactions(removed)),
    );
    _exitSelection();
  }

  Future<void> _openExport(
    FinanceProvider provider, {
    required FinanceExportScopeKind initialScope,
    required List<FinanceTransaction> selected,
    required List<FinanceTransaction> filtered,
    required String currencySymbol,
  }) async {
    final request = await showFinanceExportSheet(
      context,
      periodLabel: widget.periodLabel,
      periodTransactions: widget.periodTransactions,
      filteredTransactions: filtered,
      selectedTransactions: selected,
      allTransactionsCount: provider.transactions.length,
      initialScope: initialScope,
    );
    if (request == null || !mounted) return;
    await executeFinanceExport(
      context,
      provider: provider,
      currencySymbol: currencySymbol,
      request: request,
      periodLabel: widget.periodLabel,
      periodTransactions: widget.periodTransactions,
      filteredTransactions: filtered,
      selectedTransactions: selected,
      budgetForPeriod: widget.budgetForPeriod,
    );
  }

  Future<void> _showFilterSheet(
    BuildContext context,
    FinanceProvider provider,
    AppLocalizations l10n,
  ) async {
    final colors = BrainColors.of(context);
    final expenseCategories = provider.expenseCategories;
    final incomeCategories = provider.incomeCategories;
    var localType = _typeFilter;
    final localIds = Set<String>.from(_categoryIds);
    DateTime? localStart = _startDate;
    DateTime? localEnd = _endDate;
    var localFavorites = _favoritesOnly;

    final action = await showCollectionFilterSheet(
      context,
      title: l10n.financeListFilters,
      validate: () => TransactionQuery.isValidDateRange(localStart, localEnd)
          ? null
          : l10n.financeDateRangeInvalid,
      builder: (setSheetState) {
        Widget categorySection(
          List<FinanceCategoryModel> categories,
          String title,
          Color color,
        ) {
          return CollectionFilterSection(
            icon: Icons.category_outlined,
            title: title,
            actionLabel: l10n.all,
            onAction: () => setSheetState(
              () =>
                  localIds.removeAll(categories.map((category) => category.id)),
            ),
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final category in categories)
                  CollectionFilterOptionChip(
                    icon: FinanceCategoryUi.iconData(category.icon),
                    label: category.name,
                    color: color,
                    selected: localIds.contains(category.id),
                    onTap: () => setSheetState(() {
                      if (!localIds.remove(category.id)) {
                        localIds.add(category.id);
                      }
                    }),
                  ),
              ],
            ),
          );
        }

        return Column(
          children: [
            CollectionFilterSection(
              icon: Icons.swap_vert_rounded,
              title: l10n.type,
              actionLabel: l10n.financeAll,
              onAction: () => setSheetState(() => localType = null),
              child: Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  CollectionFilterOptionChip(
                    label: l10n.financeAll,
                    color: colors.accent,
                    selected: localType == null,
                    onTap: () => setSheetState(() => localType = null),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.financeTypeIncome,
                    color: colors.green,
                    selected: localType == TransactionType.income,
                    onTap: () =>
                        setSheetState(() => localType = TransactionType.income),
                  ),
                  CollectionFilterOptionChip(
                    label: l10n.financeTypeExpense,
                    color: colors.red,
                    selected: localType == TransactionType.expense,
                    onTap: () => setSheetState(
                      () => localType = TransactionType.expense,
                    ),
                  ),
                ],
              ),
            ),
            if (expenseCategories.isNotEmpty)
              categorySection(
                expenseCategories,
                l10n.financeTypeExpense,
                colors.red,
              ),
            if (incomeCategories.isNotEmpty)
              categorySection(
                incomeCategories,
                l10n.financeTypeIncome,
                colors.green,
              ),
            CollectionFilterSection(
              icon: Icons.calendar_month_rounded,
              title: l10n.financeDateRange,
              actionLabel: l10n.all,
              onAction: () => setSheetState(() {
                localStart = null;
                localEnd = null;
              }),
              child: Row(
                children: [
                  Expanded(
                    child: CollectionFilterDateField(
                      date: localStart,
                      placeholder: l10n.financeStartDate,
                      color: colors.accent,
                      onChanged: (date) =>
                          setSheetState(() => localStart = date),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CollectionFilterDateField(
                      date: localEnd,
                      placeholder: l10n.financeEndDate,
                      color: colors.accent,
                      onChanged: (date) => setSheetState(() => localEnd = date),
                    ),
                  ),
                ],
              ),
            ),
            CollectionFilterSection(
              icon: Icons.tune_rounded,
              title: l10n.extraFilters,
              child: CollectionFilterSwitch(
                title: l10n.favoritesOnly,
                value: localFavorites,
                onChanged: (value) =>
                    setSheetState(() => localFavorites = value),
              ),
            ),
          ],
        );
      },
    );
    if (!mounted || action == null) return;
    if (action == CollectionFilterAction.clear) {
      _clearFilters();
      return;
    }
    setState(() {
      _typeFilter = localType;
      _categoryIds
        ..clear()
        ..addAll(localIds);
      _startDate = localStart;
      _endDate = localEnd;
      _favoritesOnly = localFavorites;
      _page = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final currencySymbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final all = provider.transactions;
    final selectedCategories = provider.categories
        .where((category) => _categoryIds.contains(category.id))
        .toList();
    final categoryNames = selectedCategories
        .map((category) => category.name)
        .toSet();
    final filtered = provider.filterTransactions(
      all,
      searchQuery: _searchQuery,
      typeFilter: _typeFilter,
      categoryFilters: categoryNames,
      categoryIdFilters: _categoryIds,
      startDate: _startDate,
      endDate: _endDate,
      favoritesOnly: _favoritesOnly,
    );
    final filteredTotals = FinanceMetrics.totals(filtered);
    final selectedTransactions = all
        .where((transaction) => _selectedIds.contains(transaction.id))
        .toList();

    if (!provider.isLoaded) {
      return provider.loadFailed
          ? FinanceErrorState(onRetry: provider.loadTransactions)
          : const FinanceLoadingState(itemCount: 5);
    }

    final totalPages = _pageSize > 0
        ? (filtered.length / _pageSize).ceil().clamp(1, 9999)
        : 1;
    if (_page >= totalPages) {
      _page = totalPages - 1;
    }
    final start = _page * _pageSize;
    final end = (start + _pageSize).clamp(0, filtered.length);
    final pageItems = start < filtered.length
        ? filtered.sublist(start, end)
        : <FinanceTransaction>[];

    return SelectionScaffold(
      count: _selectedIds.length,
      onClear: _exitSelection,
      allSelected:
          filtered.isNotEmpty &&
          filtered.every((t) => _selectedIds.contains(t.id)),
      onSelectAll: () => _toggleSelectAll(filtered),
      actions: [
        SelectionAction(
          icon: Icons.picture_as_pdf_outlined,
          label: l10n.sharePdf,
          onPressed: () => _openExport(
            provider,
            initialScope: FinanceExportScopeKind.selection,
            selected: selectedTransactions,
            filtered: filtered,
            currencySymbol: currencySymbol,
          ),
        ),
        SelectionAction(
          icon: Icons.table_view_outlined,
          label: l10n.exportExcel,
          color: colors.green,
          onPressed: () => _openExport(
            provider,
            initialScope: FinanceExportScopeKind.selection,
            selected: selectedTransactions,
            filtered: filtered,
            currencySymbol: currencySymbol,
          ),
        ),
        SelectionAction(
          icon: Icons.delete_outline,
          label: l10n.delete,
          color: colors.red,
          onPressed: () => _deleteSelected(provider),
        ),
      ],
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(color: colors.textPrimary, fontSize: 14),
                      decoration:
                          financeInputDecoration(
                            context,
                            hintText: l10n.financeSearchHint,
                            prefixIcon: Icons.search_rounded,
                          ).copyWith(
                            suffixIcon: _searchQuery.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: l10n.financeClearSearch,
                                    onPressed: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                          ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _ToolbarButton(
                    icon: Icons.filter_alt_outlined,
                    tooltip: l10n.financeListFilters,
                    badge: _activeFilterCount,
                    active: _hasActiveFilters,
                    onTap: () => _showFilterSheet(context, provider, l10n),
                  ),
                  _ToolbarButton(
                    icon: Icons.ios_share_rounded,
                    tooltip: l10n.financeExportScopeTitle,
                    onTap: () => _openExport(
                      provider,
                      initialScope: FinanceExportScopeKind.period,
                      selected: selectedTransactions,
                      filtered: filtered,
                      currencySymbol: currencySymbol,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.filter_list_rounded,
                        size: 14,
                        color: colors.textTertiary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          l10n.financeListFilters,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      if (_hasActiveFilters)
                        TextButton(
                          onPressed: _clearFilters,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            foregroundColor: colors.accentText,
                          ),
                          child: Text(
                            l10n.financeClearFilters,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  if (_hasActiveFilters)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (_typeFilter != null)
                          CollectionActiveFilterChip(
                            label: _typeFilter == TransactionType.income
                                ? l10n.financeTypeIncome
                                : l10n.financeTypeExpense,
                            onRemove: () => setState(() {
                              _typeFilter = null;
                              _page = 0;
                            }),
                          ),
                        for (final category in selectedCategories)
                          CollectionActiveFilterChip(
                            label: category.name,
                            onRemove: () => setState(() {
                              _categoryIds.remove(category.id);
                              _page = 0;
                            }),
                          ),
                        if (_startDate != null || _endDate != null)
                          CollectionActiveFilterChip(
                            label:
                                '${_startDate != null ? DateFormat.yMd(l10n.localeName).format(_startDate!) : '...'}'
                                ' - '
                                '${_endDate != null ? DateFormat.yMd(l10n.localeName).format(_endDate!) : '...'}',
                            onRemove: () => setState(() {
                              _startDate = null;
                              _endDate = null;
                              _page = 0;
                            }),
                          ),
                        if (_favoritesOnly)
                          CollectionActiveFilterChip(
                            label: l10n.favoritesOnly,
                            onRemove: () => setState(() {
                              _favoritesOnly = false;
                              _page = 0;
                            }),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.hairline),
                ),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${l10n.financeFilteredSummary}: ${filtered.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    _SummaryAmount(
                      label: l10n.financeIncome,
                      amount: filteredTotals.incomeAmount,
                      symbol: currencySymbol,
                      color: colors.green,
                    ),
                    _SummaryAmount(
                      label: l10n.financeExpense,
                      amount: filteredTotals.expensesAmount,
                      symbol: currencySymbol,
                      color: colors.red,
                    ),
                    _SummaryAmount(
                      label: l10n.financeBalance,
                      amount: filteredTotals.balanceAmount,
                      symbol: currencySymbol,
                      color: filteredTotals.balance.isNegative
                          ? colors.red
                          : colors.textPrimary,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: all.isEmpty
                  ? FinanceEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: l10n.financeNoTransactions,
                      message: l10n.financeOverviewEmptyMessage,
                      actionLabel: l10n.financeAdd,
                      actionIcon: Icons.add_rounded,
                      onAction: () async {
                        await openFinanceTransactionSheet(context, provider);
                      },
                    )
                  : filtered.isEmpty
                  ? FinanceEmptyState(
                      icon: Icons.search_off_rounded,
                      title: l10n.financeNoResults,
                      message: l10n.financeNoResultsMsg,
                      actionLabel: _hasActiveFilters
                          ? l10n.financeClearFilters
                          : l10n.financeAdd,
                      actionIcon: _hasActiveFilters
                          ? Icons.filter_alt_off_rounded
                          : Icons.add_rounded,
                      onAction: _hasActiveFilters
                          ? _clearFilters
                          : () =>
                                openFinanceTransactionSheet(context, provider),
                    )
                  : RefreshIndicator(
                      onRefresh: () => provider.loadTransactions(),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: pageItems.length + 1,
                        itemBuilder: (context, index) {
                          if (index == pageItems.length) {
                            return PaginationControls(
                              currentPage: _page,
                              totalPages: totalPages,
                              totalItems: filtered.length,
                              pageSize: _pageSize,
                              onPageChanged: (value) =>
                                  setState(() => _page = value),
                              onPageSizeChanged: (value) => setState(() {
                                _pageSize = value;
                                _page = 0;
                              }),
                            );
                          }
                          final transaction = pageItems[index];
                          final tile = FinanceTransactionTile(
                            transaction: transaction,
                            currencySymbol: currencySymbol,
                            categoryColor: provider.transactionCategoryColor(
                              transaction,
                            ),
                            categoryIcon: provider.transactionCategoryIcon(
                              transaction,
                            ),
                            selectionMode: _selectionMode,
                            selected: _selectedIds.contains(transaction.id),
                            onSelect: (_) => _toggleSelection(transaction.id),
                            onLongPress: () {
                              if (!_selectionMode) {
                                setState(() {
                                  _selectionMode = true;
                                  _selectedIds.add(transaction.id);
                                });
                              }
                            },
                            onTap: () => openFinanceTransactionSheet(
                              context,
                              provider,
                              transaction: transaction,
                            ),
                            onView: () => openFinanceTransactionSheet(
                              context,
                              provider,
                              transaction: transaction,
                            ),
                            onEdit: () => openFinanceTransactionSheet(
                              context,
                              provider,
                              transaction: transaction,
                              startInEditMode: true,
                            ),
                            onAnalyze: () =>
                                analyzeFinanceTransaction(context, transaction),
                            onDuplicate: () => openFinanceTransactionSheet(
                              context,
                              provider,
                              duplicateOf: transaction,
                            ),
                            onSharePdf: () => shareFinanceTransactionPdf(
                              context,
                              transaction,
                            ),
                            onToggleFavorite: () =>
                                provider.toggleFavorite(transaction.id),
                            onEditTags: () => openFinanceTransactionSheet(
                              context,
                              provider,
                              transaction: transaction,
                              startInEditMode: true,
                              focusTags: true,
                            ),
                            onDelete: () => deleteFinanceTransactionWithUndo(
                              context,
                              provider,
                              transaction,
                            ),
                          );
                          if (_selectionMode) return tile;
                          return Slidable(
                            key: ValueKey(transaction.id),
                            endActionPane: ActionPane(
                              motion: const StretchMotion(),
                              extentRatio: 0.5,
                              children: [
                                SlidableAction(
                                  onPressed: (_) => analyzeFinanceTransaction(
                                    context,
                                    transaction,
                                  ),
                                  backgroundColor: colors.orange.withValues(
                                    alpha: 0.16,
                                  ),
                                  foregroundColor: colors.textPrimary,
                                  icon: Icons.pie_chart_outline_rounded,
                                  label: l10n.financeAnalyze,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                SlidableAction(
                                  onPressed: (_) =>
                                      deleteFinanceTransactionWithUndo(
                                        context,
                                        provider,
                                        transaction,
                                      ),
                                  backgroundColor: colors.red.withValues(
                                    alpha: 0.15,
                                  ),
                                  foregroundColor: colors.textPrimary,
                                  icon: Icons.delete_outline_rounded,
                                  label: l10n.delete,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ],
                            ),
                            child: tile,
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;
  final bool active;

  const _ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          style: IconButton.styleFrom(
            backgroundColor: active
                ? colors.accent.withValues(alpha: 0.14)
                : colors.card,
            side: BorderSide(color: active ? colors.accent : colors.hairline),
          ),
          icon: Icon(
            icon,
            size: 20,
            color: active ? colors.accentText : colors.textSecondary,
          ),
        ),
        if (badge > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$badge',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: colors.onAccent,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryAmount extends StatelessWidget {
  final String label;
  final double amount;
  final String symbol;
  final Color color;

  const _SummaryAmount({
    required this.label,
    required this.amount,
    required this.symbol,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Wrap(
      spacing: 4,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: colors.textSecondary),
        ),
        MoneyText(
          amount,
          currencySymbol: symbol,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.readableText(color),
          ),
        ),
      ],
    );
  }
}
