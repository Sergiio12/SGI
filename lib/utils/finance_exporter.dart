// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/finance_transaction.dart';
import '../models/monthly_budget.dart';
import 'format_prefs.dart';
import 'localization.dart';
import 'logging.dart';
import 'share_outcome.dart';
import 'temporary_file_cleanup.dart';

class FinanceExportLabels {
  final String sheetName;
  final String date;
  final String type;
  final String income;
  final String expense;
  final String category;
  final String description;
  final String amount;
  final String notes;

  const FinanceExportLabels({
    required this.sheetName,
    required this.date,
    required this.type,
    required this.income,
    required this.expense,
    required this.category,
    required this.description,
    required this.amount,
    required this.notes,
  });
}

class FinanceExporter {
  FinanceExporter._();

  static const String _accentHex = '#1F2937';
  static const String _mutedHex = '#6B7280';

  static Future<ShareOutcome> exportTransactions({
    required List<FinanceTransaction> transactions,
    required String currencySymbol,
    required FinanceExportLabels labels,
    required String baseName,
    Map<String, double> categoryTotals = const {},
    MonthlyBudget? budget,
    Map<String, String> categoryNamesById = const {},
  }) async {
    try {
      final bytes = buildTransactionsWorkbook(
        transactions: transactions,
        currencySymbol: currencySymbol,
        labels: labels,
        categoryTotals: categoryTotals,
        budget: budget,
        categoryNamesById: categoryNamesById,
      );
      if (bytes == null) return ShareOutcome.failed;

      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final filePath = '${dir.path}/sgi_export_finance_$timestamp.xlsx';
      final file = File(filePath);
      try {
        await file.writeAsBytes(bytes);
        final result = await SharePlus.instance.share(
          ShareParams(files: [XFile(filePath)], subject: baseName),
        );
        return shareOutcomeFrom(result);
      } finally {
        scheduleTemporaryPlaintextDeletion(file);
      }
    } catch (error, stack) {
      AppLogger().error(
        'FinanceExporter: export failed',
        error: error,
        stack: stack,
        category: LogCategory.storage,
        zone: LogZone.finance,
      );
      return ShareOutcome.failed;
    }
  }

  /// Builds the workbook without touching the file system so the layout can be
  /// exercised by tests and the visual harness.
  @visibleForTesting
  static List<int>? buildTransactionsWorkbook({
    required List<FinanceTransaction> transactions,
    required String currencySymbol,
    required FinanceExportLabels labels,
    Map<String, double> categoryTotals = const {},
    MonthlyBudget? budget,
    Map<String, String> categoryNamesById = const {},
  }) {
    final l10n = currentLocalizations();
    final excel = Excel.createExcel();
    excel.rename('Sheet1', labels.sheetName);

    final accent = ExcelColor.fromHexString(_accentHex);
    final muted = ExcelColor.fromHexString(_mutedHex);
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      backgroundColorHex: accent,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );
    final moneyFormat = NumFormat.custom(formatCode: '#,##0.00;[Red]-#,##0.00');
    final amountStyle = CellStyle(
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );
    final totalStyle = CellStyle(
      bold: true,
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );

    excel.appendRow(labels.sheetName, [
      TextCellValue(labels.date),
      TextCellValue(labels.type),
      TextCellValue(labels.category),
      TextCellValue(labels.description),
      TextCellValue(labels.amount),
      TextCellValue(labels.notes),
    ]);

    final sorted = [...transactions]..sort((a, b) => a.date.compareTo(b.date));
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
    for (final t in sorted) {
      final isIncome = t.type == TransactionType.income;
      excel.appendRow(labels.sheetName, [
        TextCellValue(dateFormat.format(t.date)),
        TextCellValue(isIncome ? labels.income : labels.expense),
        TextCellValue(t.category),
        TextCellValue(t.description),
        DoubleCellValue(isIncome ? t.amount : -t.amount),
        TextCellValue(t.notes),
      ]);
    }

    final income = transactions
        .where((t) => t.type == TransactionType.income)
        .fold<double>(0, (sum, t) => sum + t.amount);
    final expenses = transactions
        .where((t) => t.type == TransactionType.expense)
        .fold<double>(0, (sum, t) => sum + t.amount);

