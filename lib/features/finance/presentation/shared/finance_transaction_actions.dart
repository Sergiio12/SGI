// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../models/finance_transaction.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../providers/settings_provider.dart';
import '../widgets/expense_analysis_sheet.dart';
import '../widgets/transaction_dialog.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../../../utils/single_item_pdf_exporter.dart';
import '../../../../utils/status_helpers.dart';
import '../../../../widgets/keyboard_aware_padding.dart';

Future<void> openFinanceTransactionSheet(
  BuildContext context,
  FinanceProvider provider, {
  FinanceTransaction? transaction,
  FinanceTransaction? duplicateOf,
  bool startInEditMode = false,
  bool focusTags = false,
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
      child: TransactionDialog(
        provider: provider,
        transaction: transaction,
        duplicateOf: duplicateOf,
        startInEditMode: startInEditMode,
        focusTags: focusTags,
      ),
    ),
  );
}

Future<void> analyzeFinanceTransaction(
  BuildContext context,
  FinanceTransaction transaction, {
  String? category,
}) {
  final date = transaction.date;
  return showExpenseAnalysisSheet(
    context,
    initialDate: date,
    initialPeriod: ExpenseAnalysisPeriod.month,
    initialCategory: category ?? transaction.category,
  );
}

Future<void> shareFinanceTransactionPdf(
  BuildContext context,
  FinanceTransaction transaction,
) async {
  await SingleItemPdfExporter.shareTransactionPdf(
    transaction,
    currencySymbol: context.read<SettingsProvider>().currencySymbol,
  );
}

Future<void> deleteFinanceTransactionWithUndo(
  BuildContext context,
  FinanceProvider provider,
  FinanceTransaction transaction,
) async {
  final l10n = AppLocalizations.of(context);
  final confirm = await showDeleteConfirmation(
    context,
    itemName: transaction.description,
  );
  if (confirm != true || !context.mounted) return;
  final deleted = await provider.deleteTransaction(transaction.id);
  if (!deleted || !context.mounted) return;
  showSuccessNotification(
    l10n.financeDeleted,
    actionLabel: l10n.financeUndo,
    onAction: () {
      unawaited(provider.restoreTransaction(transaction));
    },
  );
}
