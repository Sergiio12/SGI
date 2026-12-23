// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/book.dart';
import '../../models/finance_transaction.dart';
import '../../models/trip.dart';
import '../../providers/books_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/media_provider.dart';
import '../../providers/game_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trips_provider.dart';
import '../../utils/calendar_day.dart';
import '../../utils/format_prefs.dart';
import '../../features/finance/domain/calculators/finance_metrics.dart';
import '../../features/finance/presentation/shared/finance_category_ui.dart';
import '../../features/finance/presentation/shared/finance_chart_frame.dart';
import '../../widgets/charts/chart_scale.dart';
import '../../widgets/stat_tile.dart';

/// Independent statistics screens. Each one reads a single provider and shows
/// its own charts, so a slow or failed collection never empties another
/// module's numbers.
enum FinanceStatsFocus { overview, income, expenses, savings }

class FinanceStatsScreen extends StatefulWidget {
  final FinanceStatsFocus focus;
  final bool embedded;
  final int? initialYear;

  const FinanceStatsScreen({
    super.key,
    this.focus = FinanceStatsFocus.overview,
    this.embedded = false,
    this.initialYear,
  });

  @override
  State<FinanceStatsScreen> createState() => _FinanceStatsScreenState();
}

class _FinanceStatsScreenState extends State<FinanceStatsScreen> {
  late FinanceStatsFocus _focus;
  late int _year;
  bool _last12Months = false;

  @override
  void initState() {
    super.initState();
    _focus = widget.focus;
    _year = widget.initialYear ?? DateTime.now().year;
  }

