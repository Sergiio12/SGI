// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../l10n/app_localizations.dart';
import '../models/task.dart';
import 'format_prefs.dart';

/// Shared visual language for every PDF the app exports.
///
/// The reports are read outside the app, often next to printed documents, so
/// they use the same restrained palette and typography instead of the default
/// PDF fonts. Keeping the chrome here means a change to the header, footer or
/// disclaimer reaches every report at once.
class PdfReportTheme {
  PdfReportTheme._();

  static final PdfColor accent = PdfColor.fromHex('#1F2937');
  static final PdfColor ink = PdfColor.fromHex('#111827');
  static final PdfColor body = PdfColor.fromHex('#1F2937');
  static final PdfColor muted = PdfColor.fromHex('#6B7280');
  static final PdfColor line = PdfColor.fromHex('#D1D5DB');
  static final PdfColor panel = PdfColor.fromHex('#F3F4F6');
  static final PdfColor success = PdfColor.fromHex('#1F6F43');
  static final PdfColor warning = PdfColor.fromHex('#8A5A00');
  static final PdfColor danger = PdfColor.fromHex('#9B1C1C');
  static final PdfColor info = PdfColor.fromHex('#1F3A5F');

  static const pw.EdgeInsets pageMargin = pw.EdgeInsets.fromLTRB(
    36,
    32,
    36,
    28,
  );

  /// Height of the metadata table plus the notice. If less space is left, the
  /// block moves to a fresh page instead of splitting the table.
  static const double metadataBlockHeight = 190;

  static final pw.TextStyle titleStyle = pw.TextStyle(
    fontSize: 21,
    fontWeight: pw.FontWeight.bold,
    color: ink,
    lineSpacing: 1.2,
  );
  static final pw.TextStyle subtitleStyle = pw.TextStyle(
    fontSize: 9,
    color: muted,
  );
  static final pw.TextStyle sectionStyle = pw.TextStyle(
    fontSize: 8.5,
    fontWeight: pw.FontWeight.bold,
    color: ink,
    letterSpacing: 0.9,
  );
  static final pw.TextStyle labelStyle = pw.TextStyle(
    fontSize: 8,
    fontWeight: pw.FontWeight.bold,
    color: muted,
  );
  static final pw.TextStyle valueStyle = pw.TextStyle(
    fontSize: 9.5,
    color: body,
  );
  static final pw.TextStyle smallStyle = pw.TextStyle(
    fontSize: 7.5,
    color: muted,
  );
  static final pw.TextStyle bodyStyle = pw.TextStyle(
    fontSize: 9.5,
    color: body,
    lineSpacing: 1.6,
  );

  static Future<pw.ThemeData>? _themeFuture;

  /// Poppins ships with the app, so the report does not depend on the reader
  /// having the font installed. The theme also makes bold labels use the real
  /// bold face instead of the PDF renderer's synthetic one.
  ///
  /// The fonts are ~200 KB each; keep them across exports.
  static Future<pw.ThemeData> loadTheme() => _themeFuture ??= _loadTheme();

