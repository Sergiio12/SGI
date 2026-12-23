// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../widgets/budget_dialog.dart';
import '../widgets/expense_analysis_sheet.dart';
import '../../../../screen/stats/module_stats_screens.dart';
import '../../../../utils/format_prefs.dart';
import '../../../../widgets/charts/chart_scale.dart';
import '../../../../widgets/keyboard_aware_padding.dart';
import '../../../../widgets/section_tip_banner.dart';
import '../../domain/calculators/budget_evaluator.dart';
import '../../domain/calculators/finance_metrics.dart';
import '../../domain/value_objects/finance_period.dart';
import '../shared/finance_category_ui.dart';
import '../shared/finance_chart_frame.dart';
import '../shared/finance_form_field.dart';
import '../shared/finance_kpi_card.dart';
import '../shared/finance_page_header.dart';
import '../shared/finance_period_label.dart';
import '../shared/finance_period_selector.dart';
import '../shared/finance_progress_bar.dart';
import '../shared/finance_states.dart';
import '../shared/finance_surface.dart';
import '../shared/finance_transaction_actions.dart';
import '../shared/finance_transaction_tile.dart';
import '../shared/money_text.dart';

class FinanceOverviewView extends StatelessWidget {
  final FinancePeriod period;
  final ValueChanged<FinancePeriodKind> onKindChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final ValueChanged<FinancePeriod> onOpenBudget;
  final VoidCallback onOpenTransactions;
  final ValueChanged<FinanceStatsFocus> onOpenAnalytics;
  final VoidCallback onOpenPatrimony;
  final VoidCallback onOpenRecurring;
  final VoidCallback onAddTransaction;

  const FinanceOverviewView({
    super.key,
    required this.period,
    required this.onKindChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    required this.onOpenBudget,
    required this.onOpenTransactions,
    required this.onOpenAnalytics,
    required this.onOpenPatrimony,
    required this.onOpenRecurring,
    required this.onAddTransaction,
  });

  FinancePeriod _budgetPeriod(DateTime now) {
    return switch (period.kind) {
      FinancePeriodKind.day => FinancePeriod.month(period.year, period.month),
      FinancePeriodKind.month => period,
      FinancePeriodKind.year => FinancePeriod.month(period.year, now.month),
    };
  }

