// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/monthly_budget.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../recurring/recurring_transactions_screen.dart';
import '../widgets/budget_dialog.dart';
import '../../../../utils/format_prefs.dart';
import '../widgets/category_manager_dialog.dart';
import '../../../../widgets/keyboard_aware_padding.dart';
import '../../domain/calculators/budget_evaluator.dart';
import '../../domain/value_objects/finance_period.dart';
import '../shared/finance_category_ui.dart';
import '../shared/finance_page_header.dart';
import '../shared/finance_progress_bar.dart';
import '../shared/finance_states.dart';
import '../shared/finance_surface.dart';
import '../shared/money_text.dart';
import '../../../../widgets/app_chrome.dart';

class FinanceBudgetView extends StatefulWidget {
  final FinancePeriod period;
  final ValueChanged<FinancePeriod> onPeriodChanged;

  const FinanceBudgetView({
    super.key,
    required this.period,
    required this.onPeriodChanged,
  });

  @override
  State<FinanceBudgetView> createState() => _FinanceBudgetViewState();
}

class _FinanceBudgetViewState extends State<FinanceBudgetView> {
  bool _sortByExcess = false;

  Future<void> _openBudgetDialog(
    BuildContext context,
    FinanceProvider provider,
    int year,
    int month, {
    MonthlyBudget? seedBudget,
  }) {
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
          year: year,
          month: month,
          seedBudget: seedBudget,
        ),
      ),
    );
  }

  void _openRecurring(BuildContext context) {
    Navigator.of(context).push(
      appChromeRoute<void>(
        builder: (_) => const RecurringTransactionsScreen(),
      ),
    );
  }

  void _openCategories(BuildContext context, FinanceProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CategoryManagerDialog(provider: provider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final symbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final monthPeriod = FinancePeriod.month(
      widget.period.year,
      widget.period.month,
    );
    final year = monthPeriod.year;
    final month = monthPeriod.month;
    final monthLabel = DateFormat.yMMMM(
      l10n.localeName,
    ).format(monthPeriod.start);

    if (!provider.isLoaded) {
      return provider.loadFailed
          ? FinanceErrorState(onRetry: provider.loadTransactions)
          : const FinanceLoadingState(itemCount: 4);
    }

    final budget = provider.getBudgetForMonth(year, month);
    final previousMonth = monthPeriod.previous();
    final previousBudget = budget == null
        ? provider.getBudgetForMonth(previousMonth.year, previousMonth.month)
        : null;
    final monthTransactions = provider.getTransactionsForMonth(year, month);
    final evaluation = BudgetEvaluator.evaluate(
      year: year,
      month: month,
      budget: budget,
      transactions: provider.transactions,
      spendingByCategoryId: provider.expensesByCategoryId(monthTransactions),
      spendingByCategoryName: provider.expensesByCategory(monthTransactions),
      categoryNamesById: {
        for (final category in provider.categories) category.id: category.name,
      },
    );
    final limits = _sortByExcess
        ? evaluation.limitsByExcess
        : evaluation.limitsByConsumption;
    final budgetIssues = provider.categoryIssues
        .where((issue) => issue.kind.name == 'budgetLimit')
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        FinanceSectionHeader(
          title: l10n.financeMonthlyBudget,
          subtitle: monthLabel,
          icon: Icons.account_balance_wallet_outlined,
        ),
        const SizedBox(height: 10),
        FinanceSurface(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              IconButton(
                tooltip: l10n.previousPeriod,
                onPressed: () => widget.onPeriodChanged(monthPeriod.previous()),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.nextPeriod,
                onPressed: () => widget.onPeriodChanged(monthPeriod.next()),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              IconButton(
                tooltip: l10n.today,
                onPressed: () {
                  final now = DateTime.now();
                  widget.onPeriodChanged(
                    FinancePeriod.month(now.year, now.month),
                  );
                },
                icon: const Icon(Icons.today_outlined),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () =>
                  _openBudgetDialog(context, provider, year, month),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: Text(budget == null ? l10n.financeConfigure : l10n.edit),
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                minimumSize: const Size(0, 44),
              ),
            ),
            if (previousBudget != null)
              OutlinedButton.icon(
                onPressed: () => _openBudgetDialog(
                  context,
                  provider,
                  year,
                  month,
                  seedBudget: previousBudget,
                ),
                icon: const Icon(Icons.copy_all_outlined, size: 17),
                label: Text(l10n.financeReusePreviousBudget),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
            OutlinedButton.icon(
              onPressed: () => _openRecurring(context),
              icon: const Icon(Icons.autorenew_rounded, size: 17),
              label: Text(l10n.financeRecurring),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            ),
          ],
        ),
        if (budgetIssues.isNotEmpty) ...[
          const SizedBox(height: 10),
          FinanceSurface(
            borderColor: colors.orange.withValues(alpha: 0.5),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: colors.orange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.financeUnresolvedCategoriesHint,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _openCategories(context, provider),
                  child: Text(l10n.financeResolveCategory),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _PlannedSummary(
          evaluation: evaluation,
          symbol: symbol,
          onEdit: () => _openBudgetDialog(context, provider, year, month),
        ),
        const SizedBox(height: 12),
        if (evaluation.limits.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: FinanceSectionHeader(
                  title: l10n.financeCategoryLimits,
                  icon: Icons.category_outlined,
                ),
              ),
              PopupMenuButton<bool>(
                tooltip: l10n.financeCategoryLimits,
                initialValue: _sortByExcess,
                onSelected: (value) => setState(() => _sortByExcess = value),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: false,
                    child: Text(l10n.financeHighestSpending),
                  ),
                  PopupMenuItem(
                    value: true,
                    child: Text(l10n.financeHighestExcess),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sort_rounded,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _sortByExcess
                            ? l10n.financeHighestExcess
                            : l10n.financeHighestSpending,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final limit in limits)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _BudgetLimitCard(
                evaluation: limit,
                provider: provider,
                symbol: symbol,
              ),
            ),
        ] else
          FinanceSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.financeCategoryLimits,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.financeCategoryLimitsHint,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PlannedSummary extends StatelessWidget {
  final BudgetEvaluation evaluation;
  final String symbol;
  final VoidCallback onEdit;

  const _PlannedSummary({
    required this.evaluation,
    required this.symbol,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final plannedExpensesPercent = evaluation.plannedExpensesPercent;
    final over = evaluation.isOverPlannedExpenses;
    final statusText = evaluation.plannedExpenses.isZero
        ? l10n.financeNoComparableData
        : over
        ? l10n.financeOverLimit
        : l10n.financeWithinLimit;
    return FinanceSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.financePeriodSummary,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Icon(
                evaluation.plannedExpenses.isZero
                    ? Icons.info_outline_rounded
                    : over
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline,
                size: 18,
                color: evaluation.plannedExpenses.isZero
                    ? colors.textSecondary
                    : over
                    ? colors.red
                    : colors.green,
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 360;
              final income = _PlannedTile(
                label: l10n.financePlannedIncome,
                amount: evaluation.plannedIncome.amount,
                symbol: symbol,
                icon: Icons.arrow_downward_rounded,
                color: colors.green,
              );
              final expenses = _PlannedTile(
                label: l10n.financePlannedExpenses,
                amount: evaluation.plannedExpenses.amount,
                symbol: symbol,
                icon: Icons.arrow_upward_rounded,
                color: colors.red,
              );
              if (stacked) {
                return Column(
                  children: [income, const SizedBox(height: 8), expenses],
                );
              }
              return Row(
                children: [
                  Expanded(child: income),
                  const SizedBox(width: 8),
                  Expanded(child: expenses),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _InlineMetric(
                label: l10n.financeSpent,
                value: evaluation.actualExpenses.amount,
                symbol: symbol,
                color: over ? colors.red : colors.textPrimary,
              ),
              _InlineMetric(
                label: l10n.financeIncome,
                value: evaluation.actualIncome.amount,
                symbol: symbol,
                color: colors.green,
              ),
              if (!evaluation.plannedExpenses.isZero)
                _InlineMetric(
                  label: over ? l10n.financeExcess : l10n.financeRemaining,
                  value:
                      (over
                              ? evaluation.plannedExpenseExcess
                              : evaluation.plannedExpenseRemaining)
                          .amount,
                  symbol: symbol,
                  color: over ? colors.red : colors.green,
                ),
            ],
          ),
          if (plannedExpensesPercent != null) ...[
            const SizedBox(height: 10),
            FinanceProgressBar(
              value: plannedExpensesPercent / 100,
              color: over ? colors.red : colors.accent,
              semanticsLabel:
                  '${l10n.financePlannedExpenses}: $plannedExpensesPercent%',
            ),
            const SizedBox(height: 6),
            Text(
              '${l10n.financeConsumedPercent(plannedExpensesPercent)} · $statusText',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: over
                    ? colors.readableText(colors.red)
                    : colors.textSecondary,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              l10n.financeTapToSetBudget,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlannedTile extends StatelessWidget {
  final String label;
  final double amount;
  final String symbol;
  final IconData icon;
  final Color color;

  const _PlannedTile({
    required this.label,
    required this.amount,
    required this.symbol,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: colors.readableText(color)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
                const SizedBox(height: 2),
                MoneyText(
                  amount,
                  currencySymbol: symbol,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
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

class _InlineMetric extends StatelessWidget {
  final String label;
  final double value;
  final String symbol;
  final Color color;

  const _InlineMetric({
    required this.label,
    required this.value,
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
          style: TextStyle(fontSize: 12, color: colors.textSecondary),
        ),
        MoneyText(
          value,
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

class _BudgetLimitCard extends StatelessWidget {
  final BudgetLimitEvaluation evaluation;
  final FinanceProvider provider;
  final String symbol;

  const _BudgetLimitCard({
    required this.evaluation,
    required this.provider,
    required this.symbol,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final category = provider.categoryById(evaluation.categoryId);
    final name = category?.name ?? evaluation.categoryName;
    final color = category != null
        ? Color(category.colorValue)
        : colors.textSecondary;
    final icon = category != null
        ? FinanceCategoryUi.iconData(category.icon)
        : Icons.category_outlined;
    final over = evaluation.isOverLimit;
    final ratio = evaluation.consumedRatio ?? 0;
    final percent = evaluation.consumedPercent;
    return FinanceSurface(
      padding: const EdgeInsets.all(14),
      borderColor: over ? colors.red.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.financeConsumedPercent(percent)} · '
                      '${over ? l10n.financeOverLimit : l10n.financeWithinLimit}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: over
                            ? colors.readableText(colors.red)
                            : colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      evaluation.actual.amount,
                      currencySymbol: symbol,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: over
                            ? colors.readableText(colors.red)
                            : colors.textPrimary,
                      ),
                    ),
                    Text(
                      'de ${FormatPrefs.formatMoneyWhole(evaluation.limit.amount, symbol: symbol)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FinanceProgressBar(
            value: ratio,
            color: over ? colors.red : colors.accent,
            semanticsLabel:
                '$name: $percent% (${over ? l10n.financeOverLimit : l10n.financeWithinLimit})',
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                over ? Icons.warning_amber_rounded : Icons.savings_outlined,
                size: 15,
                color: over ? colors.red : colors.textTertiary,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  over ? l10n.financeExcess : l10n.financeRemaining,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ),
              MoneyText(
                (over ? evaluation.excess : evaluation.remaining).amount,
                currencySymbol: symbol,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: over
                      ? colors.readableText(colors.red)
                      : colors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
