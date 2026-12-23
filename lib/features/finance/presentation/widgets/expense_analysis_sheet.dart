// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../../../../utils/format_prefs.dart';
import '../shared/finance_category_ui.dart';

enum ExpenseAnalysisPeriod { day, month, year }

Future<void> showExpenseAnalysisSheet(
  BuildContext context, {
  required DateTime initialDate,
  ExpenseAnalysisPeriod initialPeriod = ExpenseAnalysisPeriod.month,
  String? initialCategory,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: BrainColors.of(context).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ExpenseAnalysisSheet(
      initialDate: initialDate,
      initialPeriod: initialPeriod,
      initialCategory: initialCategory,
    ),
  );
}

/// Expense totals per category for one day, month or year. The same sheet is
/// opened from the finance toolbar (whole period) and from a transaction's
/// swipe action (that transaction's category only).
class ExpenseAnalysisSheet extends StatefulWidget {
  const ExpenseAnalysisSheet({
    super.key,
    required this.initialDate,
    this.initialPeriod = ExpenseAnalysisPeriod.month,
    this.initialCategory,
  });

  final DateTime initialDate;
  final ExpenseAnalysisPeriod initialPeriod;
  final String? initialCategory;

  @override
  State<ExpenseAnalysisSheet> createState() => _ExpenseAnalysisSheetState();
}

class _ExpenseAnalysisSheetState extends State<ExpenseAnalysisSheet> {
  late ExpenseAnalysisPeriod _period;
  late DateTime _date;
  String? _category;

  @override
  void initState() {
    super.initState();
    _period = widget.initialPeriod;
    _date = widget.initialDate;
    _category = widget.initialCategory;
  }

  List<FinanceTransaction> _transactions(FinanceProvider provider) {
    switch (_period) {
      case ExpenseAnalysisPeriod.day:
        return provider.getTransactionsForDay(_date);
      case ExpenseAnalysisPeriod.month:
        return provider.getTransactionsForMonth(_date.year, _date.month);
      case ExpenseAnalysisPeriod.year:
        return provider.getTransactionsForYear(_date.year);
    }
  }

  void _shiftPeriod(int delta) {
    setState(() {
      switch (_period) {
        case ExpenseAnalysisPeriod.day:
          _date = DateTime(_date.year, _date.month, _date.day + delta);
          break;
        case ExpenseAnalysisPeriod.month:
          _date = DateTime(_date.year, _date.month + delta);
          break;
        case ExpenseAnalysisPeriod.year:
          _date = DateTime(_date.year + delta);
          break;
      }
    });
  }

  String _periodLabel(AppLocalizations l10n) {
    switch (_period) {
      case ExpenseAnalysisPeriod.day:
        return DateFormat.yMMMd(l10n.localeName).format(_date);
      case ExpenseAnalysisPeriod.month:
        return DateFormat.yMMMM(l10n.localeName).format(_date);
      case ExpenseAnalysisPeriod.year:
        return '${_date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final currencySymbol = context.watch<SettingsProvider>().currencySymbol;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Consumer<FinanceProvider>(
        builder: (context, provider, _) {
          final totals = provider.expensesByCategory(_transactions(provider));
          final selectedCategory = _category;
          final entries =
              totals.entries
                  .where(
                    (entry) =>
                        selectedCategory == null ||
                        entry.key == selectedCategory,
                  )
                  .toList()
                ..sort((a, b) => b.value.compareTo(a.value));
          final total = selectedCategory == null
              ? totals.values.fold<double>(0, (sum, value) => sum + value)
              : totals[selectedCategory] ?? 0;

          return SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.pie_chart_outline_rounded,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          selectedCategory == null
                              ? l10n.financeAnalysis
                              : l10n.financeAnalysisFor(selectedCategory),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(
                          Icons.close_rounded,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SegmentedButton<ExpenseAnalysisPeriod>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: ExpenseAnalysisPeriod.day,
                        label: Text(l10n.financeDaily),
                      ),
                      ButtonSegment(
                        value: ExpenseAnalysisPeriod.month,
                        label: Text(l10n.diaryViewMonth),
                      ),
                      ButtonSegment(
                        value: ExpenseAnalysisPeriod.year,
                        label: Text(l10n.diaryViewYear),
                      ),
                    ],
                    selected: {_period},
                    onSelectionChanged: (selection) =>
                        setState(() => _period = selection.first),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: l10n.previousPeriod,
                        onPressed: () => _shiftPeriod(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          _periodLabel(l10n),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.nextPeriod,
                        onPressed: () => _shiftPeriod(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
                if (selectedCategory != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        label: Text(selectedCategory),
                        onDeleted: () => setState(() => _category = null),
                        deleteIconColor: colors.accent,
                        backgroundColor: colors.accent.withValues(alpha: 0.1),
                        side: BorderSide.none,
                      ),
                    ),
                  ),
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.border.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.red.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: colors.red,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.financeAnalysisTotal,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            FormatPrefs.formatMoney(
                              total,
                              symbol: currencySymbol,
                            ),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: entries.isEmpty
                      ? Center(
                          child: Text(
                            l10n.financeAnalysisEmpty,
                            style: TextStyle(color: colors.textTertiary),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          itemCount: entries.length,
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            final percent = total > 0
                                ? entry.value / total
                                : 0.0;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setState(
                                  () => _category = _category == entry.key
                                      ? null
                                      : entry.key,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: provider.getCategoryColor(
                                                entry.key,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              entry.key,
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
                                            '${(percent * 100).round()}%',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: colors.textTertiary,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            FormatPrefs.formatMoney(
                                              entry.value,
                                              symbol: currencySymbol,
                                            ),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: percent,
                                          minHeight: 4,
                                          backgroundColor: colors.border
                                              .withValues(alpha: 0.3),
                                          valueColor: AlwaysStoppedAnimation(
                                            provider.getCategoryColor(
                                              entry.key,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