  Future<void> _openBudgetDialog(
    BuildContext context,
    FinanceProvider provider,
    FinancePeriod month,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => KeyboardAwarePadding(
        child: BudgetDialog(
          provider: provider,
          year: month.year,
          month: month.month,
        ),
      ),
    );
  }

  void _openExpenseAnalysis(BuildContext context, {String? category}) {
    final initialPeriod = switch (period.kind) {
      FinancePeriodKind.day => ExpenseAnalysisPeriod.day,
      FinancePeriodKind.month => ExpenseAnalysisPeriod.month,
      FinancePeriodKind.year => ExpenseAnalysisPeriod.year,
    };
    showExpenseAnalysisSheet(
      context,
      initialDate: period.start,
      initialPeriod: initialPeriod,
      initialCategory: category,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final symbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
    final l10n = AppLocalizations.of(context);
    final periodLabel = financePeriodLabel(period, l10n);

    Widget selector = FinancePeriodSelector(
      kind: period.kind,
      periodLabel: periodLabel,
      onKindChanged: onKindChanged,
      onPrevious: onPrevious,
      onNext: onNext,
      onToday: onToday,
    );

    if (!provider.isLoaded) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTipBanner(screenId: 'finance'),
            selector,
            if (provider.loadFailed)
              FinanceErrorState(
                message: l10n.financeOverviewEmptyMessage,
                onRetry: provider.loadTransactions,
              )
            else
              const FinanceLoadingState(itemCount: 4),
          ],
        ),
      );
    }

    final now = DateTime.now();
    final budgetPeriod = _budgetPeriod(now);
    final transactions = provider.transactionsForPeriod(period);
    final previousTransactions = provider.transactionsForPeriod(
      period.previous(),
    );
    final totals = FinanceMetrics.totals(transactions);
    final previousTotals = FinanceMetrics.totals(previousTransactions);
    final incomeChange = FinanceMetrics.changePercent(
      totals.income.cents,
      previousTotals.income.cents,
    );
    final expenseChange = FinanceMetrics.changePercent(
      totals.expenses.cents,
      previousTotals.expenses.cents,
    );
    final previousLabel = financePeriodLabel(period.previous(), l10n);
    final savingsRate = totals.savingsRate;
    final colors = BrainColors.of(context);

    final budget = provider.getBudgetForMonth(
      budgetPeriod.year,
      budgetPeriod.month,
    );
    final budgetTransactions = provider.getTransactionsForMonth(
      budgetPeriod.year,
      budgetPeriod.month,
    );
    final budgetEvaluation = BudgetEvaluator.evaluate(
      year: budgetPeriod.year,
      month: budgetPeriod.month,
      budget: budget,
      transactions: provider.transactions,
      spendingByCategoryId: provider.expensesByCategoryId(budgetTransactions),
      spendingByCategoryName: provider.expensesByCategory(budgetTransactions),
      categoryNamesById: {
        for (final category in provider.categories) category.id: category.name,
      },
    );

    final searchLauncher = Material(
      color: Colors.transparent,
      child: TextField(
        readOnly: true,
        onTap: onOpenTransactions,
        style: TextStyle(color: colors.textPrimary, fontSize: 14),
        decoration: financeInputDecoration(
          context,
          hintText: l10n.financeSearchHint,
          prefixIcon: Icons.search_rounded,
        ),
      ),
    );

    if (provider.transactions.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTipBanner(screenId: 'finance'),
            selector,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: searchLauncher,
            ),
            FinanceEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.financeOverviewEmptyTitle,
              message: l10n.financeOverviewEmptyMessage,
              actionLabel: l10n.financeAddFirstTransaction,
              actionIcon: Icons.add_rounded,
              onAction: onAddTransaction,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _BudgetOverviewCard(
                evaluation: budgetEvaluation,
                budgetPeriod: budgetPeriod,
                provider: provider,
                symbol: symbol,
                onTap: () => _openBudgetDialog(context, provider, budgetPeriod),
                onOpenBudget: () => onOpenBudget(budgetPeriod),
              ),
            ),
          ],
        ),
      );
    }

    final cashFlowSection = _CashFlowSection(
      provider: provider,
      year: period.year,
      symbol: symbol,
      showBalanceLine: period.kind == FinancePeriodKind.year,
    );
    final recentSection = _RecentActivitySection(
      transactions: transactions,
      provider: provider,
      symbol: symbol,
      onOpenTransactions: onOpenTransactions,
      onAddTransaction: onAddTransaction,
    );
    final categoriesSection = _CategoriesSection(
      transactions: transactions,
      provider: provider,
      symbol: symbol,
      onOpenCategory: (category) =>
          _openExpenseAnalysis(context, category: category),
    );
    final sideSections = [
      _BudgetOverviewCard(
        evaluation: budgetEvaluation,
        budgetPeriod: budgetPeriod,
        provider: provider,
        symbol: symbol,
        onTap: () => _openBudgetDialog(context, provider, budgetPeriod),
        onOpenBudget: () => onOpenBudget(budgetPeriod),
      ),
      const SizedBox(height: 12),
      _PatrimonyOverviewCard(
        provider: provider,
        symbol: symbol,
        onTap: onOpenPatrimony,
      ),
      const SizedBox(height: 12),
      _RecurringOverviewCard(
        provider: provider,
        symbol: symbol,
        onTap: onOpenRecurring,
      ),
    ];

    return RefreshIndicator(
      onRefresh: () => provider.loadTransactions(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final horizontal = width >= 1024 ? 24.0 : 16.0;
          final isDesktop = width >= 900;
          Widget padded(Widget child) => Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: child,
          );
          final lower = isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          cashFlowSection,
                          const SizedBox(height: 12),
                          recentSection,
                          const SizedBox(height: 12),
                          categoriesSection,
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: sideSections,
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cashFlowSection,
                    const SizedBox(height: 12),
                    recentSection,
                    const SizedBox(height: 12),
                    ...sideSections.take(5),
                    const SizedBox(height: 12),
                    categoriesSection,
                  ],
                );
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTipBanner(screenId: 'finance'),
                selector,
                padded(searchLauncher),
                const SizedBox(height: 10),
                padded(
                  _KpiSection(
                    totals: totals,
                    savingsRate: savingsRate,
                    symbol: symbol,
                    incomeChange: incomeChange,
                    expenseChange: expenseChange,
                    previousLabel: previousLabel,
                    onIncomeTap: () =>
                        onOpenAnalytics(FinanceStatsFocus.income),
                    onExpenseTap: () =>
                        onOpenAnalytics(FinanceStatsFocus.expenses),
                    onBalanceTap: () =>
                        onOpenAnalytics(FinanceStatsFocus.overview),
                    onSavingsTap: () =>
                        onOpenAnalytics(FinanceStatsFocus.savings),
                  ),
                ),
                const SizedBox(height: 12),
                padded(lower),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KpiSection extends StatelessWidget {
  final FinanceTotals totals;
  final double? savingsRate;
  final String symbol;
  final double? incomeChange;
  final double? expenseChange;
  final String previousLabel;
  final VoidCallback onIncomeTap;
  final VoidCallback onExpenseTap;
  final VoidCallback onBalanceTap;
  final VoidCallback onSavingsTap;

  const _KpiSection({
    required this.totals,
    required this.savingsRate,
    required this.symbol,
    required this.incomeChange,
    required this.expenseChange,
    required this.previousLabel,
    required this.onIncomeTap,
    required this.onExpenseTap,
    required this.onBalanceTap,
    required this.onSavingsTap,
  });

  String _changeText(double? change) {
    if (change == null) return '';
    final sign = change > 0
        ? '+'
        : change < 0
        ? '−'
        : '';
    return '$sign${change.abs().toStringAsFixed(0)}%';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final balance = totals.balance;
    final balanceColor = balance.isNegative
        ? colors.red
        : balance.isPositive
        ? colors.green
        : colors.textSecondary;
    final incomeSupport = incomeChange == null
        ? l10n.financeNoComparableData
        : '${_changeText(incomeChange)} ${l10n.financeComparedToPrevious(previousLabel)}';
    final expenseSupport = expenseChange == null
        ? l10n.financeNoComparableData
        : '${_changeText(expenseChange)} ${l10n.financeComparedToPrevious(previousLabel)}';

    final incomeCard = FinanceKpiCard(
      label: l10n.financeIncome,
      icon: Icons.arrow_downward_rounded,
      color: colors.green,
      supportingText: incomeSupport,
      supportingColor: incomeChange == null
          ? colors.textSecondary
          : incomeChange! >= 0
          ? colors.readableText(colors.green)
          : colors.readableText(colors.red),
      onTap: onIncomeTap,
      semanticsLabel:
          '${l10n.financeIncome}: ${FormatPrefs.formatMoney(totals.incomeAmount, symbol: symbol)}. $incomeSupport',
      value: MoneyText(
        totals.incomeAmount,
        currencySymbol: symbol,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: colors.textPrimary,
        ),
      ),
    );
    final expenseCard = FinanceKpiCard(
      label: l10n.financeExpense,
      icon: Icons.arrow_upward_rounded,
      color: colors.red,
      supportingText: expenseSupport,
      supportingColor: expenseChange == null
          ? colors.textSecondary
          : expenseChange! <= 0
          ? colors.readableText(colors.green)
          : colors.readableText(colors.red),
      onTap: onExpenseTap,
      semanticsLabel:
          '${l10n.financeExpense}: ${FormatPrefs.formatMoney(totals.expensesAmount, symbol: symbol)}. $expenseSupport',
      value: MoneyText(
        totals.expensesAmount,
        currencySymbol: symbol,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: colors.textPrimary,
        ),
      ),
    );
    final balanceCard = FinanceKpiCard(
      label: l10n.financeBalance,
      icon: balance.isNegative
          ? Icons.trending_down_rounded
          : Icons.account_balance_wallet_outlined,
      color: balanceColor,
      supportingText: '${l10n.financeIncome} − ${l10n.financeExpense}',
      supportingColor: colors.textSecondary,
      onTap: onBalanceTap,
      semanticsLabel:
          '${l10n.financeBalance}: ${FormatPrefs.formatMoney(totals.balanceAmount, symbol: symbol)}',
      value: MoneyText(
        totals.balanceAmount,
        currencySymbol: symbol,
        signed: true,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: balance.isNegative
              ? colors.dangerText
              : colors.textPrimary,
        ),
      ),
    );
    final savingsValue = savingsRate == null
        ? Text(
            l10n.financeNoComparableData,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          )
        : Text(
            '${(savingsRate! * 100).toStringAsFixed(0)}%',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          );
    final savingsCard = FinanceKpiCard(
      label: l10n.financeSavingsRateLabel,
      icon: Icons.savings_outlined,
      color: colors.accent,
      supportingText: savingsRate == null
          ? l10n.financeNoComparableData
          : '${l10n.financeBalance} / ${l10n.financeIncome}',
      onTap: onSavingsTap,
      semanticsLabel:
          '${l10n.financeSavingsRateLabel}: ${savingsRate == null ? l10n.financeNoComparableData : '${(savingsRate! * 100).toStringAsFixed(0)}%'}',
      value: savingsValue,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        if (wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: incomeCard),
                  const SizedBox(width: 10),
                  Expanded(child: expenseCard),
                  const SizedBox(width: 10),
                  Expanded(child: balanceCard),
                ],
              ),
              const SizedBox(height: 10),
              savingsCard,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            incomeCard,
            const SizedBox(height: 8),
            expenseCard,
            const SizedBox(height: 8),
            balanceCard,
            const SizedBox(height: 8),
            savingsCard,
          ],
        );
      },
    );
  }
}

