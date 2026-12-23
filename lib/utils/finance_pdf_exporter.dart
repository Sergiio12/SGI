// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/finance_transaction.dart';
import 'format_prefs.dart';
import 'localization.dart';
import 'logging.dart';
import 'pdf_report_theme.dart';
import 'share_outcome.dart';
import 'temporary_file_cleanup.dart';

/// Printable listing of finance transactions.
///
/// Unlike [BulkPdfExporter], which gives every selected item a page, this is
/// one continuous table: a month of movements fits in a handful of pages and
/// stays easy to scan or print.
class FinancePdfExporter {
  FinancePdfExporter._();

  static Future<ShareOutcome> exportTransactions({
    required List<FinanceTransaction> transactions,
    required String currencySymbol,
    required String periodLabel,
    required String baseName,
    Map<String, double> categoryTotals = const {},
  }) async {
    try {
      final document = await buildDocument(
        transactions: transactions,
        currencySymbol: currencySymbol,
        periodLabel: periodLabel,
        categoryTotals: categoryTotals,
      );
      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final filePath = '${dir.path}/sgi_export_finance_$timestamp.pdf';
      final file = File(filePath);
      try {
        await file.writeAsBytes(await document.save());
        final result = await SharePlus.instance.share(
          ShareParams(
            files: [XFile(filePath)],
            subject: '$baseName · $periodLabel',
          ),
        );
        return shareOutcomeFrom(result);
      } finally {
        scheduleTemporaryPlaintextDeletion(file);
      }
    } catch (error, stack) {
      AppLogger().error(
        'FinancePdfExporter: export failed',
        error: error,
        stack: stack,
        category: LogCategory.storage,
        zone: LogZone.finance,
      );
      return ShareOutcome.failed;
    }
  }

