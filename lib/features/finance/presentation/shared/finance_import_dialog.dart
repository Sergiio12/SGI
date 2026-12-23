// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../config/design/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/finance_provider.dart';
import '../../../../utils/logging.dart';
import '../../../../utils/notification_service_v2.dart';
import '../../data/finance_import_parser.dart';

Future<void> importFinanceTransactions(
  BuildContext context,
  FinanceProvider provider,
) async {
  final l10n = AppLocalizations.of(context);
  final PlatformFile? picked;
  try {
    picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx'],
    );
  } catch (error, stack) {
    AppLogger().error(
      'FinanceImport: file picker failed',
      error: error,
      stack: stack,
      category: LogCategory.storage,
      zone: LogZone.finance,
    );
    if (context.mounted) showErrorDialog(l10n.financeImportFailed);
    return;
  }
  if (picked == null || !context.mounted) return;

  final List<int> bytes;
  try {
    final length = await picked.length();
    if (length != null && length > FinanceImportParser.maxFileBytes) {
      if (context.mounted) showErrorDialog(l10n.financeImportTooLarge);
      return;
    }
    bytes = await picked.readAsBytes();
  } catch (error, stack) {
    AppLogger().error(
      'FinanceImport: file read failed',
      error: error,
      stack: stack,
      category: LogCategory.storage,
      zone: LogZone.finance,
    );
    if (context.mounted) showErrorDialog(l10n.financeImportFailed);
    return;
  }
  if (!context.mounted) return;

  final FinanceImportPreview preview;
  try {
    preview = FinanceImportParser.parse(fileName: picked.name, bytes: bytes);
  } on FinanceImportException catch (error) {
    showErrorDialog(_messageForImportError(error.code, l10n));
    return;
  } catch (error, stack) {
    AppLogger().error(
      'FinanceImport: parse failed',
      error: error,
      stack: stack,
      category: LogCategory.storage,
      zone: LogZone.finance,
    );
    showErrorDialog(l10n.financeImportInvalidFormat);
    return;
  }
  if (preview.rows.isEmpty) {
    showErrorDialog(l10n.financeImportNoValidRows);
    return;
  }

  final confirmed = await _confirmFinanceImport(context, preview);
  if (confirmed != true || !context.mounted) return;

  final result = await provider.importTransactions(preview.rows);
  if (!context.mounted) return;
  if (result.isSuccess) {
    showSuccessNotification(
      l10n.financeImportSuccess(result.valueOrNull ?? preview.rows.length),
    );
  } else {
    showErrorDialog(l10n.financeImportFailed);
  }
}

String _messageForImportError(
  FinanceImportError code,
  AppLocalizations l10n,
) => switch (code) {
  FinanceImportError.fileTooLarge => l10n.financeImportTooLarge,
  FinanceImportError.tooManyRows => l10n.financeImportTooManyRows,
  FinanceImportError.unsupportedFile ||
  FinanceImportError.invalidFormat => l10n.financeImportInvalidFormat,
};

Future<bool?> _confirmFinanceImport(
  BuildContext context,
  FinanceImportPreview preview,
) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = BrainColors.of(dialogContext);
      final dlgL10n = AppLocalizations.of(dialogContext);
      return AlertDialog(
        backgroundColor: colors.card,
        title: Text(dlgL10n.financeImportConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dlgL10n.financeImportValidRows(preview.rows.length)),
            if (preview.skippedRows > 0) ...[
              const SizedBox(height: 6),
              Text(dlgL10n.financeImportSkippedRows(preview.skippedRows)),
            ],
            const SizedBox(height: 10),
            Text(
              dlgL10n.financeImportHint,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dlgL10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dlgL10n.financeImportAction),
          ),
        ],
      );
    },
  );
}