  @override
  void didUpdateWidget(covariant FinanceStatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focus != widget.focus) _focus = widget.focus;
    if (oldWidget.initialYear != widget.initialYear &&
        widget.initialYear != null) {
      _year = widget.initialYear!;
    }
  }

  String _bestMonth(
    Map<int, double> values,
    List<String> labels,
    String symbol,
  ) {
    if (values.isEmpty) return '—';
    final best = values.entries.reduce((a, b) => b.value > a.value ? b : a);
    if (best.value <= 0) return '—';
    final index = (best.key - 1).clamp(0, labels.length - 1);
    return '${labels[index]}'
        ' · ${FormatPrefs.formatMoneyWhole(best.value, symbol: symbol)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final finance = context.watch<FinanceProvider>();
    final symbol = context.select<SettingsProvider, String>(
      (settings) => settings.currencySymbol,
    );
    final title = switch (_focus) {
      FinanceStatsFocus.overview => l10n.statsFinanceTitle,
      FinanceStatsFocus.income => l10n.statsFinanceIncomeTitle,
      FinanceStatsFocus.expenses => l10n.statsFinanceExpenseTitle,
      FinanceStatsFocus.savings => l10n.statsFinanceSavingsTitle,
    };
    if (!finance.isLoaded) {
      return _StatsPage(
        title: title,
        embedded: widget.embedded,
        isLoaded: () => finance.isLoaded,
        onRefresh: finance.loadTransactions,
        children: [
          if (finance.loadFailed)
            _LoadFailed(onRetry: finance.loadTransactions)
          else
            const _Loading(),
        ],
      );
    }

    final year = _year;
    final now = DateTime.now();
    final rolling = _last12Months;
    final DateTime rangeStart;
    final DateTime rangeEnd;
    if (rolling && year == now.year) {
      rangeStart = DateTime(now.year, now.month - 11);
      rangeEnd = DateTime(now.year, now.month + 1);
    } else {
      rangeStart = DateTime(year);
      rangeEnd = DateTime(year + 1);
    }
    final previousStart = DateTime(rangeStart.year - 1, rangeStart.month);
    final previousEnd = DateTime(rangeEnd.year - 1, rangeEnd.month);
    bool inRange(DateTime date, DateTime start, DateTime end) =>
        !date.isBefore(start) && date.isBefore(end);
    final yearTransactions = finance.transactions
        .where((t) => inRange(t.date, rangeStart, rangeEnd))
        .toList();
    final previousTransactions = finance.transactions
        .where((t) => inRange(t.date, previousStart, previousEnd))
        .toList();
    final monthLabels = [
      for (var index = 0; index < 12; index++)
        DateFormat.MMM(l10n.localeName).format(
          DateTime(
            rolling ? rangeStart.year : 2024,
            (rolling ? rangeStart.month : 1) + index,
          ),
        ),
    ];
    final income = <int, double>{for (var m = 1; m <= 12; m++) m: 0};
    final expenses = <int, double>{for (var m = 1; m <= 12; m++) m: 0};
    for (final transaction in yearTransactions) {
      final bucket = rolling
          ? (transaction.date.year - rangeStart.year) * 12 +
                (transaction.date.month - rangeStart.month) +
                1
          : transaction.date.month;
      if (bucket < 1 || bucket > 12) continue;
      final target = transaction.type == TransactionType.income
          ? income
          : expenses;
      target[bucket] = (target[bucket] ?? 0) + transaction.amount;
    }
    final yearIncome = finance.getTotalIncome(yearTransactions);
    final yearExpenses = finance.getTotalExpenses(yearTransactions);
    final previousIncome = finance.getTotalIncome(previousTransactions);
    final previousExpenses = finance.getTotalExpenses(previousTransactions);
    final incomeCategories = finance.incomeByCategory(yearTransactions);
    final expenseCategories = finance.expensesByCategory(yearTransactions);
    final activeMonths = <int>{
      for (final transaction in yearTransactions)
        rolling
            ? (transaction.date.year - rangeStart.year) * 12 +
                  (transaction.date.month - rangeStart.month) +
                  1
            : transaction.date.month,
    };
    final monthCount = activeMonths.isEmpty ? 1 : activeMonths.length;
    final monthAverageCount = activeMonths.length;
    final totals = FinanceMetrics.totals(yearTransactions);
    final net = totals.balanceAmount;
    final savingsRate = totals.savingsRate;
    final savingsPercent = savingsRate == null
        ? null
        : '${(savingsRate * 100).toStringAsFixed(0)}%';
    final positiveMonths = List.generate(12, (index) {
      final month = index + 1;
      return (income[month] ?? 0) - (expenses[month] ?? 0) > 0;
    }).where((value) => value).length;
    final monthlySavings = <int, double>{
      for (var month = 1; month <= 12; month++)
        month: (income[month] ?? 0) - (expenses[month] ?? 0),
    };

    Widget flowCard() => FinanceChartFrame(
      title: rolling
          ? l10n.statsFinanceLast12Title
          : l10n.financeMonthlyBalance('$year'),
      semanticSummary:
          '${l10n.financeIncome}: ${FormatPrefs.formatMoneyWhole(yearIncome, symbol: symbol)}; '
          '${l10n.financeExpense}: ${FormatPrefs.formatMoneyWhole(yearExpenses, symbol: symbol)} ($year).',
      tableColumns: [
        l10n.financePeriod,
        l10n.financeIncome,
        l10n.financeExpense,
      ],
      tableRows: [
        for (var month = 1; month <= 12; month++)
          [
            monthLabels[month - 1],
            FormatPrefs.formatMoneyWhole(income[month] ?? 0, symbol: symbol),
            FormatPrefs.formatMoneyWhole(expenses[month] ?? 0, symbol: symbol),
          ],
      ],
      child: _MonthlyFlowChart(
        year: year,
        income: income,
        expenses: expenses,
        symbol: symbol,
        labels: monthLabels,
      ),
    );

    Widget categoryCard(
      String title,
      Map<String, double> data,
      Color Function(String) colorOf,
    ) => FinanceChartFrame(
      title: title,
      semanticSummary: data.isEmpty
          ? l10n.financeAnalysisEmpty
          : '$title: ${data.entries.map((entry) => '${entry.key} ${FormatPrefs.formatMoneyWhole(entry.value, symbol: symbol)}').join(', ')}',
      tableColumns: [l10n.financeCategory, l10n.financeAmount],
      tableRows: data.isEmpty
          ? const []
          : [
              for (final entry in data.entries)
                [
                  entry.key,
                  FormatPrefs.formatMoneyWhole(entry.value, symbol: symbol),
                ],
            ],
      child: data.isEmpty
          ? const _NoData()
          : _CategoryBreakdown(
              categories: data,
              symbol: symbol,
              colorOf: colorOf,
            ),
    );

    final savingsValue = savingsPercent ?? l10n.financeNoComparableData;
    final incomeChange = FinanceMetrics.changePercent(
      totals.income.cents,
      FinanceMetrics.totals(previousTransactions).income.cents,
    );
    final expenseChange = FinanceMetrics.changePercent(
      totals.expenses.cents,
      FinanceMetrics.totals(previousTransactions).expenses.cents,
    );
    String comparisonText(double? change, double previousValue) {
      if (previousValue == 0 || change == null) {
        return l10n.financeNoComparableData;
      }
      final sign = change > 0
          ? '+'
          : change < 0
          ? '−'
          : '';
      return '$sign${change.abs().toStringAsFixed(0)}%';
    }

    final previousLabel = '${year - 1}';
    final previousTotals = FinanceMetrics.totals(previousTransactions);
    final balanceChange = FinanceMetrics.changePercent(
      totals.balance.cents,
      previousTotals.balance.cents,
    );
    final comparison = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.financeComparedToPrevious(previousLabel),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              Text(
                '${l10n.financeIncome}: ${comparisonText(incomeChange, previousIncome)}',
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
              Text(
                '${l10n.financeExpense}: ${comparisonText(expenseChange, previousExpenses)}',
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
              Text(
                '${l10n.financeBalance}: ${comparisonText(balanceChange, previousTotals.balanceAmount)}',
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );

    final yearSelector = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.previousPeriod,
                onPressed: () => setState(() => _year--),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      l10n.statsFinanceRange,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                    Text(
                      '$year',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.nextPeriod,
                onPressed: () => setState(() => _year++),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(
                  l10n.statsFinanceFullYear,
                  style: const TextStyle(fontSize: 12),
                ),
                selected: !_last12Months,
                onSelected: (_) => setState(() => _last12Months = false),
              ),
              ChoiceChip(
                label: Text(
                  l10n.statsFinanceLast12Months,
                  style: const TextStyle(fontSize: 12),
                ),
                selected: _last12Months,
                onSelected: (_) => setState(() => _last12Months = true),
              ),
            ],
          ),
        ],
      ),
    );

    final children = <Widget>[
      yearSelector,
      ...switch (_focus) {
        FinanceStatsFocus.overview => <Widget>[
          _KpiGrid(
            entries: [
              _Kpi(
                label: l10n.financeIncome,
                icon: Icons.trending_up_rounded,
                value: FormatPrefs.formatMoneyWhole(yearIncome, symbol: symbol),
                color: colors.green,
              ),
              _Kpi(
                label: l10n.financeExpense,
                icon: Icons.trending_down_rounded,
                value: FormatPrefs.formatMoneyWhole(
                  yearExpenses,
                  symbol: symbol,
                ),
                color: colors.red,
              ),
              _Kpi(
                label: l10n.financeBalance,
                icon: Icons.account_balance_wallet_rounded,
                value: FormatPrefs.formatMoneyWhole(net, symbol: symbol),
                color: net < 0 ? colors.red : colors.green,
              ),
              _Kpi(
                label: l10n.financeSavingsRateLabel,
                icon: Icons.savings_rounded,
                value: savingsValue,
                color: savingsPercent == null
                    ? colors.textSecondary
                    : colors.accent,
                progress: savingsRate?.clamp(0.0, 1.0).toDouble(),
                progressLabel: savingsPercent,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.financeAverageOverActiveMonths(monthAverageCount),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          const SizedBox(height: 4),
          comparison,
          const SizedBox(height: 16),
          flowCard(),
          const SizedBox(height: 16),
          categoryCard(
            l10n.financeExpensesByCategory,
            expenseCategories,
            finance.getCategoryColor,
          ),
        ],
        FinanceStatsFocus.income => <Widget>[
          _KpiGrid(
            entries: [
              _Kpi(
                label: l10n.financeIncome,
                icon: Icons.trending_up_rounded,
                value: FormatPrefs.formatMoneyWhole(yearIncome, symbol: symbol),
                color: colors.green,
              ),
              _Kpi(
                label: l10n.statsFinanceMonthlyAverage,
                icon: Icons.calendar_month_rounded,
                value: FormatPrefs.formatMoneyWhole(
                  yearIncome / monthCount,
                  symbol: symbol,
                ),
                color: colors.blue,
              ),
              _Kpi(
                label: l10n.statsFinanceBestMonth,
                icon: Icons.emoji_events_rounded,
                value: _bestMonth(income, monthLabels, symbol),
                color: colors.accent,
              ),
              _Kpi(
                label: l10n.statsFinanceSources,
                icon: Icons.category_rounded,
                value: '${incomeCategories.length}',
                color: colors.orange,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.financeAverageOverActiveMonths(monthAverageCount),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          const SizedBox(height: 16),
          flowCard(),
          const SizedBox(height: 16),
          categoryCard(
            l10n.financeIncomeByCategory,
            incomeCategories,
            (_) => colors.green,
          ),
        ],
        FinanceStatsFocus.expenses => <Widget>[
          _KpiGrid(
            entries: [
              _Kpi(
                label: l10n.financeExpense,
                icon: Icons.trending_down_rounded,
                value: FormatPrefs.formatMoneyWhole(
                  yearExpenses,
                  symbol: symbol,
                ),
                color: colors.red,
              ),
              _Kpi(
                label: l10n.statsFinanceMonthlyAverage,
                icon: Icons.calendar_month_rounded,
                value: FormatPrefs.formatMoneyWhole(
                  yearExpenses / monthCount,
                  symbol: symbol,
                ),
                color: colors.orange,
              ),
              _Kpi(
                label: l10n.statsFinanceBestMonth,
                icon: Icons.emoji_events_rounded,
                value: _bestMonth(expenses, monthLabels, symbol),
                color: colors.accent,
              ),
              _Kpi(
                label: l10n.statsFinanceSources,
                icon: Icons.category_rounded,
                value: '${expenseCategories.length}',
                color: colors.blue,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.financeAverageOverActiveMonths(monthAverageCount),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          const SizedBox(height: 16),
          flowCard(),
          const SizedBox(height: 16),
          categoryCard(
            l10n.financeExpensesByCategory,
            expenseCategories,
            finance.getCategoryColor,
          ),
        ],
        FinanceStatsFocus.savings => <Widget>[
          _KpiGrid(
            entries: [
              _Kpi(
                label: l10n.financeSavingsRateLabel,
                icon: Icons.savings_rounded,
                value: savingsValue,
                color: savingsPercent == null
                    ? colors.textSecondary
                    : colors.accent,
                progress: savingsRate?.clamp(0.0, 1.0).toDouble(),
                progressLabel: savingsPercent,
              ),
              _Kpi(
                label: l10n.financeBalance,
                icon: Icons.account_balance_wallet_rounded,
                value: FormatPrefs.formatMoneyWhole(net, symbol: symbol),
                color: net < 0 ? colors.red : colors.green,
              ),
              _Kpi(
                label: l10n.statsFinanceBestMonth,
                icon: Icons.emoji_events_rounded,
                value: _bestMonth(monthlySavings, monthLabels, symbol),
                color: colors.blue,
              ),
              _Kpi(
                label: l10n.statsFinancePositiveMonths,
                icon: Icons.check_circle_outline_rounded,
                value: '$positiveMonths',
                color: colors.orange,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.financeAverageOverActiveMonths(monthAverageCount),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          const SizedBox(height: 16),
          flowCard(),
          const SizedBox(height: 16),
          categoryCard(
            l10n.financeExpensesByCategory,
            expenseCategories,
            finance.getCategoryColor,
          ),
        ],
      },
    ];

    return _StatsPage(
      title: title,
      embedded: widget.embedded,
      isLoaded: () => finance.isLoaded,
      onRefresh: finance.loadTransactions,
      children: children,
    );
  }
}

class MediaStatsScreen extends StatelessWidget {
  const MediaStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final media = context.watch<MediaProvider>();
    if (!media.isLoaded) return _buildLoading(context, media);

    final all = media.items.where((item) => !item.isDeleted).toList();
    final statuses = <String, int>{
      l10n.mediaStatusWatching: media.watchingItems.length,
      l10n.mediaStatusCompleted: media.completedItems.length,
      l10n.mediaStatusPlanned: media.plannedItems.length,
      l10n.statusPaused: media.onHoldItems.length,
      l10n.mediaStatusDropped: media.droppedItems.length,
    }..removeWhere((_, count) => count == 0);
    final rated = all.where((item) => item.externalRating != null).toList();
    final average = rated.isEmpty
        ? 0.0
        : rated.fold<double>(0, (sum, item) => sum + item.externalRating!) /
              rated.length;
    final genres = <String, int>{};
    for (final item in all) {
      for (final genre in item.genres) {
        final key = genre.trim();
        if (key.isEmpty) continue;
        genres[key] = (genres[key] ?? 0) + 1;
      }
    }
    final topGenres = genres.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _StatsPage(
      title: l10n.statsMediaTitle,
      isLoaded: () => media.isLoaded,
      onRefresh: media.loadItems,
      children: [
        _KpiGrid(
          entries: [
            _Kpi(
              label: l10n.total,
              icon: Icons.dataset_outlined,
              value: '${all.length}',
              color: colors.blue,
            ),
            _Kpi(
              label: l10n.mediaStatusWatching,
              icon: Icons.play_circle_outline_rounded,
              value: '${media.watchingItems.length}',
              color: colors.accent,
              progress: all.isEmpty
                  ? 0
                  : media.watchingItems.length / all.length,
              progressLabel: '${media.watchingItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.mediaStatusCompleted,
              icon: Icons.check_circle_outline_rounded,
              value: '${media.completedItems.length}',
              color: colors.green,
              progress: all.isEmpty
                  ? 0
                  : media.completedItems.length / all.length,
              progressLabel: '${media.completedItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.mediaStatusPlanned,
              icon: Icons.bookmark_border_rounded,
              value: '${media.plannedItems.length}',
              color: colors.blue,
              progress: all.isEmpty
                  ? 0
                  : media.plannedItems.length / all.length,
              progressLabel: '${media.plannedItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.statusPaused,
              icon: Icons.pause_circle_outline_rounded,
              value: '${media.onHoldItems.length}',
              color: colors.orange,
            ),
            _Kpi(
              label: l10n.statsAverageRating,
              icon: Icons.star_outline_rounded,
              value: average == 0 ? '—' : average.toStringAsFixed(1),
              color: colors.orange,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statusDistribution,
          child: statuses.isEmpty
              ? const _NoData()
              : _StatusDonut(
                  values: statuses.values.toList(),
                  labels: statuses.keys.toList(),
                  colors: [
                    colors.accent,
                    colors.green,
                    colors.blue,
                    colors.orange,
                    colors.red,
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statsTopGenres,
          child: topGenres.isEmpty
              ? const _NoData()
              : _RankedBars(
                  entries: topGenres.take(5).toList(),
                  color: colors.accent,
                ),
        ),
      ],
    );
  }

  Widget _buildLoading(BuildContext context, MediaProvider media) {
    return _StatsPage(
      title: AppLocalizations.of(context).statsMediaTitle,
      isLoaded: () => media.isLoaded,
      onRefresh: media.loadItems,
      children: [
        media.loadFailed
            ? _LoadFailed(onRetry: media.loadItems)
            : const _Loading(),
      ],
    );
  }
}

class GamesStatsScreen extends StatelessWidget {
  const GamesStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final games = context.watch<GameProvider>();
    if (!games.isLoaded) return _buildLoading(context, games);

    final all = games.items.where((item) => !item.isDeleted).toList();
    final statuses = <String, int>{
      l10n.gameStatusPlaying: games.playingItems.length,
      l10n.gameStatusCompleted: games.completedItems.length,
      l10n.gameStatusPlanned: games.plannedItems.length,
      l10n.statusPaused: games.onHoldItems.length,
      l10n.gameStatusDropped: games.droppedItems.length,
    }..removeWhere((_, count) => count == 0);
    final rated = all.where((item) => item.externalRating != null).toList();
    final average = rated.isEmpty
        ? 0.0
        : rated.fold<double>(0, (sum, item) => sum + item.externalRating!) /
              rated.length;
    final platforms = <String, int>{};
    for (final item in all) {
      for (final platform in item.platforms) {
        final key = platform.trim();
        if (key.isEmpty) continue;
        platforms[key] = (platforms[key] ?? 0) + 1;
      }
    }
    final topPlatforms = platforms.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _StatsPage(
      title: l10n.statsGamesTitle,
      isLoaded: () => games.isLoaded,
      onRefresh: games.loadItems,
      children: [
        _KpiGrid(
          entries: [
            _Kpi(
              label: l10n.total,
              icon: Icons.dataset_outlined,
              value: '${all.length}',
              color: colors.blue,
            ),
            _Kpi(
              label: l10n.gameStatusPlaying,
              icon: Icons.play_circle_outline_rounded,
              value: '${games.playingItems.length}',
              color: colors.accent,
              progress: all.isEmpty
                  ? 0
                  : games.playingItems.length / all.length,
              progressLabel: '${games.playingItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.gameStatusCompleted,
              icon: Icons.check_circle_outline_rounded,
              value: '${games.completedItems.length}',
              color: colors.green,
              progress: all.isEmpty
                  ? 0
                  : games.completedItems.length / all.length,
              progressLabel: '${games.completedItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.gameStatusPlanned,
              icon: Icons.bookmark_border_rounded,
              value: '${games.plannedItems.length}',
              color: colors.blue,
              progress: all.isEmpty
                  ? 0
                  : games.plannedItems.length / all.length,
              progressLabel: '${games.plannedItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.statusPaused,
              icon: Icons.pause_circle_outline_rounded,
              value: '${games.onHoldItems.length}',
              color: colors.orange,
            ),
            _Kpi(
              label: l10n.statsAverageRating,
              icon: Icons.star_outline_rounded,
              value: average == 0 ? '—' : average.toStringAsFixed(1),
              color: colors.orange,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statusDistribution,
          child: statuses.isEmpty
              ? const _NoData()
              : _StatusDonut(
                  values: statuses.values.toList(),
                  labels: statuses.keys.toList(),
                  colors: [
                    colors.accent,
                    colors.green,
                    colors.blue,
                    colors.orange,
                    colors.red,
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statsTopPlatforms,
          child: topPlatforms.isEmpty
              ? const _NoData()
              : _RankedBars(
                  entries: topPlatforms.take(5).toList(),
                  color: colors.accent,
                ),
        ),
      ],
    );
  }

  Widget _buildLoading(BuildContext context, GameProvider games) {
    return _StatsPage(
      title: AppLocalizations.of(context).statsGamesTitle,
      isLoaded: () => games.isLoaded,
      onRefresh: games.loadItems,
      children: [
        games.loadFailed
            ? _LoadFailed(onRetry: games.loadItems)
            : const _Loading(),
      ],
    );
  }
}

class BooksStatsScreen extends StatelessWidget {
  const BooksStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final books = context.watch<BooksProvider>();
    if (!books.isLoaded) return _buildLoading(context, books);

    final all = books.items.where((book) => !book.isDeleted).toList();
    final statuses = <String, int>{
      l10n.bookStatusReading: books.readingItems.length,
      l10n.bookStatusCompleted: books.completedItems.length,
      l10n.wantToRead: books.wantToReadItems.length,
      l10n.statusPaused: books.onHoldItems.length,
      l10n.bookStatusDropped: books.droppedItems.length,
    }..removeWhere((_, count) => count == 0);
    final pagesRead = all.fold<int>(0, (sum, book) {
      if (book.status == BookStatus.completed) {
        return sum + (book.pageCount ?? 0);
      }
      return sum + (book.currentPage ?? 0);
    });
    final rated = all.where((book) => book.personalRating != null).toList();
    final average = rated.isEmpty
        ? 0.0
        : rated.fold<double>(0, (sum, book) => sum + book.personalRating!) /
              rated.length;
    final reading = [...books.readingItems]
      ..sort((a, b) => b.progress.compareTo(a.progress));

    return _StatsPage(
      title: l10n.statsBooksTitle,
      isLoaded: () => books.isLoaded,
      onRefresh: books.loadItems,
      children: [
        _KpiGrid(
          entries: [
            _Kpi(
              label: l10n.total,
              icon: Icons.dataset_outlined,
              value: '${all.length}',
              color: colors.orange,
            ),
            _Kpi(
              label: l10n.bookStatusReading,
              icon: Icons.auto_stories_outlined,
              value: '${books.readingItems.length}',
              color: colors.blue,
              progress: all.isEmpty
                  ? 0
                  : books.readingItems.length / all.length,
              progressLabel: '${books.readingItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.bookStatusCompleted,
              icon: Icons.check_circle_outline_rounded,
              value: '${books.completedItems.length}',
              color: colors.green,
              progress: all.isEmpty
                  ? 0
                  : books.completedItems.length / all.length,
              progressLabel: '${books.completedItems.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.statsPagesRead,
              icon: Icons.numbers_rounded,
              value: '$pagesRead',
              color: colors.green,
            ),
            _Kpi(
              label: l10n.statusPaused,
              icon: Icons.pause_circle_outline_rounded,
              value: '${books.onHoldItems.length}',
              color: colors.orange,
            ),
            _Kpi(
              label: l10n.statsAverageRating,
              icon: Icons.star_outline_rounded,
              value: average == 0 ? '—' : average.toStringAsFixed(1),
              color: colors.accent,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statusDistribution,
          child: statuses.isEmpty
              ? const _NoData()
              : _StatusDonut(
                  values: statuses.values.toList(),
                  labels: statuses.keys.toList(),
                  colors: [
                    colors.blue,
                    colors.green,
                    colors.orange,
                    colors.accent,
                    colors.red,
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statsCurrentlyReading,
          child: reading.isEmpty
              ? const _NoData()
              : Column(
                  children: [
                    for (final book in reading.take(5))
                      _ReadingProgressRow(book: book, color: colors.orange),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildLoading(BuildContext context, BooksProvider books) {
    return _StatsPage(
      title: AppLocalizations.of(context).statsBooksTitle,
      isLoaded: () => books.isLoaded,
      onRefresh: books.loadItems,
      children: [
        books.loadFailed
            ? _LoadFailed(onRetry: books.loadItems)
            : const _Loading(),
      ],
    );
  }
}

class TripsStatsScreen extends StatelessWidget {
  const TripsStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final trips = context.watch<TripsProvider>();
    if (!trips.isLoaded) return _buildLoading(context, trips);

    final all = trips.trips.where((trip) => !trip.isDeleted).toList();
    final statuses = <String, int>{
      l10n.tripStatusPending: trips.pendingTrips.length,
      l10n.tripStatusInProgress: trips.inProgressTrips.length,
      l10n.tripStatusCompleted: trips.completedTrips.length,
      l10n.tripStatusCancelled: trips.cancelledTrips.length,
    }..removeWhere((_, count) => count == 0);
    final destinations = all
        .map((trip) => trip.destination.trim().toLowerCase())
        .where((destination) => destination.isNotEmpty)
        .toSet()
        .length;
    final daysTravelled = trips.completedTrips.fold<int>(
      0,
      (sum, trip) => sum + _tripDays(trip),
    );
    final rated = all.where((trip) => trip.rating != null).toList();
    final average = rated.isEmpty
        ? 0.0
        : rated.fold<double>(0, (sum, trip) => sum + trip.rating!) /
              rated.length;

    return _StatsPage(
      title: l10n.statsTripsTitle,
      isLoaded: () => trips.isLoaded,
      onRefresh: trips.loadTrips,
      children: [
        _KpiGrid(
          entries: [
            _Kpi(
              label: l10n.total,
              icon: Icons.dataset_outlined,
              value: '${all.length}',
              color: colors.cyan,
            ),
            _Kpi(
              label: l10n.statsDestinations,
              icon: Icons.public_rounded,
              value: '$destinations',
              color: colors.blue,
            ),
            _Kpi(
              label: l10n.statsDaysTravelled,
              icon: Icons.calendar_month_rounded,
              value: '$daysTravelled',
              color: colors.green,
            ),
            _Kpi(
              label: l10n.tripUpcoming,
              icon: Icons.event_available_rounded,
              value: '${trips.upcomingTrips.length}',
              color: colors.cyan,
              progress: all.isEmpty
                  ? 0
                  : trips.upcomingTrips.length / all.length,
              progressLabel: '${trips.upcomingTrips.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.tripStatusCompleted,
              icon: Icons.check_circle_outline_rounded,
              value: '${trips.completedTrips.length}',
              color: colors.green,
              progress: all.isEmpty
                  ? 0
                  : trips.completedTrips.length / all.length,
              progressLabel: '${trips.completedTrips.length}/${all.length}',
            ),
            _Kpi(
              label: l10n.tripRating,
              icon: Icons.star_outline_rounded,
              value: average == 0 ? '—' : average.toStringAsFixed(1),
              color: colors.orange,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statusDistribution,
          child: statuses.isEmpty
              ? const _NoData()
              : _StatusDonut(
                  values: statuses.values.toList(),
                  labels: statuses.keys.toList(),
                  colors: [
                    colors.orange,
                    colors.blue,
                    colors.green,
                    colors.textTertiary,
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _ChartCard(
          title: l10n.statsUpcomingTrips,
          child: trips.upcomingTrips.isEmpty
              ? const _NoData()
              : Column(
                  children: [
                    for (final trip in trips.upcomingTrips.take(5))
                      _UpcomingTripRow(trip: trip, color: colors.cyan),
                  ],
                ),
        ),
      ],
    );
  }

  static int _tripDays(Trip trip) {
    final start = trip.startDate;
    final end = trip.endDate ?? start;
    if (start == null || end == null) return 0;
    final days = calendarDaysBetween(start, end) + 1;
    return days < 1 ? 0 : days;
  }

  Widget _buildLoading(BuildContext context, TripsProvider trips) {
    return _StatsPage(
      title: AppLocalizations.of(context).statsTripsTitle,
      isLoaded: () => trips.isLoaded,
      onRefresh: trips.loadTrips,
      children: [
        trips.loadFailed
            ? _LoadFailed(onRetry: trips.loadTrips)
            : const _Loading(),
      ],
    );
  }
}

class _StatsPage extends StatefulWidget {
  final String title;
  final bool Function() isLoaded;
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final bool embedded;

  const _StatsPage({
    required this.title,
    required this.isLoaded,
    required this.onRefresh,
    required this.children,
    this.embedded = false,
  });

  @override
  State<_StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<_StatsPage> {
  @override
  void initState() {
    super.initState();
    if (!widget.isLoaded()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onRefresh();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final content = RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: widget.children,
        ),
      ),
    );
    if (widget.embedded) return SafeArea(top: false, child: content);
    return Scaffold(
      backgroundColor: colors.scaffoldBackground,
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(child: content),
    );
  }
}

class _Kpi {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final double? progress;
  final String? progressLabel;

  const _Kpi({
    required this.label,
    required this.value,
    required this.color,
    this.icon = Icons.insights_rounded,
    this.progress,
    this.progressLabel,
  });
}

class _KpiGrid extends StatelessWidget {
  final List<_Kpi> entries;

  const _KpiGrid({required this.entries});

  @override
  Widget build(BuildContext context) {
    return StatGrid(
      tileHeight: 132,
      children: [
        for (final entry in entries)
          StatTile(
            icon: entry.icon,
            label: entry.label,
            value: entry.value,
            color: entry.color,
            progress: entry.progress,
            progressLabel: entry.progressLabel,
          ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _MonthlyFlowChart extends StatelessWidget {
  final int year;
  final Map<int, double> income;
  final Map<int, double> expenses;
  final String symbol;
  final List<String>? labels;

  const _MonthlyFlowChart({
    required this.year,
    required this.income,
    required this.expenses,
    required this.symbol,
    this.labels,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final highest = [
      ...income.values,
      ...expenses.values,
    ].fold<double>(0, math.max);
    if (highest <= 0) return const _NoData();
    final scale = ChartScale.forMax(highest, divisions: 4);
    final yearIncome = income.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );
    final yearExpenses = expenses.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );

    return Semantics(
      label:
          '${l10n.financeIncome}: '
          '${FormatPrefs.formatMoneyWhole(yearIncome, symbol: symbol)}. '
          '${l10n.financeExpense}: '
          '${FormatPrefs.formatMoneyWhole(yearExpenses, symbol: symbol)}',
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: scale.maxY,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    tooltipRoundedRadius: 10,
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    tooltipMargin: 8,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    tooltipBorder: BorderSide(
                      color: colors.border.withValues(alpha: 0.6),
                    ),
                    getTooltipColor: (_) => colors.cardElevated,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final month = group.x.toInt();
                      final isIncome = rodIndex == 0;
                      final value = isIncome
                          ? (income[month] ?? 0)
                          : (expenses[month] ?? 0);
                      final monthLabel =
                          labels != null && labels!.length >= month
                          ? labels![month - 1]
                          : DateFormat.MMMM(
                              l10n.localeName,
                            ).format(DateTime(year, month));
                      return BarTooltipItem(
                        '${monthLabel[0].toUpperCase()}${monthLabel.substring(1)}\n',
                        TextStyle(
                          color: colors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        children: [
                          TextSpan(
                            text:
                                '${isIncome ? l10n.financeIncome : l10n.financeExpense}: '
                                '${FormatPrefs.formatMoney(value, symbol: symbol)}',
                            style: TextStyle(
                              color: isIncome
                                  ? colors.readableText(colors.green)
                                  : colors.readableText(colors.red),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: scale.interval,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: colors.border.withValues(alpha: 0.3),
                    strokeWidth: 1,
                    dashArray: const [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 46,
                      interval: scale.interval,
                      getTitlesWidget: (value, meta) {
                        if (value <= 0 || value > scale.maxY) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          axisSide: AxisSide.left,
                          space: 6,
                          child: Text(
                            FormatPrefs.formatMoneyCompact(
                              value,
                              symbol: symbol,
                            ),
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
                      getTitlesWidget: (value, meta) {
                        final month = value.toInt();
                        if (month < 1 || month > 12) {
                          return const SizedBox.shrink();
                        }
                        final now = DateTime.now();
                        final isCurrent =
                            labels == null &&
                            year == now.year &&
                            month == now.month;
                        return SideTitleWidget(
                          axisSide: AxisSide.bottom,
                          space: 6,
                          child: Text(
                            labels != null && labels!.length >= month
                                ? labels![month - 1]
                                : DateFormat.MMM(
                                    l10n.localeName,
                                  ).format(DateTime(year, month)),
                            style: TextStyle(
                              fontSize: 11,
                              color: isCurrent
                                  ? colors.textPrimary
                                  : colors.textTertiary,
                              fontWeight: isCurrent
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var month = 1; month <= 12; month++)
                    BarChartGroupData(
                      x: month,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(
                          toY: income[month] ?? 0,
                          width: 6,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              colors.green.withValues(alpha: 0.55),
                              colors.green,
                            ],
                          ),
                        ),
                        BarChartRodData(
                          toY: expenses[month] ?? 0,
                          width: 6,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              colors.red.withValues(alpha: 0.55),
                              colors.red,
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: colors.green, label: l10n.financeIncome),
              const SizedBox(width: 16),
              _LegendDot(color: colors.red, label: l10n.financeExpense),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  final Map<String, double> categories;
  final String symbol;
  final Color Function(String) colorOf;

  const _CategoryBreakdown({
    required this.categories,
    required this.symbol,
    required this.colorOf,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final entries = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (sum, entry) => sum + entry.value);
    if (total <= 0) return const _NoData();
    final rest = entries.skip(5).toList();
    final slices = <({String label, double value, Color color})>[
      for (final entry in entries.take(5))
        (label: entry.key, value: entry.value, color: colorOf(entry.key)),
      if (rest.isNotEmpty)
        (
          label: l10n.financeChartOthers,
          value: rest.fold<double>(0, (sum, entry) => sum + entry.value),
          color: colors.textTertiary,
        ),
    ];
    final semantics =
        '${l10n.financeExpensesByCategory}: '
        '${FormatPrefs.formatMoneyWhole(total, symbol: symbol)}. '
        '${slices.map((slice) => '${slice.label} '
            '${(slice.value / total * 100).round()}%').join(', ')}';

    return Semantics(
      label: semantics,
      child: Column(
        children: [
          for (final slice in slices)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: slice.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          slice.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        '${(slice.value / total * 100).round()}%',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        FormatPrefs.formatMoneyWhole(
                          slice.value,
                          symbol: symbol,
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (slice.value / total).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: slice.color.withValues(alpha: 0.12),
                      color: slice.color,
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

class _StatusDonut extends StatelessWidget {
  final List<int> values;
  final List<String> labels;
  final List<Color> colors;

  const _StatusDonut({
    required this.values,
    required this.labels,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeColors = BrainColors.of(context);
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) return const _NoData();
    final legend = [
      for (var index = 0; index < labels.length; index++)
        '${labels[index]} ${values[index]} '
            '(${(values[index] / total * 100).round()}%)',
    ].join(', ');

    return Semantics(
      label: '${l10n.total}: $total. $legend',
      child: Column(
        children: [
          SizedBox(
            height: 180,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 46,
                    sections: [
                      for (var index = 0; index < values.length; index++)
                        PieChartSectionData(
                          value: values[index].toDouble(),
                          color: colors[index % colors.length],
                          radius: 36,
                          showTitle: false,
                          borderSide: BorderSide(
                            color: themeColors.card,
                            width: 2,
                          ),
                        ),
                    ],
                  ),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                ),
                IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: themeColors.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.total,
                        style: TextStyle(
                          fontSize: 11,
                          color: themeColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (var index = 0; index < labels.length; index++)
                _LegendDot(
                  color: colors[index % colors.length],
                  label:
                      '${labels[index]} (${values[index]}, '
                      '${(values[index] / total * 100).round()}%)',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RankedBars extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  final Color color;

  const _RankedBars({required this.entries, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final highest = entries.fold<int>(
      1,
      (max, entry) => math.max(max, entry.value),
    );
    return Column(
      children: [
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    entry.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: entry.value / highest,
                      minHeight: 7,
                      backgroundColor: colors.surfaceVariant,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${entry.value}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ReadingProgressRow extends StatelessWidget {
  final Book book;
  final Color color;

  const _ReadingProgressRow({required this.book, required this.color});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${(book.progress * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: book.progress,
              minHeight: 7,
              backgroundColor: colors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          if (book.pageCount != null) ...[
            const SizedBox(height: 4),
            Text(
              l10n.bookPagesProgress(book.currentPage ?? 0, book.pageCount!),
              style: TextStyle(fontSize: 11, color: colors.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}

class _UpcomingTripRow extends StatelessWidget {
  final Trip trip;
  final Color color;

  const _UpcomingTripRow({required this.trip, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.flight_takeoff_rounded, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                if (trip.startDate != null)
                  Text(
                    FormatPrefs.formatDate(trip.startDate!),
                    style: TextStyle(fontSize: 11, color: colors.textTertiary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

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
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 80),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _NoData extends StatelessWidget {
  const _NoData();

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          AppLocalizations.of(context).noData,
          style: TextStyle(fontSize: 13, color: colors.textTertiary),
        ),
      ),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  final Future<void> Function() onRetry;

  const _LoadFailed({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 42,
            color: BrainColors.of(context).textTertiary,
          ),
          const SizedBox(height: 12),
          Text(l10n.errorOccurred),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