  static Future<pw.ThemeData> _loadTheme() async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-Regular.ttf'),
    );
    final semibold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'),
    );
    final italic = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Poppins-Italic.ttf'),
    );
    return pw.ThemeData.withFont(base: regular, bold: semibold, italic: italic);
  }

  static String generatedLabel(AppLocalizations l10n) =>
      l10n.pdfReportGeneratedOn(FormatPrefs.formatDateTime(DateTime.now()));

  /// Task priority colour shared by every PDF report.
  static PdfColor priorityColor(TaskPriority priority) => switch (priority) {
    TaskPriority.urgent => danger,
    TaskPriority.high => warning,
    TaskPriority.medium => info,
    TaskPriority.low => muted,
  };

  /// Task status colour shared by every PDF report.
  static PdfColor taskStatusColor(TaskStatus status) => switch (status) {
    TaskStatus.completed => success,
    TaskStatus.inProgress => info,
    TaskStatus.cancelled => muted,
    TaskStatus.pending => warning,
  };

  /// First-page masthead: brand, report type, generated date, title and a
  /// short context line. It deliberately has no box so a long title can wrap.
  static pw.Widget reportHeader({
    required AppLocalizations l10n,
    required String reportType,
    required String title,
    String? subtitle,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(height: 1, width: double.infinity, color: ink),
        pw.SizedBox(height: 14),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(
              children: [
                pw.Container(
                  width: 28,
                  height: 28,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: ink, width: 1),
                  ),
                  child: pw.Text(
                    'SGI',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: ink,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                pw.SizedBox(width: 9),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'SGI · SECOND BRAIN',
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                        color: muted,
                        letterSpacing: 1.1,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      reportType.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: accent,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.Text(
              generatedLabel(l10n),
              style: smallStyle,
              textAlign: pw.TextAlign.right,
            ),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text(title, style: titleStyle),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          pw.SizedBox(height: 5),
          pw.Text(subtitle, style: subtitleStyle),
        ],
        pw.SizedBox(height: 14),
      ],
    );
  }

  /// Compact header repeated on pages 2..N.
  static pw.Widget runningHeader({
    required String reportType,
    required String title,
  }) {
    return pw.Column(
      children: [
        pw.Row(
          children: [
            pw.Text(
              'SGI · ${reportType.toUpperCase()}',
              style: pw.TextStyle(
                fontSize: 7,
                fontWeight: pw.FontWeight.bold,
                color: muted,
                letterSpacing: 0.7,
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: pw.Text(
                title,
                textAlign: pw.TextAlign.right,
                maxLines: 1,
                overflow: pw.TextOverflow.clip,
                style: smallStyle,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 5),
        pw.Divider(color: line, height: 1),
        pw.SizedBox(height: 8),
      ],
    );
  }

  /// Page footer shared by every report. Page numbers only make sense once the
  /// document has more than one page, so the total is hidden otherwise.
  static pw.Widget footer(pw.Context context, AppLocalizations l10n) {
    return pw.Column(
      children: [
        pw.Divider(color: line, height: 1),
        pw.SizedBox(height: 5),
        pw.Row(
          children: [
            pw.Text(l10n.pdfGeneratedBy, style: smallStyle),
            pw.SizedBox(width: 8),
            pw.Text(
              '· ${l10n.pdfReportConfidential}',
              style: pw.TextStyle(fontSize: 7, color: muted),
            ),
            pw.Spacer(),
            pw.Text(
              l10n.pdfReportPageOf(context.pageNumber, context.pagesCount),
              style: smallStyle,
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget sectionTitle(String text) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 14, bottom: 7),
      padding: const pw.EdgeInsets.only(bottom: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: ink, width: 0.8)),
      ),
      child: pw.Text(text.toUpperCase(), style: sectionStyle),
    );
  }

  /// Label/value grid used for short facts. Long user text goes through
  /// [bodyText] instead, because a boxed paragraph cannot split across pages.
  static pw.Widget fieldTable(List<(String, String)> fields) {
    if (fields.isEmpty) return pw.SizedBox();
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: line, width: 0.6),
      ),
      child: pw.Column(
        children: [
          for (var i = 0; i < fields.length; i++)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              decoration: i == fields.length - 1
                  ? null
                  : pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: line, width: 0.6),
                      ),
                    ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 118,
                    child: pw.Text(fields[i].$1, style: labelStyle),
                  ),
                  pw.Expanded(child: pw.Text(fields[i].$2, style: valueStyle)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget summaryCards(List<PdfReportMetric> metrics) {
    final rows = <pw.Widget>[];
    for (var start = 0; start < metrics.length; start += 3) {
      final chunk = metrics.sublist(start, math.min(start + 3, metrics.length));
      if (rows.isNotEmpty) rows.add(pw.SizedBox(height: 8));
      rows.add(
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < chunk.length; i++) ...[
              if (i > 0) pw.SizedBox(width: 8),
              pw.Expanded(child: _metricCard(chunk[i])),
            ],
          ],
        ),
      );
    }
    return pw.Column(children: rows);
  }

  static pw.Widget _metricCard(PdfReportMetric metric) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: line, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            metric.label.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: pw.FontWeight.bold,
              color: muted,
              letterSpacing: 0.6,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            metric.value,
            maxLines: 2,
            overflow: pw.TextOverflow.clip,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget progressBar(double value, {PdfColor? color}) {
    return pw.LinearProgressIndicator(
      value: value.clamp(0, 1),
      valueColor: color ?? accent,
      backgroundColor: line,
      minHeight: 6,
    );
  }

  /// Long user content. [pw.Paragraph] uses the spanning text mode required by
  /// [pw.MultiPage], so a note or diary entry longer than a page keeps flowing
  /// instead of overflowing the first page.
  static pw.Widget bodyText(String text) {
    return pw.Paragraph(
      text: text,
      textAlign: pw.TextAlign.left,
      style: bodyStyle,
      margin: const pw.EdgeInsets.only(bottom: 4),
    );
  }

  static pw.Widget divider() => pw.Divider(color: line, height: 18);

  /// Closing notice: what generated the file, who it may contain data about
  /// and the limits of an automatic report. It is intentionally not in the
  /// page footer: repeated legalese on every page is noise.
  static pw.Widget disclaimer(AppLocalizations l10n) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 18),
      padding: const pw.EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: pw.BoxDecoration(
        color: panel,
        border: pw.Border(left: pw.BorderSide(color: accent, width: 2.5)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            l10n.pdfReportDisclaimerTitle.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: ink,
              letterSpacing: 0.8,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            l10n.pdfReportDisclaimer,
            style: pw.TextStyle(fontSize: 7.5, color: muted, lineSpacing: 1.5),
          ),
        ],
      ),
    );
  }
}

/// One number shown in the first-page summary.
class PdfReportMetric {
  final String label;
  final String value;
  final PdfColor? color;

  const PdfReportMetric(this.label, this.value, {this.color});
}