    excel.appendRow(labels.sheetName, [null, null, null, null, null, null]);
    excel.appendRow(labels.sheetName, [
      null,
      null,
      null,
      TextCellValue(labels.income),
      DoubleCellValue(income),
      null,
    ]);
    excel.appendRow(labels.sheetName, [
      null,
      null,
      null,
      TextCellValue(labels.expense),
      DoubleCellValue(expenses),
      null,
    ]);
    excel.appendRow(labels.sheetName, [
      null,
      null,
      null,
      TextCellValue(l10n.pdfReportBalance),
      DoubleCellValue(income - expenses),
      null,
    ]);

    final dataSheet = excel[labels.sheetName];
    for (var column = 0; column < 6; column++) {
      dataSheet
              .cell(
                CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0),
              )
              .cellStyle =
          headerStyle;
    }
    for (var row = 1; row <= sorted.length; row++) {
      dataSheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row))
              .cellStyle =
          amountStyle;
    }
    final firstTotalRow = sorted.length + 2;
    for (var row = firstTotalRow; row < firstTotalRow + 3; row++) {
      dataSheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row))
          .cellStyle = CellStyle(
        bold: true,
      );
      dataSheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row))
              .cellStyle =
          totalStyle;
    }
    dataSheet.setRowHeight(0, 24);
    dataSheet.setColumnWidth(0, 18);
    dataSheet.setColumnWidth(1, 12);
    dataSheet.setColumnWidth(2, 20);
    dataSheet.setColumnWidth(3, 38);
    dataSheet.setColumnWidth(4, 14);
    dataSheet.setColumnWidth(5, 38);

    _buildSummarySheet(
      excel: excel,
      l10n: l10n,
      transactions: transactions,
      currencySymbol: currencySymbol,
      income: income,
      expenses: expenses,
      accent: accent,
      muted: muted,
      moneyFormat: moneyFormat,
    );

    if (categoryTotals.isNotEmpty) {
      _buildCategorySheet(
        excel: excel,
        l10n: l10n,
        categoryTotals: categoryTotals,
        expenses: expenses,
        accent: accent,
        muted: muted,
        moneyFormat: moneyFormat,
      );
    }
    if (budget != null) {
      _buildBudgetSheet(
        excel: excel,
        l10n: l10n,
        budget: budget,
        categoryTotals: categoryTotals,
        categoryNamesById: categoryNamesById,
        accent: accent,
        muted: muted,
        moneyFormat: moneyFormat,
      );
    }

    return excel.encode();
  }

  static void _buildCategorySheet({
    required Excel excel,
    required AppLocalizations l10n,
    required Map<String, double> categoryTotals,
    required double expenses,
    required ExcelColor accent,
    required ExcelColor muted,
    required NumFormat moneyFormat,
  }) {
    final sheetName = l10n.financeExpensesByCategory;
    final entries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      backgroundColorHex: accent,
      horizontalAlign: HorizontalAlign.Center,
    );
    final moneyStyle = CellStyle(
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );
    final totalStyle = CellStyle(
      bold: true,
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );

    excel.appendRow(sheetName, [TextCellValue(l10n.financeExpensesByCategory)]);
    excel.appendRow(sheetName, [null]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.financeCategory),
      TextCellValue(l10n.financeAmount),
      TextCellValue(l10n.progress),
    ]);
    for (final entry in entries) {
      excel.appendRow(sheetName, [
        TextCellValue(entry.key),
        DoubleCellValue(entry.value),
        TextCellValue(
          expenses > 0
              ? '${(entry.value / expenses * 100).toStringAsFixed(1)}%'
              : '—',
        ),
      ]);
    }
    excel.appendRow(sheetName, [null, null, null]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.total),
      DoubleCellValue(expenses),
      TextCellValue('100%'),
    ]);

    final sheet = excel[sheetName];
    sheet.cell(CellIndex.indexByString('A1')).cellStyle = CellStyle(
      fontSize: 16,
      bold: true,
      fontColorHex: accent,
    );
    for (var column = 0; column < 3; column++) {
      sheet
              .cell(
                CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 2),
              )
              .cellStyle =
          headerStyle;
    }
    for (var row = 3; row <= entries.length + 2; row++) {
      sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row))
              .cellStyle =
          moneyStyle;
    }
    final totalRow = entries.length + 4;
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totalRow))
        .cellStyle = CellStyle(
      bold: true,
      fontColorHex: muted,
    );
    sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: totalRow),
            )
            .cellStyle =
        totalStyle;
    sheet.setColumnWidth(0, 30);
    sheet.setColumnWidth(1, 16);
    sheet.setColumnWidth(2, 12);
    sheet.setRowHeight(0, 26);
    sheet.setRowHeight(2, 22);
  }

  static void _buildBudgetSheet({
    required Excel excel,
    required AppLocalizations l10n,
    required MonthlyBudget budget,
    required Map<String, double> categoryTotals,
    required Map<String, String> categoryNamesById,
    required ExcelColor accent,
    required ExcelColor muted,
    required NumFormat moneyFormat,
  }) {
    final sheetName = l10n.financeMonthlyBudget;
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      backgroundColorHex: accent,
      horizontalAlign: HorizontalAlign.Center,
    );
    final labelStyle = CellStyle(bold: true);
    final moneyStyle = CellStyle(
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );
    final totalStyle = CellStyle(
      bold: true,
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );

    excel.appendRow(sheetName, [TextCellValue(l10n.financeMonthlyBudget)]);
    excel.appendRow(sheetName, [null]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.financeIncome),
      DoubleCellValue(budget.plannedIncome),
    ]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.financeExpense),
      DoubleCellValue(budget.plannedExpenses),
    ]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.pdfReportBalance),
      DoubleCellValue(budget.plannedIncome - budget.plannedExpenses),
    ]);
    excel.appendRow(sheetName, [null]);
    final effectiveLimits = <String, double>{};
    for (final entry in budget.categoryLimitsById.entries) {
      final name = categoryNamesById[entry.key];
      if (name != null) effectiveLimits[name] = entry.value;
    }
    for (final entry in budget.categoryLimits.entries) {
      effectiveLimits.putIfAbsent(entry.key, () => entry.value);
    }
    if (effectiveLimits.isNotEmpty) {
      excel.appendRow(sheetName, [TextCellValue(l10n.financeCategoryLimits)]);
      excel.appendRow(sheetName, [
        TextCellValue(l10n.financeCategory),
        TextCellValue(l10n.financeLimit),
        TextCellValue(l10n.financeExpense),
        TextCellValue(l10n.pdfReportBalance),
      ]);
      final limits = effectiveLimits.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final limit in limits) {
        final spent = categoryTotals[limit.key] ?? 0;
        excel.appendRow(sheetName, [
          TextCellValue(limit.key),
          DoubleCellValue(limit.value),
          DoubleCellValue(spent),
          DoubleCellValue(limit.value - spent),
        ]);
      }
    }

    final sheet = excel[sheetName];
    sheet.cell(CellIndex.indexByString('A1')).cellStyle = CellStyle(
      fontSize: 16,
      bold: true,
      fontColorHex: accent,
    );
    for (var row = 2; row <= 4; row++) {
      sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row))
              .cellStyle =
          labelStyle;
      sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row))
              .cellStyle =
          moneyStyle;
    }
    final limitHeaderRow = 7;
    for (var column = 0; column < 4; column++) {
      sheet
              .cell(
                CellIndex.indexByColumnRow(
                  columnIndex: column,
                  rowIndex: limitHeaderRow,
                ),
              )
              .cellStyle =
          headerStyle;
    }
    final limitRows = effectiveLimits.length;
    for (
      var row = limitHeaderRow + 1;
      row <= limitHeaderRow + limitRows;
      row++
    ) {
      for (var column = 1; column < 4; column++) {
        sheet
                .cell(
                  CellIndex.indexByColumnRow(
                    columnIndex: column,
                    rowIndex: row,
                  ),
                )
                .cellStyle =
            moneyStyle;
      }
    }
    sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 2))
            .cellStyle =
        totalStyle;
    sheet.setColumnWidth(0, 28);
    sheet.setColumnWidth(1, 16);
    sheet.setColumnWidth(2, 16);
    sheet.setColumnWidth(3, 16);
    sheet.setRowHeight(0, 26);
    sheet.cell(CellIndex.indexByString('A6')).cellStyle = CellStyle(
      bold: true,
      fontColorHex: muted,
    );
  }

  /// A printable cover sheet for the workbook: period, totals, balance and
  /// the same privacy notice the PDF reports carry.
  static void _buildSummarySheet({
    required Excel excel,
    required AppLocalizations l10n,
    required List<FinanceTransaction> transactions,
    required String currencySymbol,
    required double income,
    required double expenses,
    required ExcelColor accent,
    required ExcelColor muted,
    required NumFormat moneyFormat,
  }) {
    final sheetName = l10n.pdfReportSummary;
    final titleStyle = CellStyle(
      fontSize: 18,
      bold: true,
      fontColorHex: accent,
    );
    final generatedStyle = CellStyle(fontSize: 10, fontColorHex: muted);
    final labelStyle = CellStyle(bold: true);
    final moneyStyle = CellStyle(
      bold: true,
      numberFormat: moneyFormat,
      horizontalAlign: HorizontalAlign.Right,
    );
    final noticeTitleStyle = CellStyle(
      fontSize: 9,
      bold: true,
      fontColorHex: accent,
    );
    final noticeStyle = CellStyle(
      fontSize: 9,
      italic: true,
      fontColorHex: muted,
      textWrapping: TextWrapping.WrapText,
    );

    final dates = transactions.map((t) => t.date).toList()..sort();
    final range = dates.isEmpty
        ? l10n.pdfReportNotSet
        : '${FormatPrefs.formatDate(dates.first)} – '
              '${FormatPrefs.formatDate(dates.last)}';

    excel.appendRow(sheetName, [TextCellValue(l10n.financeReportTitle)]);
    excel.appendRow(sheetName, [
      TextCellValue(
        l10n.pdfReportGeneratedOn(FormatPrefs.formatDateTime(DateTime.now())),
      ),
    ]);
    excel.appendRow(sheetName, [null]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.pdfReportDateRange),
      TextCellValue(range),
    ]);
    excel.appendRow(sheetName, [
      TextCellValue(l10n.financeTransactions),
      TextCellValue('${transactions.length}'),
    ]);
    excel.appendRow(sheetName, [null]);
    excel.appendRow(sheetName, [
      TextCellValue('${l10n.financeIncome} ($currencySymbol)'),
      DoubleCellValue(income),
    ]);
    excel.appendRow(sheetName, [
      TextCellValue('${l10n.financeExpense} ($currencySymbol)'),
      DoubleCellValue(expenses),
    ]);
    excel.appendRow(sheetName, [
      TextCellValue('${l10n.pdfReportBalance} ($currencySymbol)'),
      DoubleCellValue(income - expenses),
    ]);
    excel.appendRow(sheetName, [null]);
    excel.appendRow(sheetName, [TextCellValue(l10n.pdfReportDisclaimerTitle)]);
    excel.appendRow(sheetName, [TextCellValue(l10n.pdfReportDisclaimer)]);

    final sheet = excel[sheetName];
    sheet.cell(CellIndex.indexByString('A1')).cellStyle = titleStyle;
    sheet.cell(CellIndex.indexByString('A2')).cellStyle = generatedStyle;
    for (var row = 4; row <= 5; row++) {
      sheet
              .cell(
                CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row - 1),
              )
              .cellStyle =
          labelStyle;
    }
    for (var row = 7; row <= 9; row++) {
      sheet
              .cell(
                CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row - 1),
              )
              .cellStyle =
          labelStyle;
      sheet
              .cell(
                CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row - 1),
              )
              .cellStyle =
          moneyStyle;
    }
    sheet.cell(CellIndex.indexByString('A11')).cellStyle = noticeTitleStyle;
    sheet.cell(CellIndex.indexByString('A12')).cellStyle = noticeStyle;
    sheet.setColumnWidth(0, 28);
    sheet.setColumnWidth(1, 46);
    sheet.setRowHeight(0, 30);
    sheet.setRowHeight(11, 90);
    excel.merge(
      sheetName,
      CellIndex.indexByString('A1'),
      CellIndex.indexByString('B1'),
    );
    excel.merge(
      sheetName,
      CellIndex.indexByString('A2'),
      CellIndex.indexByString('B2'),
    );
    excel.merge(
      sheetName,
      CellIndex.indexByString('A12'),
      CellIndex.indexByString('B12'),
    );
  }
}
