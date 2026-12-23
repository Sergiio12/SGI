// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_asset.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../../utils/app_pickers.dart';
import '../../../../utils/format_prefs.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../domain/calculators/finance_metrics.dart';
import '../../../../widgets/charts/chart_scale.dart';
import '../../../../widgets/keyboard_aware_padding.dart';
import '../../../../widgets/load_error_screen.dart';
import '../widgets/asset_dialog.dart';
import '../widgets/asset_kind_ui.dart';

class PatrimonyScreen extends StatelessWidget {
  /// Embedded inside the finance shell: no own Scaffold/AppBar/FAB.
  final bool embedded;

  const PatrimonyScreen({super.key, this.embedded = false});

  void _openForm(
    BuildContext context,
    FinanceProvider provider, {
    FinanceAsset? asset,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => KeyboardAwarePadding(
        child: AssetDialog(provider: provider, asset: asset),
      ),
    );
  }

  Future<void> _pickValuationDate(
    BuildContext context,
    FinanceProvider provider,
  ) async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final current = provider.patrimonyValuedAt;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current.isAfter(now) ? now : current,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked == null || !context.mounted) return;
    // "Valued on the 20th" includes that day's movements; the provider clamps
    // the end of today to the current instant.
    final valuedAt = DateTime(
      picked.year,
      picked.month,
      picked.day,
      23,
      59,
      59,
      999,
    );
    final saved = await provider.setPatrimonyValuationDate(valuedAt);
    if (!context.mounted || !saved) return;
    showSuccessNotification(l10n.financePatrimonyDateUpdated);
  }

  Future<void> _valueNow(BuildContext context, FinanceProvider provider) async {
    final l10n = AppLocalizations.of(context);
    final saved = await provider.setPatrimonyValuationDate(DateTime.now());
    if (!context.mounted || !saved) return;
    showSuccessNotification(l10n.financePatrimonyDateUpdated);
  }

  Future<void> _delete(
    BuildContext context,
    FinanceProvider provider,
    FinanceAsset asset,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financePatrimonyDeleteTitle),
        content: Text(l10n.financePatrimonyDeleteMsg(asset.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final deleted = await provider.deleteAsset(asset.id);
    if (!context.mounted || !deleted) return;
    showSuccessNotification(l10n.financePatrimonyDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    final Widget content = Consumer2<FinanceProvider, SettingsProvider>(
      builder: (context, provider, settings, _) {
        if (provider.loadFailed) {
          return LoadErrorView(onRetry: provider.loadTransactions);
        }
        if (!provider.isLoaded) {
          return const Center(child: CircularProgressIndicator());
        }

        final currencySymbol = settings.currencySymbol;
        final hasAssets = provider.assets.isNotEmpty;
        final hasFlows =
            provider.transactionsSincePatrimonyValuation.isNotEmpty;
        if (!hasAssets && !hasFlows) {
          return _EmptyPatrimony(onAdd: () => _openForm(context, provider));
        }

        final grouped = <AssetKind, List<FinanceAsset>>{};
        for (final asset in provider.assets) {
          grouped.putIfAbsent(asset.kind, () => []).add(asset);
        }
        for (final list in grouped.values) {
          list.sort((a, b) => b.amount.compareTo(a.amount));
        }

        return ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, embedded ? 24 : 100),
          children: [
            if (embedded)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: () => _openForm(context, provider),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l10n.financePatrimonyAdd),
                  ),
                ),
              ),
            _CurrentTotalCard(
              current: provider.currentPatrimony,
              declared: provider.totalPatrimony,
              change: provider.patrimonyNetFlowSinceValuation,
              valuedAt: provider.patrimonyValuedAt,
              currencySymbol: currencySymbol,
              onPickDate: () => _pickValuationDate(context, provider),
              onValueNow: () => _valueNow(context, provider),
            ),
            const SizedBox(height: 14),
            _HistoryCard(
              history: provider.patrimonyHistory(),
              currencySymbol: currencySymbol,
            ),
            if (hasAssets) ...[
              const SizedBox(height: 14),
              _DistributionCard(
                assets: provider.assets,
                currencySymbol: currencySymbol,
              ),
            ],
            if (hasFlows) ...[
              const SizedBox(height: 14),
              _FlowCard(
                income: provider.patrimonyIncomeByCategory(),
                expenses: provider.patrimonyExpensesByCategory(),
                valuedAt: provider.patrimonyValuedAt,
                currencySymbol: currencySymbol,
              ),
            ],
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 17,
                    color: colors.accentText,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.financePatrimonyHoldings,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (hasAssets)
              ..._buildGroups(context, grouped, provider, currencySymbol)
            else
              _EmptyHoldingsCard(onAdd: () => _openForm(context, provider)),
          ],
        );
      },
    );
    if (embedded) return content;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.financePatrimony)),
      floatingActionButton: Consumer<FinanceProvider>(
        builder: (context, provider, _) => FloatingActionButton.extended(
          onPressed: provider.isLoaded
              ? () => _openForm(context, provider)
              : null,
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.financePatrimonyAdd),
        ),
      ),
      body: SafeArea(top: false, child: content),
    );
  }

  List<Widget> _buildGroups(
    BuildContext context,
    Map<AssetKind, List<FinanceAsset>> grouped,
    FinanceProvider provider,
    String currencySymbol,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final widgets = <Widget>[];
    for (final kind in AssetKind.values) {
      final list = grouped[kind];
      if (list == null || list.isEmpty) continue;
      final subtotal = list.fold<double>(
        0,
        (total, asset) => total + asset.amount,
      );
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Row(
            children: [
              Icon(kind.icon, size: 16, color: kind.color(colors)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  kind.label(l10n),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  FormatPrefs.formatMoney(subtotal, symbol: currencySymbol),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      widgets.addAll(
        list.map(
          (asset) => _AssetTile(
            asset: asset,
            currencySymbol: currencySymbol,
            onEdit: () => _openForm(context, provider, asset: asset),
            onDelete: () => _delete(context, provider, asset),
          ),
        ),
      );
      widgets.add(const SizedBox(height: 8));
    }
    return widgets;
  }
}

class _EmptyPatrimony extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyPatrimony({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 52,
                color: colors.textTertiary,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.financePatrimonyEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.financePatrimonyEmptyMsg,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.financePatrimonyAdd),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHoldingsCard extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyHoldingsCard({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Text(
            l10n.financePatrimonyEmptyMsg,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.financePatrimonyAdd),
          ),
        ],
      ),
    );
  }
}

