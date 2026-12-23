// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import '../models/diary_entry.dart';
import '../utils/format_prefs.dart';
import '../utils/localization.dart';
import '../utils/logging.dart';
import '../utils/pdf_report_theme.dart';
import '../utils/search_text.dart';
import '../utils/share_outcome.dart';
import '../utils/temporary_file_cleanup.dart';

class DiaryExportService {
  Future<ShareOutcome> exportToPdf(List<DiaryEntry> entries) {
    return _shareTemporary('pdf', (file, l10n) async {
      final document = await buildPdfDocument(entries, l10n);
      await file.writeAsBytes(await document.save());
    });
  }

  /// Writes, shares and removes the temporary file, turning any failure into a
  /// [ShareOutcome.failed] so callers never see an unhandled exception.
  Future<ShareOutcome> _shareTemporary(
    String extension,
    Future<void> Function(File file, AppLocalizations l10n) write,
  ) async {
    try {
      final l10n = currentLocalizations();
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/sgi_export_diary_${DateTime.now().microsecondsSinceEpoch}.$extension',
      );
      try {
        await write(file, l10n);
        final result = await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: l10n.diaryExportTitle),
        );
        return shareOutcomeFrom(result);
      } finally {
        scheduleTemporaryPlaintextDeletion(file);
      }
    } catch (error, stack) {
      AppLogger().error(
        'DiaryExportService: $extension export failed',
        error: error,
        stack: stack,
        category: LogCategory.storage,
        zone: LogZone.diary,
      );
      return ShareOutcome.failed;
    }
  }

  /// Exposed so the visual harness can render the report without sharing it.
  Future<pw.Document> buildPdfDocument(
    List<DiaryEntry> entries,
    AppLocalizations l10n,
  ) async {
    final theme = await PdfReportTheme.loadTheme();
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    final document = pw.Document(
      title: l10n.diaryExportTitle,
      author: 'SGI · Second Brain',
      subject: l10n.diary,
      creator: 'SGI · Second Brain',
      producer: 'SGI',
    );
    final rated = sorted
        .where((entry) => entry.rating != null)
        .map((entry) => entry.rating!)
        .toList();
    final average = rated.isEmpty
        ? l10n.pdfReportNotSet
        : '${(rated.reduce((a, b) => a + b) / rated.length).toStringAsFixed(1)} / 5';
    final entryWidgets = <pw.Widget>[];
    for (var i = 0; i < sorted.length; i++) {
      _buildEntryPdf(l10n, sorted[i], first: i == 0, into: entryWidgets);
    }

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(
                reportType: l10n.diary,
                title: l10n.diaryExportTitle,
              ),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.diary,
            title: l10n.diaryExportTitle,
            subtitle: _dateRange(l10n, sorted),
          ),
          PdfReportTheme.sectionTitle(l10n.pdfReportSummary),
          PdfReportTheme.summaryCards([
            PdfReportMetric(
              sorted.length == 1
                  ? l10n.diaryEntrySingular
                  : l10n.diaryEntryPlural,
              '${sorted.length}',
              color: PdfReportTheme.accent,
            ),
            PdfReportMetric(l10n.pdfReportDateRange, _dateRange(l10n, sorted)),
            PdfReportMetric(l10n.pdfReportAverageRating, average),
          ]),
          ...entryWidgets,
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );

    return document;
  }

  void _buildEntryPdf(
    AppLocalizations l10n,
    DiaryEntry entry, {
    required bool first,
    required List<pw.Widget> into,
  }) {
    final title = entry.title.isNotEmpty
        ? entry.title
        : FormatPrefs.formatDate(entry.date);
    final meta = <String>[
      if (entry.mood != null) '${l10n.moodLabel}: ${entry.mood}',
      if (entry.rating != null) '${l10n.ratingLabel}: ${entry.rating}/5',
      if (entry.isPinned) l10n.diaryPinned,
      if (entry.tags.isNotEmpty) '${l10n.tags}: ${entry.tags.join(', ')}',
    ];
    final body = plainTextFromRichContent(entry.content);
    into.addAll([
      if (!first) PdfReportTheme.divider(),
      pw.SizedBox(height: first ? 10 : 0),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(width: 3, height: 14, color: PdfReportTheme.accent),
          pw.SizedBox(width: 7),
          pw.Expanded(
            child: pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: PdfReportTheme.ink,
              ),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            FormatPrefs.formatDate(entry.date),
            style: PdfReportTheme.smallStyle,
          ),
        ],
      ),
      if (meta.isNotEmpty) ...[
        pw.SizedBox(height: 4),
        pw.Text(meta.join('  ·  '), style: PdfReportTheme.smallStyle),
      ],
      if (body.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        PdfReportTheme.bodyText(body),
      ],
    ]);
  }

  Future<ShareOutcome> exportToMarkdown(List<DiaryEntry> entries) {
    return _shareTemporary(
      'md',
      (file, l10n) => file.writeAsString(_buildMarkdown(entries, l10n)),
    );
  }

  String _buildMarkdown(List<DiaryEntry> entries, AppLocalizations l10n) {
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    final buffer = StringBuffer();
    buffer.writeln('# ${l10n.diaryExportTitle}');
    buffer.writeln();
    buffer.writeln(
      '_${l10n.exportedOn} '
      '${FormatPrefs.formatDateTime(DateTime.now())}_',
    );
    buffer.writeln();
    buffer.writeln(
      '_${_dateRange(l10n, sorted)} · '
      '${l10n.pdfReportEntryCount(sorted.length)}_',
    );
    buffer.writeln();
    buffer.writeln('---');
    buffer.writeln();

    for (final entry in sorted) {
      final title = entry.title.isNotEmpty
          ? entry.title
          : FormatPrefs.formatDate(entry.date);
      buffer.writeln('## $title');
      buffer.writeln();
      buffer.writeln(
        '**${l10n.dateLabel}:** ${FormatPrefs.formatDate(entry.date)}',
      );
      if (entry.mood != null) {
        buffer.writeln('**${l10n.moodLabel}:** ${entry.mood}');
      }
      if (entry.rating != null) {
        buffer.writeln('**${l10n.ratingLabel}:** ${entry.rating}/5');
      }
      if (entry.tags.isNotEmpty) {
        buffer.writeln('**${l10n.tags}:** ${entry.tags.join(', ')}');
      }
      if (entry.isPinned) {
        buffer.writeln('**${l10n.diaryPinned}:** ${l10n.yes}');
      }
      buffer.writeln();
      buffer.writeln(plainTextFromRichContent(entry.content));
      buffer.writeln();
      buffer.writeln('---');
      buffer.writeln();
    }

    buffer.writeln(
      '> **${l10n.pdfReportDisclaimerTitle}:** '
      '${l10n.pdfReportDisclaimer}',
    );
    return buffer.toString();
  }

  Future<ShareOutcome> exportToJson(List<DiaryEntry> entries) {
    return _shareTemporary(
      'json',
      (file, _) => file.writeAsString(
        jsonEncode(entries.map((e) => e.toJson()).toList()),
      ),
    );
  }

  String _dateRange(AppLocalizations l10n, List<DiaryEntry> entries) {
    if (entries.isEmpty) return l10n.pdfReportNotSet;
    final first = FormatPrefs.formatDate(entries.first.date);
    final last = FormatPrefs.formatDate(entries.last.date);
    return first == last ? first : '$first – $last';
  }
}