  @visibleForTesting
  static Future<pw.Document> buildDocument({
    required List<FinanceTransaction> transactions,
    required String currencySymbol,
    required String periodLabel,
    Map<String, double> categoryTotals = const {},
  }) async {
    final l10n = currentLocalizations();
    final theme = await PdfReportTheme.loadTheme();
    final sorted = [...transactions]..sort((a, b) => a.date.compareTo(b.date));
    final income = sorted
        .where((t) => t.type == TransactionType.income)
        .fold<double>(0, (sum, t) => sum + t.amount);
    final expenses = sorted
        .where((t) => t.type == TransactionType.expense)
        .fold<double>(0, (sum, t) => sum + t.amount);

    final document = pw.Document(
      title: '${l10n.financeReportTitle} · $periodLabel',
      author: 'SGI · Second Brain',
      subject: l10n.financeReportTitle,
      creator: 'SGI · Second Brain',
      producer: 'SGI',
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(
                reportType: l10n.financeReportTitle,
                title: periodLabel,
              ),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.financeReportTitle,
            title: l10n.financeReportTitle,
            subtitle: periodLabel,
          ),
          PdfReportTheme.sectionTitle(l10n.pdfReportSummary),
          PdfReportTheme.summaryCards([
            PdfReportMetric(
              l10n.financeIncome,
              FormatPrefs.formatMoney(income, symbol: currencySymbol),
              color: PdfReportTheme.success,
            ),
            PdfReportMetric(
              l10n.financeExpense,
              FormatPrefs.formatMoney(expenses, symbol: currencySymbol),
              color: PdfReportTheme.danger,
            ),
            PdfReportMetric(
              l10n.pdfReportBalance,
              FormatPrefs.formatMoney(
                income - expenses,
                symbol: currencySymbol,
              ),
              color: income - expenses >= 0
                  ? PdfReportTheme.success
                  : PdfReportTheme.danger,
            ),
            PdfReportMetric(l10n.financeTransactions, '${sorted.length}'),
          ]),
          if (categoryTotals.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.financeExpensesByCategory),
            _buildCategoryTable(categoryTotals, l10n, currencySymbol, expenses),
          ],
          PdfReportTheme.sectionTitle(l10n.financeTransactions),
          _buildTable(sorted, l10n, currencySymbol),
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );
    return document;
  }

  static pw.Widget _buildCategoryTable(
    Map<String, double> categoryTotals,
    AppLocalizations l10n,
    String currencySymbol,
    double expenses,
  ) {
    final entries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final headerStyle = pw.TextStyle(
      fontSize: 7.5,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
      letterSpacing: 0.3,
    );
    return pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(),
        1: pw.FixedColumnWidth(90),
        2: pw.FixedColumnWidth(56),
      },
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(color: PdfReportTheme.line, width: 0.5),
        bottom: pw.BorderSide(color: PdfReportTheme.line, width: 0.5),
      ),
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: PdfReportTheme.accent),
          children: [
            _cell(l10n.financeCategory, style: headerStyle),
            _cell(
              l10n.financeAmount,
              style: headerStyle,
              align: pw.TextAlign.right,
            ),
            _cell(l10n.progress, style: headerStyle, align: pw.TextAlign.right),
          ],
        ),
        for (final entry in entries)
          pw.TableRow(
            children: [
              _cell(entry.key),
              _cell(
                FormatPrefs.formatMoney(entry.value, symbol: currencySymbol),
                align: pw.TextAlign.right,
              ),
              _cell(
                expenses > 0
                    ? '${(entry.value / expenses * 100).toStringAsFixed(1)}%'
                    : '—',
                align: pw.TextAlign.right,
              ),
            ],
          ),
      ],
    );
  }

  static pw.Widget _buildTable(
    List<FinanceTransaction> transactions,
    AppLocalizations l10n,
    String currencySymbol,
  ) {
    final headerStyle = pw.TextStyle(
      fontSize: 7.5,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
      letterSpacing: 0.3,
    );

    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(60),
        1: pw.FixedColumnWidth(44),
        2: pw.FixedColumnWidth(80),
        3: pw.FlexColumnWidth(),
        4: pw.FixedColumnWidth(66),
      },
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(color: PdfReportTheme.line, width: 0.5),
        bottom: pw.BorderSide(color: PdfReportTheme.line, width: 0.5),
      ),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: PdfReportTheme.accent),
          children: [
            _cell(l10n.financeDate, style: headerStyle),
            _cell(l10n.type, style: headerStyle),
            _cell(l10n.financeCategory, style: headerStyle),
            _cell(l10n.financeDescription, style: headerStyle),
            _cell(
              l10n.financeAmount,
              style: headerStyle,
              align: pw.TextAlign.right,
            ),
          ],
        ),
        for (var i = 0; i < transactions.length; i++)
          _row(transactions[i], i.isOdd, currencySymbol, l10n),
      ],
    );
  }

  static pw.Widget _cell(
    String text, {
    pw.TextStyle? style,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Text(text, style: style, textAlign: align),
    );
  }

  static pw.TableRow _row(
    FinanceTransaction transaction,
    bool striped,
    String currencySymbol,
    AppLocalizations l10n,
  ) {
    final isIncome = transaction.type == TransactionType.income;
    final type = isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense;
    final amount =
        '${isIncome ? '+' : '−'}'
        '${FormatPrefs.formatMoney(transaction.amount, symbol: currencySymbol)}';

    return pw.TableRow(
      decoration: striped
          ? pw.BoxDecoration(color: PdfReportTheme.panel)
          : null,
      children: [
        _cell(FormatPrefs.formatDate(transaction.date)),
        _cell(type),
        _cell(transaction.category),
        _cell(
          transaction.description.isEmpty
              ? l10n.pdfReportNotSet
              : transaction.description,
        ),
        _cell(
          amount,
          align: pw.TextAlign.right,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: isIncome ? PdfReportTheme.success : PdfReportTheme.danger,
          ),
        ),
      ],
    );
  }
}