class _CurrentTotalCard extends StatelessWidget {
  final double current;
  final double declared;
  final double change;
  final DateTime valuedAt;
  final String currencySymbol;
  final VoidCallback onPickDate;
  final VoidCallback onValueNow;

  const _CurrentTotalCard({
    required this.current,
    required this.declared,
    required this.change,
    required this.valuedAt,
    required this.currencySymbol,
    required this.onPickDate,
    required this.onValueNow,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final changeColor = change == 0
        ? colors.textSecondary
        : change > 0
        ? colors.green
        : colors.red;
    final date = FormatPrefs.formatDate(valuedAt);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.accentContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: colors.accentText,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.financePatrimonyEstimated,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      FormatPrefs.formatMoney(current, symbol: currencySymbol),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: current < 0
                            ? colors.dangerText
                            : colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: l10n.financePatrimonyTotal,
                  value: FormatPrefs.formatMoney(
                    declared,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Metric(
                  label: l10n.financePatrimonyNetChange,
                  value:
                      '${change >= 0 ? '+' : '−'}'
                      '${FormatPrefs.formatMoney(change.abs(), symbol: currencySymbol)}',
                  color: changeColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onPickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_outlined,
                            size: 14,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              l10n.financePatrimonyValuedOn(date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: onValueNow,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                child: Text(
                  l10n.financePatrimonyValueNow,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          Text(
            l10n.financePatrimonyEstimatedHint,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _Metric({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: colors.textTertiary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color == null
                ? colors.textPrimary
                : colors.readableText(color!),
          ),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final List<({DateTime month, double total})> history;
  final String currencySymbol;

  const _HistoryCard({required this.history, required this.currencySymbol});

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final values = history.map((point) => point.total).toList();
    final maxValue = values.reduce(math.max);
    final minValue = values.reduce(math.min);
    final spread = (maxValue - minValue).abs();
    final padding = spread > 0
        ? spread * 0.15
        : math.max(maxValue.abs() * 0.1, 1.0);
    final maxY = maxValue <= 0
        ? (minValue >= 0 ? 4.0 : 0.0)
        : ChartScale.forMax(maxValue + padding).maxY;
    final minY = minValue < 0
        ? -ChartScale.forMax(-minValue + padding).maxY
        : 0.0;
    final interval = ChartScale.forMax(maxY - minY, divisions: 4).interval;
    final locale = l10n.localeName;
    final spots = [
      for (var index = 0; index < history.length; index++)
        FlSpot(index.toDouble(), history[index].total),
    ];
    final summary =
        '${l10n.financePatrimonyHistory}: '
        '${FormatPrefs.formatMoney(history.first.total, symbol: currencySymbol)} '
        '→ ${FormatPrefs.formatMoney(history.last.total, symbol: currencySymbol)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.show_chart_rounded, size: 16, color: colors.purple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.financePatrimonyHistory,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.blue.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  l10n.financeEstimated,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.readableText(colors.blue),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.financePatrimonyHistoryHint,
            style: TextStyle(
              fontSize: 12,
              height: 1.3,
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: summary,
            child: SizedBox(
              height: 170,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (history.length - 1).toDouble(),
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: colors.border.withValues(alpha: 0.3),
                      strokeWidth: 1,
                      dashArray: const [4, 4],
                    ),
                  ),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: minY < 0
                        ? [
                            HorizontalLine(
                              y: 0,
                              color: colors.textTertiary.withValues(alpha: 0.5),
                              strokeWidth: 1,
                            ),
                          ]
                        : const [],
                  ),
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
                        reservedSize: 50,
                        interval: interval,
                        getTitlesWidget: (value, meta) {
                          if (value < minY || value > maxY) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            axisSide: AxisSide.left,
                            space: 6,
                            child: Text(
                              FormatPrefs.formatMoneyCompact(
                                value,
                                symbol: currencySymbol,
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
                          final index = value.toInt();
                          if (index < 0 ||
                              index >= history.length ||
                              index.isOdd) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            axisSide: AxisSide.bottom,
                            space: 6,
                            child: Text(
                              DateFormat.MMM(
                                locale,
                              ).format(history[index].month),
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.textTertiary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      tooltipRoundedRadius: 10,
                      tooltipPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      tooltipMargin: 10,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      tooltipBorder: BorderSide(
                        color: colors.border.withValues(alpha: 0.6),
                      ),
                      getTooltipColor: (_) => colors.cardElevated,
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final index = spot.x.toInt();
                          final point = history[index];
                          final previous = index > 0
                              ? history[index - 1].total
                              : point.total;
                          final change = point.total - previous;
                          return LineTooltipItem(
                            DateFormat.yMMMM(locale).format(point.month),
                            TextStyle(
                              color: colors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            children: [
                              TextSpan(
                                text:
                                    '\n${l10n.financePatrimonyEstimated}: '
                                    '${FormatPrefs.formatMoney(point.total, symbol: currencySymbol)}',
                              ),
                              if (index > 0)
                                TextSpan(
                                  text:
                                      '\n${l10n.financePatrimonyNetChange}: '
                                      '${change >= 0 ? '+' : '−'}'
                                      '${FormatPrefs.formatMoney(change.abs(), symbol: currencySymbol)}',
                                  style: TextStyle(
                                    color: colors.readableText(
                                      change >= 0 ? colors.green : colors.red,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }).toList();
                      },
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      curveSmoothness: 0.2,
                      preventCurveOverShooting: true,
                      color: colors.accent,
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, _, __, ___) {
                          final index = spot.x.toInt();
                          final previous = index > 0
                              ? history[index - 1].total
                              : spot.y;
                          return FlDotCirclePainter(
                            radius: 2.5,
                            color: spot.y >= previous
                                ? colors.green
                                : colors.red,
                            strokeWidth: 1.5,
                            strokeColor: colors.card,
                          );
                        },
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            colors.accent.withValues(alpha: 0.2),
                            colors.accent.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DistributionCard extends StatelessWidget {
  final List<FinanceAsset> assets;
  final String currencySymbol;

  const _DistributionCard({required this.assets, required this.currencySymbol});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final totals = <AssetKind, double>{};
    for (final asset in assets) {
      totals[asset.kind] = (totals[asset.kind] ?? 0) + asset.amount;
    }
    final total = totals.values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return const SizedBox.shrink();
    final entries = [
      for (final kind in AssetKind.values)
        if (totals[kind] != null && totals[kind]! > 0)
          (kind: kind, value: totals[kind]!),
    ]..sort((a, b) => b.value.compareTo(a.value));
    final semantics =
        '${l10n.financePatrimonyByKind}: '
        '${entries.map((entry) => '${entry.kind.label(l10n)} '
            '${formatSharePercent(FinanceMetrics.sharePercent(entry.value, total))}').join(', ')}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Semantics(
        label: semantics,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.blue.withValues(alpha: 0.16),
                  ),
                  child: Icon(
                    Icons.pie_chart_rounded,
                    size: 18,
                    color: colors.blue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.financePatrimonyByKind,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  FormatPrefs.formatMoney(total, symbol: currencySymbol),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final entry in entries)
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
                            color: entry.kind.color(colors),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.kind.label(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          formatSharePercent(
                            FinanceMetrics.sharePercent(entry.value, total),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textTertiary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          FormatPrefs.formatMoney(
                            entry.value,
                            symbol: currencySymbol,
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
                        value: (entry.value / total).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: entry.kind
                            .color(colors)
                            .withValues(alpha: 0.12),
                        color: entry.kind.color(colors),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FlowCard extends StatelessWidget {
  final Map<String, double> income;
  final Map<String, double> expenses;
  final DateTime valuedAt;
  final String currencySymbol;

  const _FlowCard({
    required this.income,
    required this.expenses,
    required this.valuedAt,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final incomeTotal = income.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );
    final expenseTotal = expenses.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );
    final net = incomeTotal - expenseTotal;
    final date = FormatPrefs.formatDate(valuedAt);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.swap_vert_rounded, size: 16, color: colors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.financePatrimonyByCategory,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          Text(
            l10n.financePatrimonySince(date),
            style: TextStyle(fontSize: 12, color: colors.textTertiary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: l10n.financeIncome,
                  value: FormatPrefs.formatMoneyWhole(
                    incomeTotal,
                    symbol: currencySymbol,
                  ),
                  color: colors.green,
                ),
              ),
              Expanded(
                child: _Metric(
                  label: l10n.financeExpense,
                  value: FormatPrefs.formatMoneyWhole(
                    expenseTotal,
                    symbol: currencySymbol,
                  ),
                  color: colors.red,
                ),
              ),
              Expanded(
                child: _Metric(
                  label: l10n.financePatrimonyNetChange,
                  value:
                      '${net >= 0 ? '+' : '−'}'
                      '${FormatPrefs.formatMoneyWhole(net.abs(), symbol: currencySymbol)}',
                  color: net >= 0 ? colors.green : colors.red,
                ),
              ),
            ],
          ),
          if (income.isNotEmpty) ...[
            const SizedBox(height: 14),
            _CategoryRows(
              title: l10n.financeIncome,
              entries: income,
              total: incomeTotal,
              color: colors.green,
              currencySymbol: currencySymbol,
            ),
          ],
          if (expenses.isNotEmpty) ...[
            const SizedBox(height: 14),
            _CategoryRows(
              title: l10n.financeExpense,
              entries: expenses,
              total: expenseTotal,
              color: colors.red,
              currencySymbol: currencySymbol,
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRows extends StatelessWidget {
  final String title;
  final Map<String, double> entries;
  final double total;
  final Color color;
  final String currencySymbol;

  const _CategoryRows({
    required this.title,
    required this.entries,
    required this.total,
    required this.color,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final sorted = entries.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final visible = sorted.take(4).toList();
    final rest = sorted.skip(4).toList();
    final rows = <({String label, double value})>[
      for (final entry in visible) (label: entry.key, value: entry.value),
      if (rest.isNotEmpty)
        (
          label: l10n.financeChartOthers,
          value: rest.fold<double>(0, (sum, entry) => sum + entry.value),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final largest = rows.map((row) => row.value).reduce(math.max);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.readableText(color),
                ),
              ),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                FormatPrefs.formatMoneyWhole(total, symbol: currencySymbol),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: row.label == l10n.financeChartOthers
                            ? colors.textTertiary
                            : color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        row.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      '${(row.value / total * 100).round()}%',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      FormatPrefs.formatMoneyWhole(
                        row.value,
                        symbol: currencySymbol,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: largest <= 0 ? 0 : row.value / largest,
                    minHeight: 4,
                    color: row.label == l10n.financeChartOthers
                        ? colors.textTertiary
                        : color,
                    backgroundColor: color.withValues(alpha: 0.12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

enum _AssetAction { edit, delete }

class _AssetTile extends StatelessWidget {
  final FinanceAsset asset;
  final String currencySymbol;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AssetTile({
    required this.asset,
    required this.currencySymbol,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final detail = [
      asset.place.trim(),
      asset.notes.trim(),
    ].where((value) => value.isNotEmpty).join(' · ');
    final updatedLabel =
        '${l10n.dateLabel}: ${FormatPrefs.formatDate(asset.updatedAt)}';

    return Card(
      color: colors.card,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: asset.kind
                    .color(colors)
                    .withValues(alpha: 0.14),
                child: Icon(
                  asset.kind.icon,
                  size: 18,
                  color: asset.kind.color(colors),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asset.name,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '${asset.kind.label(l10n)} · $updatedLabel',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      FormatPrefs.formatMoney(
                        asset.amount,
                        symbol: currencySymbol,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_AssetAction>(
                onSelected: (action) {
                  if (action == _AssetAction.edit) {
                    onEdit();
                  } else {
                    onDelete();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _AssetAction.edit,
                    child: Row(
                      children: [
                        const Icon(Icons.edit_outlined, size: 18),
                        const SizedBox(width: 8),
                        Text(l10n.edit),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _AssetAction.delete,
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 18, color: colors.red),
                        const SizedBox(width: 8),
                        Text(l10n.delete),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
