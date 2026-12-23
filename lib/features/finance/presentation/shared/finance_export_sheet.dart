// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../models/monthly_budget.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../utils/finance_exporter.dart';
import '../../../../utils/finance_pdf_exporter.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../../../utils/share_outcome.dart';
import '../../../../widgets/keyboard_aware_padding.dart';

enum FinanceExportScopeKind { period, filtered, selection, all }

class FinanceExportRequest {
  final FinanceExportScopeKind scope;
  final bool isExcel;

  const FinanceExportRequest({required this.scope, required this.isExcel});
}

Future<FinanceExportRequest?> showFinanceExportSheet(
  BuildContext context, {
  required String periodLabel,
  required List<FinanceTransaction> periodTransactions,
  required List<FinanceTransaction> filteredTransactions,
  required List<FinanceTransaction> selectedTransactions,
  required int allTransactionsCount,
  FinanceExportScopeKind initialScope = FinanceExportScopeKind.period,
}) {
  return showModalBottomSheet<FinanceExportRequest>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: BrainColors.of(context).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => KeyboardAwarePadding(
      child: _FinanceExportSheet(
        periodLabel: periodLabel,
        periodCount: periodTransactions.length,
        filteredCount: filteredTransactions.length,
        selectedCount: selectedTransactions.length,
        allCount: allTransactionsCount,
        initialScope: initialScope,
      ),
    ),
  );
}

class _FinanceExportSheet extends StatefulWidget {
  final String periodLabel;
  final int periodCount;
  final int filteredCount;
  final int selectedCount;
  final int allCount;
  final FinanceExportScopeKind initialScope;

  const _FinanceExportSheet({
    required this.periodLabel,
    required this.periodCount,
    required this.filteredCount,
    required this.selectedCount,
    required this.allCount,
    required this.initialScope,
  });

  @override
  State<_FinanceExportSheet> createState() => _FinanceExportSheetState();
}

class _FinanceExportSheetState extends State<_FinanceExportSheet> {
  late FinanceExportScopeKind _scope = widget.initialScope;

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    Widget option({
      required FinanceExportScopeKind kind,
      required String label,
      required int count,
      bool enabled = true,
    }) {
      final selected = _scope == kind;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          selected: selected,
          enabled: enabled,
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? () => setState(() => _scope = kind) : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? colors.accent.withValues(alpha: 0.10)
                    : colors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? colors.accent : colors.hairline,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 20,
                    color: enabled
                        ? (selected ? colors.accent : colors.textTertiary)
                        : colors.textTertiary.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: enabled
                            ? colors.textPrimary
                            : colors.textTertiary,
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: enabled
                          ? colors.textSecondary
                          : colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    void submit(bool excel) {
      Navigator.pop(
        context,
        FinanceExportRequest(scope: _scope, isExcel: excel),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.financeExportScopeTitle,
                      style: TextStyle(
                        fontSize: 17,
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
              Text(
                l10n.financeExportScopeHint,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              option(
                kind: FinanceExportScopeKind.period,
                label: l10n.financeExportScopePeriod(widget.periodLabel),
                count: widget.periodCount,
              ),
              option(
                kind: FinanceExportScopeKind.filtered,
                label: l10n.financeExportScopeFiltered(widget.filteredCount),
                count: widget.filteredCount,
              ),
              option(
                kind: FinanceExportScopeKind.selection,
                label: l10n.financeExportScopeSelection(widget.selectedCount),
                count: widget.selectedCount,
                enabled: widget.selectedCount > 0,
              ),
              option(
                kind: FinanceExportScopeKind.all,
                label: l10n.financeExportScopeAll(widget.allCount),
                count: widget.allCount,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => submit(true),
                      icon: const Icon(Icons.table_view_outlined, size: 18),
                      label: Text(l10n.exportExcel),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => submit(false),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: Text(l10n.sharePdf),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: colors.onAccent,
                        minimumSize: const Size(0, 46),
                      ),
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

Future<void> executeFinanceExport(
  BuildContext context, {
  required FinanceProvider provider,
  required String currencySymbol,
  required FinanceExportRequest request,
  required String periodLabel,
  required List<FinanceTransaction> periodTransactions,
  required List<FinanceTransaction> filteredTransactions,
  required List<FinanceTransaction> selectedTransactions,
  MonthlyBudget? budgetForPeriod,
}) async {
  final l10n = AppLocalizations.of(context);
  final List<FinanceTransaction> transactions;
  final String label;
  switch (request.scope) {
    case FinanceExportScopeKind.period:
      transactions = periodTransactions;
      label = periodLabel;
      break;
    case FinanceExportScopeKind.filtered:
      transactions = filteredTransactions;
      label = l10n.financeFilteredSummary;
      break;
    case FinanceExportScopeKind.selection:
      transactions = selectedTransactions;
      label = l10n.selectionSummary(selectedTransactions.length);
      break;
    case FinanceExportScopeKind.all:
      transactions = provider.transactions;
      label = l10n.financeAllMovements;
      break;
  }
  if (transactions.isEmpty) {
    showInfoDialog(l10n.financeNoTransactions);
    return;
  }
  final outcome = request.isExcel
      ? await FinanceExporter.exportTransactions(
          transactions: transactions,
          currencySymbol: currencySymbol,
          baseName: request.scope == FinanceExportScopeKind.period
              ? periodLabel
              : l10n.financeExport,
          categoryTotals: provider.expensesByCategory(transactions),
          budget: request.scope == FinanceExportScopeKind.period
              ? budgetForPeriod
              : null,
          categoryNamesById: {
            for (final category in provider.categories)
              category.id: category.name,
          },
          labels: FinanceExportLabels(
            sheetName: l10n.financeTitle,
            date: l10n.financeDate,
            type: l10n.type,
            income: l10n.financeIncome,
            expense: l10n.financeExpense,
            category: l10n.financeCategory,
            description: l10n.financeDescription,
            amount: l10n.financeAmount,
            notes: l10n.financeNotes,
          ),
        )
      : await FinancePdfExporter.exportTransactions(
          transactions: transactions,
          currencySymbol: currencySymbol,
          periodLabel: label,
          baseName: l10n.financeExport,
          categoryTotals: provider.expensesByCategory(transactions),
        );
  if (!context.mounted || outcome == ShareOutcome.cancelled) return;
  if (outcome == ShareOutcome.shared) {
    showSuccessNotification(l10n.financeExportSuccess);
  } else {
    showErrorDialog(l10n.financeExportError);
  }
}