class _CashFlowSection extends StatelessWidget {
  final FinanceProvider provider;
  final int year;
  final String symbol;
  final bool showBalanceLine;

  const _CashFlowSection({
    required this.provider,
    required this.year,
    required this.symbol,
    required this.showBalanceLine,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final monthlyIncome = provider.getMonthlyTotals(
      year,
      type: TransactionType.income,
    );
    final monthlyExpenses = provider.getMonthlyTotals(
      year,
      type: TransactionType.expense,
    );
    final hasData =
        monthlyIncome.values.any((value) => value > 0) ||
        monthlyExpenses.values.any((value) => value > 0);
    final totalIncome = provider.getTotalIncome(
      provider.getTransactionsForYear(year),
    );
    final totalExpenses = provider.getTotalExpenses(
      provider.getTransactionsForYear(year),
    );
    final summary =
        '${l10n.financeIncome}: ${FormatPrefs.formatMoney(totalIncome, symbol: symbol)}; '
        '${l10n.financeExpense}: ${FormatPrefs.formatMoney(totalExpenses, symbol: symbol)} ($year).';
    final months = [
      for (var month = 1; month <= 12; month++)
        DateFormat.MMM(l10n.localeName).format(DateTime(2024, month)),
    ];
    final tableRows = [
      for (var month = 1; month <= 12; month++)
        [
          months[month - 1],
          FormatPrefs.formatMoneyWhole(
            monthlyIncome[month] ?? 0,
            symbol: symbol,
          ),
          FormatPrefs.formatMoneyWhole(
            monthlyExpenses[month] ?? 0,
            symbol: symbol,
          ),
        ],
    ];
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final animation = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 280);

    if (!hasData) {
      return FinanceSurface(
        child: Text(
          l10n.financeEmptyPeriod,
          style: TextStyle(fontSize: 13, color: colors.textSecondary),
        ),
      );
    }

    final highest = <double>[
      ...monthlyIncome.values,
      ...monthlyExpenses.values,
    ].fold<double>(0, (max, value) => value > max ? value : max);
    final scale = ChartScale.forMax(highest, divisions: 4);

    Widget barChart() => SizedBox(
      height: 190,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: scale.maxY,
          barTouchData: BarTouchData(enabled: true),
          titlesData: FlTitlesData(
            show: true,
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 50,
                interval: scale.interval,
                getTitlesWidget: (value, _) {
                  if (value <= 0 || value > scale.maxY) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    axisSide: AxisSide.left,
                    space: 6,
                    child: Text(
                      FormatPrefs.formatMoneyCompact(value, symbol: symbol),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (value, _) {
                  final month = value.toInt();
                  if (month < 1 || month > 12) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    axisSide: AxisSide.bottom,
                    space: 6,
                    child: Text(
                      months[month - 1],
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                  );
                },
              ),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: scale.interval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: colors.border.withValues(alpha: 0.35),
              strokeWidth: 1,
              dashArray: const [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          barGroups: List.generate(12, (index) {
            final month = index + 1;
            return BarChartGroupData(
              x: month,
              barsSpace: 3,
              barRods: [
                BarChartRodData(
                  toY: monthlyIncome[month] ?? 0,
                  width: 7,
                  color: colors.green,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
                BarChartRodData(
                  toY: monthlyExpenses[month] ?? 0,
                  width: 7,
                  color: colors.red,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            );
          }),
        ),
        duration: animation,
      ),
    );

    final children = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.financeEvolution,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
          _Legend(color: colors.green, label: l10n.financeIncome),
          const SizedBox(width: 10),
          _Legend(color: colors.red, label: l10n.financeExpense),
        ],
      ),
      const SizedBox(height: 10),
      FinanceChartFrame(
        title: l10n.financeCashFlow,
        semanticSummary: summary,
        tableColumns: [
          l10n.financePeriod,
          l10n.financeIncome,
          l10n.financeExpense,
        ],
        tableRows: tableRows,
        child: barChart(),
      ),
      if (showBalanceLine) ...[
        const SizedBox(height: 10),
        _MonthlyBalanceChart(
          year: year,
          monthlyIncome: monthlyIncome,
          monthlyExpenses: monthlyExpenses,
          symbol: symbol,
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _MonthlyBalanceChart extends StatelessWidget {
  final int year;
  final Map<int, double> monthlyIncome;
  final Map<int, double> monthlyExpenses;
  final String symbol;

  const _MonthlyBalanceChart({
    required this.year,
    required this.monthlyIncome,
    required this.monthlyExpenses,
    required this.symbol,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final values = <int, double>{
      for (var month = 1; month <= 12; month++)
        month: (monthlyIncome[month] ?? 0) - (monthlyExpenses[month] ?? 0),
    };
    final maxAbs = values.values.fold<double>(
      0,
      (max, value) => value.abs() > max ? value.abs() : max,
    );
    if (maxAbs <= 0) return const SizedBox.shrink();
    final scale = ChartScale.forMax(maxAbs, divisions: 4);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final months = [
      for (var month = 1; month <= 12; month++)
        DateFormat.MMM(l10n.localeName).format(DateTime(2024, month)),
    ];
    final spots = [
      for (var month = 1; month <= 12; month++)
        FlSpot(month.toDouble(), values[month] ?? 0),
    ];
    final last = values[12] ?? 0;
    return FinanceChartFrame(
      title: l10n.financeMonthlyBalance('$year'),
      semanticSummary:
          '${l10n.financeBalance}: ${FormatPrefs.formatMoney(last, symbol: symbol)} ($year).',
      tableColumns: [l10n.financePeriod, l10n.financeBalance],
      tableRows: [
        for (var month = 1; month <= 12; month++)
          [
            months[month - 1],
            FormatPrefs.formatMoneyWhole(values[month] ?? 0, symbol: symbol),
          ],
      ],
      child: SizedBox(
        height: 180,
        child: LineChart(
          LineChartData(
            minX: 1,
            maxX: 12,
            minY: -scale.maxY,
            maxY: scale.maxY,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: scale.interval,
              getDrawingHorizontalLine: (value) => FlLine(
                color: colors.border.withValues(alpha: 0.35),
                strokeWidth: 1,
                dashArray: const [4, 4],
              ),
            ),
            extraLinesData: ExtraLinesData(
              horizontalLines: [
                HorizontalLine(
                  y: 0,
                  color: colors.textTertiary.withValues(alpha: 0.55),
                  strokeWidth: 1,
                ),
              ],
            ),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 50,
                  interval: scale.interval,
                  getTitlesWidget: (value, _) {
                    if (value == 0 || value.abs() > scale.maxY) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      axisSide: AxisSide.left,
                      space: 6,
                      child: Text(
                        FormatPrefs.formatMoneyCompact(value, symbol: symbol),
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  interval: 1,
                  getTitlesWidget: (value, _) {
                    final month = value.toInt();
                    if (month < 1 || month > 12) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      axisSide: AxisSide.bottom,
                      space: 6,
                      child: Text(
                        months[month - 1],
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    );
                  },
                ),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: colors.blue,
                barWidth: 2.5,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: colors.blue.withValues(alpha: 0.10),
                ),
              ),
            ],
          ),
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 280),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;

  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _RecentActivitySection extends StatelessWidget {
  final List<FinanceTransaction> transactions;
  final FinanceProvider provider;
  final String symbol;
  final VoidCallback onOpenTransactions;
  final VoidCallback onAddTransaction;

  const _RecentActivitySection({
    required this.transactions,
    required this.provider,
    required this.symbol,
    required this.onOpenTransactions,
    required this.onAddTransaction,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final recent = transactions.take(5).toList();
    return FinanceSurface(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.financeRecentActivity,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenTransactions,
                style: TextButton.styleFrom(
                  foregroundColor: colors.accentText,
                  minimumSize: const Size(44, 40),
                ),
                child: Text(
                  l10n.financeSeeAll,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              IconButton(
                tooltip: l10n.financeAdd,
                onPressed: onAddTransaction,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(Icons.add_rounded, color: colors.accentText),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                l10n.financeEmptyPeriod,
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
            )
          else
            for (final transaction in recent)
              FinanceTransactionTile(
                transaction: transaction,
                currencySymbol: symbol,
                categoryColor: provider.transactionCategoryColor(transaction),
                categoryIcon: provider.transactionCategoryIcon(transaction),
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
                onSharePdf: () =>
                    shareFinanceTransactionPdf(context, transaction),
                onToggleFavorite: () => provider.toggleFavorite(transaction.id),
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
              ),
        ],
      ),
    );
  }
}

class _CategoriesSection extends StatelessWidget {
  final List<FinanceTransaction> transactions;
  final FinanceProvider provider;
  final String symbol;
  final ValueChanged<String> onOpenCategory;

  const _CategoriesSection({
    required this.transactions,
    required this.provider,
    required this.symbol,
    required this.onOpenCategory,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final grouped = provider.expensesByCategory(transactions);
    final entries = grouped.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (sum, entry) => sum + entry.value);
    final visible = entries.take(5).toList();
    final others = entries
        .skip(5)
        .fold<double>(0, (sum, entry) => sum + entry.value);
    final summaryEntries = [
      ...visible,
      if (others > 0) MapEntry(l10n.financeChartOthers, others),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceSectionHeader(
          title: l10n.financeExpensesByCategory,
          icon: Icons.pie_chart_outline_rounded,
        ),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          FinanceSurface(
            child: Text(
              l10n.financeAnalysisEmpty,
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
          )
        else
          FinanceSurface(
            child: Column(
              children: [
                for (final entry in summaryEntries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: entry.key == l10n.financeChartOthers
                          ? null
                          : () => onOpenCategory(entry.key),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: provider
                                      .getCategoryColor(entry.key)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  provider.getCategoryIcon(entry.key),
                                  size: 15,
                                  color: provider.getCategoryColor(entry.key),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                formatSharePercent(
                                  FinanceMetrics.sharePercent(
                                    entry.value,
                                    total,
                                  ),
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              MoneyText(
                                entry.value,
                                currencySymbol: symbol,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          FinanceProgressBar(
                            value: total > 0 ? entry.value / total : 0,
                            color: provider.getCategoryColor(entry.key),
                            semanticsLabel: entry.key,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BudgetOverviewCard extends StatelessWidget {
  final BudgetEvaluation evaluation;
  final FinancePeriod budgetPeriod;
  final FinanceProvider provider;
  final String symbol;
  final VoidCallback onTap;
  final VoidCallback onOpenBudget;

  const _BudgetOverviewCard({
    required this.evaluation,
    required this.budgetPeriod,
    required this.provider,
    required this.symbol,
    required this.onTap,
    required this.onOpenBudget,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final monthLabel = DateFormat.yMMMM(
      l10n.localeName,
    ).format(budgetPeriod.start);
    final over = evaluation.isOverPlannedExpenses;
    final percent = evaluation.plannedExpensesPercent;
    return FinanceSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: colors.accentText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.financeMonthlyBudget,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      monthLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.financeConfigure,
                onPressed: onTap,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(Icons.edit_outlined, color: colors.accentText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!evaluation.hasBudget) ...[
            Text(
              l10n.financeTapToSetBudget,
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _MiniMetric(
                    label: l10n.financePlannedIncome,
                    value: '—',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniMetric(
                    label: l10n.financePlannedExpenses,
                    value: '—',
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _MiniMetric(
                    label: l10n.financePlannedIncome,
                    value: null,
                    amount: evaluation.plannedIncome.amount,
                    symbol: symbol,
                    color: colors.green,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniMetric(
                    label: l10n.financePlannedExpenses,
                    value: null,
                    amount: evaluation.plannedExpenses.amount,
                    symbol: symbol,
                    color: colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${l10n.financeSpent}: ${FormatPrefs.formatMoney(evaluation.actualExpenses.amount, symbol: symbol)}'
              '${percent == null ? '' : ' · ${l10n.financeConsumedPercent(percent)}'}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: over
                    ? colors.readableText(colors.red)
                    : colors.textSecondary,
              ),
            ),
            if (percent != null) ...[
              const SizedBox(height: 6),
              FinanceProgressBar(
                value: percent / 100,
                color: over ? colors.red : colors.accent,
                semanticsLabel: l10n.financePlannedExpenses,
              ),
              const SizedBox(height: 4),
              Text(
                over
                    ? '${l10n.financeOverLimit}: ${FormatPrefs.formatMoney(evaluation.plannedExpenseExcess.amount, symbol: symbol)}'
                    : '${l10n.financeRemaining}: ${FormatPrefs.formatMoney(evaluation.plannedExpenseRemaining.amount, symbol: symbol)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: over
                      ? colors.readableText(colors.red)
                      : colors.readableText(colors.green),
                ),
              ),
            ],
            if (evaluation.limits.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final limit in evaluation.limitsByConsumption.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              limit.categoryName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '${limit.isOverLimit ? l10n.financeExcess : l10n.financeRemaining}: ',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.textSecondary,
                            ),
                          ),
                          MoneyText(
                            (limit.isOverLimit ? limit.excess : limit.remaining)
                                .amount,
                            currencySymbol: symbol,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: limit.isOverLimit
                                  ? colors.readableText(colors.red)
                                  : colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FinanceProgressBar(
                        value: limit.consumedRatio ?? 0,
                        color: limit.isOverLimit ? colors.red : colors.accent,
                        height: 6,
                        semanticsLabel: limit.categoryName,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${limit.consumedPercent}% · ${limit.isOverLimit ? l10n.financeOverLimit : l10n.financeWithinLimit}',
                        style: TextStyle(
                          fontSize: 11,
                          color: limit.isOverLimit
                              ? colors.readableText(colors.red)
                              : colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              if (evaluation.limits.length > 3)
                Text(
                  '+${evaluation.limits.length - 3}',
                  style: TextStyle(fontSize: 12, color: colors.textTertiary),
                ),
            ],
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onOpenBudget,
              style: TextButton.styleFrom(
                foregroundColor: colors.accentText,
                minimumSize: const Size(44, 40),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Text(
                l10n.financeBudget,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String? value;
  final double? amount;
  final String symbol;
  final Color? color;

  const _MiniMetric({
    required this.label,
    this.value,
    this.amount,
    this.symbol = '€',
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: colors.textSecondary),
          ),
          const SizedBox(height: 2),
          if (value != null)
            Text(
              value!,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            )
          else
            MoneyText(
              amount ?? 0,
              currencySymbol: symbol,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
        ],
      ),
    );
  }
}

class _PatrimonyOverviewCard extends StatelessWidget {
  final FinanceProvider provider;
  final String symbol;
  final VoidCallback onTap;

  const _PatrimonyOverviewCard({
    required this.provider,
    required this.symbol,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final current = provider.currentPatrimony;
    final valuedAt = provider.patrimonyValuedAt;
    return FinanceSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: colors.accentText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.financePatrimonyEstimated,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.textTertiary),
            ],
          ),
          const SizedBox(height: 8),
          MoneyText(
            current,
            currencySymbol: symbol,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: current < 0
                  ? colors.readableText(colors.red)
                  : colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.financePatrimonyEstimatedHint,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.financePatrimonyValuedOn(FormatPrefs.formatDate(valuedAt)),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          if (provider.assets.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              l10n.financePatrimonyEmptyMsg,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecurringOverviewCard extends StatelessWidget {
  final FinanceProvider provider;
  final String symbol;
  final VoidCallback onTap;

  const _RecurringOverviewCard({
    required this.provider,
    required this.symbol,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final active =
        provider.recurringTransactions.where((rule) => rule.isActive).toList()
          ..sort((a, b) => a.nextOccurrence.compareTo(b.nextOccurrence));
    final next = active.take(3).toList();
    return FinanceSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.autorenew_rounded, size: 18, color: colors.accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.financeUpcomingRecurring,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onTap,
                style: TextButton.styleFrom(
                  foregroundColor: colors.accentText,
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  l10n.financeRecurring,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (next.isEmpty)
            Text(
              l10n.financeNoRecurringMsg,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: colors.textSecondary,
              ),
            )
          else
            for (final rule in next)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rule.description.trim().isNotEmpty
                                ? rule.description.trim()
                                : rule.category,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            '${rule.category} · ${l10n.financeNext}: '
                            '${DateFormat.MMMd(l10n.localeName).format(rule.nextOccurrence)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    MoneyText(
                      rule.type == TransactionType.income
                          ? rule.amount
                          : -rule.amount,
                      currencySymbol: symbol,
                      signed: true,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.readableText(
                          rule.type == TransactionType.income
                              ? colors.green
                              : colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
