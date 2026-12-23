// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/finance_transaction.dart';
import '../models/goal.dart';
import '../models/note.dart';
import '../models/project.dart';
import '../models/task.dart';
import 'byte_format.dart';
import 'format_prefs.dart';
import 'localization.dart';
import 'logging.dart';
import 'notification_service_v2.dart';
import 'pdf_report_theme.dart';
import 'status_helpers.dart';
import 'temporary_file_cleanup.dart';

class SingleItemPdfExporter {
  SingleItemPdfExporter._();

  static Future<void> shareTaskPdf(Task task) async {
    final l10n = currentLocalizations();
    final document = await buildTaskDocument(task, l10n);
    await _sharePdf(document, '${l10n.task}_${_sanitize(task.title)}');
  }

  /// Exposed so the visual harness can render a report without sharing it.
  static Future<pw.Document> buildTaskDocument(
    Task task,
    AppLocalizations l10n,
  ) async {
    final theme = await PdfReportTheme.loadTheme();
    final document = _document(
      title: '${l10n.task} · ${task.title}',
      subject: l10n.task,
    );
    final done = task.subtasks.where((subtask) => subtask.isDone).length;

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(
                reportType: l10n.task,
                title: task.title,
              ),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.task,
            title: task.title,
            subtitle:
                '${task.status.labelOf(l10n)} · '
                '${task.priority.labelOf(l10n)}',
          ),
          PdfReportTheme.summaryCards([
            PdfReportMetric(
              l10n.status,
              task.status.labelOf(l10n),
              color: PdfReportTheme.taskStatusColor(task.status),
            ),
            PdfReportMetric(
              l10n.sortPriority,
              task.priority.labelOf(l10n),
              color: PdfReportTheme.priorityColor(task.priority),
            ),
            PdfReportMetric(
              l10n.sortDueDate,
              task.dueDate == null
                  ? l10n.pdfReportNotSet
                  : _taskDate(l10n, task),
            ),
          ]),
          if (task.subtasks.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            PdfReportTheme.progressBar(task.progress),
            pw.SizedBox(height: 4),
            pw.Text(
              l10n.progressOfTotal(done, task.subtasks.length),
              style: PdfReportTheme.smallStyle,
            ),
          ],
          PdfReportTheme.sectionTitle(l10n.details),
          PdfReportTheme.fieldTable([
            (l10n.status, task.status.labelOf(l10n)),
            (l10n.sortPriority, task.priority.labelOf(l10n)),
            (l10n.sortDueDate, _taskDate(l10n, task)),
            (l10n.estimatedHours, _hours(task.estimatedHours)),
            if (task.actualHours != null)
              (l10n.actualHours, _hours(task.actualHours!)),
          ]),
          if (task.description.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.financeDescription),
            PdfReportTheme.bodyText(task.description),
          ],
          if (task.subtasks.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.subtasks),
            ...task.subtasks.map((subtask) => _subtaskRow(l10n, subtask)),
          ],
          pw.NewPage(freeSpace: PdfReportTheme.metadataBlockHeight),
          PdfReportTheme.sectionTitle(l10n.pdfReportMetadata),
          PdfReportTheme.fieldTable([
            (l10n.itemCreated, FormatPrefs.formatDateTime(task.createdAt)),
            (l10n.itemUpdated, FormatPrefs.formatDateTime(task.updatedAt)),
            if (task.tags.isNotEmpty) (l10n.tags, task.tags.join(', ')),
          ]),
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );

    return document;
  }

  static Future<void> shareProjectPdf(
    Project project, {
    Map<String, String>? tagNames,
  }) async {
    final l10n = currentLocalizations();
    final document = await buildProjectDocument(
      project,
      l10n,
      tagNames: tagNames,
    );
    await _sharePdf(document, '${l10n.project}_${_sanitize(project.title)}');
  }

  /// Exposed so the visual harness can render a report without sharing it.
  static Future<pw.Document> buildProjectDocument(
    Project project,
    AppLocalizations l10n, {
    Map<String, String>? tagNames,
  }) async {
    final theme = await PdfReportTheme.loadTheme();
    final document = _document(
      title: '${l10n.project} · ${project.title}',
      subject: l10n.project,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(
                reportType: l10n.project,
                title: project.title,
              ),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.project,
            title: project.title,
            subtitle:
                '${project.status.labelOf(l10n)} · '
                '${project.priority.labelOf(l10n)}',
          ),
          PdfReportTheme.summaryCards([
            PdfReportMetric(
              l10n.status,
              project.status.labelOf(l10n),
              color: _projectStatusColor(project.status),
            ),
            PdfReportMetric(
              l10n.sortPriority,
              project.priority.labelOf(l10n),
              color: PdfReportTheme.priorityColor(project.priority),
            ),
            PdfReportMetric(
              l10n.projectDeadline,
              project.deadline == null
                  ? l10n.pdfReportNotSet
                  : FormatPrefs.formatDate(project.deadline!),
            ),
          ]),
          PdfReportTheme.sectionTitle(l10n.details),
          PdfReportTheme.fieldTable([
            (l10n.status, project.status.labelOf(l10n)),
            (l10n.sortPriority, project.priority.labelOf(l10n)),
            (l10n.tripStartDate, FormatPrefs.formatDate(project.startDate)),
            (
              l10n.projectDeadline,
              project.deadline == null
                  ? l10n.pdfReportNotSet
                  : FormatPrefs.formatDate(project.deadline!),
            ),
            if (project.areas.isNotEmpty)
              (l10n.projectAreas, project.areas.join(', ')),
          ]),
          if (project.description.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.financeDescription),
            PdfReportTheme.bodyText(project.description),
          ],
          if (project.objective.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.objective),
            PdfReportTheme.bodyText(project.objective),
          ],
          pw.NewPage(freeSpace: PdfReportTheme.metadataBlockHeight),
          PdfReportTheme.sectionTitle(l10n.pdfReportMetadata),
          PdfReportTheme.fieldTable([
            (l10n.itemCreated, FormatPrefs.formatDateTime(project.createdAt)),
            (l10n.itemUpdated, FormatPrefs.formatDateTime(project.updatedAt)),
            if (project.tags.isNotEmpty)
              (
                l10n.tags,
                project.tags
                    .map((id) => tagNames?[id] ?? id)
                    .join(', '),
              ),
          ]),
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );

    return document;
  }

  static Future<void> shareGoalPdf(Goal goal) async {
    final l10n = currentLocalizations();
    final document = await buildGoalDocument(goal, l10n);
    await _sharePdf(document, '${l10n.objective}_${_sanitize(goal.title)}');
  }

  /// Exposed so the visual harness can render a report without sharing it.
  static Future<pw.Document> buildGoalDocument(
    Goal goal,
    AppLocalizations l10n,
  ) async {
    final theme = await PdfReportTheme.loadTheme();
    final document = _document(
      title: '${l10n.objective} · ${goal.title}',
      subject: l10n.objective,
    );
    final percent = (goal.progress * 100).round();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(
                reportType: l10n.objective,
                title: goal.title,
              ),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.objective,
            title: goal.title,
            subtitle: '${goal.horizon.labelOf(l10n)} · ${goal.metricLabel}',
          ),
          PdfReportTheme.summaryCards([
            PdfReportMetric(
              l10n.progress,
              '$percent%',
              color: PdfReportTheme.accent,
            ),
            PdfReportMetric(l10n.horizon, goal.horizon.labelOf(l10n)),
            PdfReportMetric(l10n.metric, goal.metricLabel),
          ]),
          pw.SizedBox(height: 10),
          PdfReportTheme.progressBar(goal.progress),
          pw.SizedBox(height: 4),
          pw.Text(
            '${l10n.goalCurrent}: ${FormatPrefs.formatNumber(goal.currentValue)} · '
            '${l10n.goalTarget}: ${FormatPrefs.formatNumber(goal.targetValue)}',
            style: PdfReportTheme.smallStyle,
          ),
          PdfReportTheme.sectionTitle(l10n.details),
          PdfReportTheme.fieldTable([
            (l10n.horizon, goal.horizon.labelOf(l10n)),
            (l10n.metric, goal.metricLabel),
            (l10n.goalCurrent, FormatPrefs.formatNumber(goal.currentValue)),
            (l10n.goalTarget, FormatPrefs.formatNumber(goal.targetValue)),
            (l10n.progress, '$percent%'),
          ]),
          if (goal.description.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.financeDescription),
            PdfReportTheme.bodyText(goal.description),
          ],
          pw.NewPage(freeSpace: PdfReportTheme.metadataBlockHeight),
          PdfReportTheme.sectionTitle(l10n.pdfReportMetadata),
          PdfReportTheme.fieldTable([
            (l10n.itemCreated, FormatPrefs.formatDateTime(goal.createdAt)),
            (l10n.itemUpdated, FormatPrefs.formatDateTime(goal.updatedAt)),
            if (goal.tags.isNotEmpty) (l10n.tags, goal.tags.join(', ')),
          ]),
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );

    return document;
  }

  static Future<void> shareNotePdf(Note note) async {
    final l10n = currentLocalizations();
    final document = await buildNoteDocument(note, l10n);
    final title = note.title.isEmpty ? l10n.note : note.title;
    await _sharePdf(document, '${l10n.note}_${_sanitize(title)}');
  }

  /// Exposed so the visual harness can render a report without sharing it.
  static Future<pw.Document> buildNoteDocument(
    Note note,
    AppLocalizations l10n,
  ) async {
    final theme = await PdfReportTheme.loadTheme();
    final document = _document(
      title: '${l10n.note} · ${note.title}',
      subject: l10n.note,
    );
    final title = note.title.isEmpty ? l10n.note : note.title;

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(reportType: l10n.note, title: title),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.note,
            title: title,
            subtitle: note.notebook.isEmpty ? null : note.notebook,
          ),
          PdfReportTheme.summaryCards([
            PdfReportMetric(l10n.notebook, note.notebook),
            PdfReportMetric(
              l10n.fieldPinned,
              note.isPinned ? l10n.yes : l10n.no,
              color: note.isPinned ? PdfReportTheme.accent : null,
            ),
            PdfReportMetric(
              l10n.pdfReportAttachments,
              '${note.attachments.length}',
            ),
          ]),
          if (note.content.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.content),
            PdfReportTheme.bodyText(note.content),
          ],
          if (note.attachments.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.pdfReportAttachments),
            ...note.attachments.map(
              (attachment) => PdfReportTheme.bodyText(
                '${attachment.fileName} · ${formatBytes(attachment.size)}',
              ),
            ),
          ],
          pw.NewPage(freeSpace: PdfReportTheme.metadataBlockHeight),
          PdfReportTheme.sectionTitle(l10n.pdfReportMetadata),
          PdfReportTheme.fieldTable([
            (l10n.notebook, note.notebook),
            (l10n.itemCreated, FormatPrefs.formatDateTime(note.createdAt)),
            (l10n.itemUpdated, FormatPrefs.formatDateTime(note.updatedAt)),
            if (note.tags.isNotEmpty) (l10n.tags, note.tags.join(', ')),
          ]),
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );

    return document;
  }

  static Future<void> shareTransactionPdf(
    FinanceTransaction tx, {
    String currencySymbol = r'$',
  }) async {
    final l10n = currentLocalizations();
    final document = await buildTransactionDocument(
      tx,
      l10n,
      currencySymbol: currencySymbol,
    );
    final title = tx.description.isEmpty ? tx.category : tx.description;
    await _sharePdf(document, '${l10n.transactionLabel}_${_sanitize(title)}');
  }

  /// Exposed so the visual harness can render a report without sharing it.
  static Future<pw.Document> buildTransactionDocument(
    FinanceTransaction tx,
    AppLocalizations l10n, {
    String currencySymbol = r'$',
  }) async {
    final theme = await PdfReportTheme.loadTheme();
    final isIncome = tx.type == TransactionType.income;
    final amount = FormatPrefs.formatMoney(tx.amount, symbol: currencySymbol);
    final title = tx.description.isEmpty ? tx.category : tx.description;
    final document = _document(
      title: '${l10n.transactionLabel} · $title',
      subject: l10n.transactionLabel,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(
                reportType: l10n.transactionLabel,
                title: title,
              ),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => [
          PdfReportTheme.reportHeader(
            l10n: l10n,
            reportType: l10n.transactionLabel,
            title: title,
            subtitle:
                '${isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense}'
                ' · ${FormatPrefs.formatDate(tx.date)}',
          ),
          PdfReportTheme.summaryCards([
            PdfReportMetric(
              l10n.financeAmount,
              amount,
              color: isIncome ? PdfReportTheme.success : PdfReportTheme.danger,
            ),
            PdfReportMetric(
              l10n.type,
              isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense,
            ),
            PdfReportMetric(l10n.financeCategory, tx.category),
          ]),
          PdfReportTheme.sectionTitle(l10n.details),
          PdfReportTheme.fieldTable([
            (
              l10n.type,
              isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense,
            ),
            (l10n.financeAmount, amount),
            (l10n.financeCategory, tx.category),
            (l10n.dateLabel, FormatPrefs.formatDateTime(tx.date)),
          ]),
          if (tx.description.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.financeDescription),
            PdfReportTheme.bodyText(tx.description),
          ],
          if (tx.notes.isNotEmpty) ...[
            PdfReportTheme.sectionTitle(l10n.financeNotes),
            PdfReportTheme.bodyText(tx.notes),
          ],
          pw.NewPage(freeSpace: PdfReportTheme.metadataBlockHeight),
          PdfReportTheme.sectionTitle(l10n.pdfReportMetadata),
          PdfReportTheme.fieldTable([
            (l10n.itemCreated, FormatPrefs.formatDateTime(tx.createdAt)),
            (l10n.itemUpdated, FormatPrefs.formatDateTime(tx.updatedAt)),
            if (tx.tags.isNotEmpty) (l10n.tags, tx.tags.join(', ')),
          ]),
          PdfReportTheme.disclaimer(l10n),
        ],
      ),
    );

    return document;
  }

  static pw.Document _document({
    required String title,
    required String subject,
  }) {
    return pw.Document(
      title: title,
      author: 'SGI · Second Brain',
      subject: subject,
      creator: 'SGI · Second Brain',
      producer: 'SGI',
    );
  }

  static String _taskDate(AppLocalizations l10n, Task task) {
    final due = task.dueDate;
    if (due == null) return l10n.pdfReportNotSet;
    return task.isDateOnlyDue
        ? FormatPrefs.formatDate(due)
        : FormatPrefs.formatDateTime(due);
  }

  static String _hours(double value) => '${FormatPrefs.formatNumber(value)} h';

  static pw.Widget _subtaskRow(AppLocalizations l10n, SubTask subtask) {
    final done = subtask.isDone;
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 7,
            height: 7,
            margin: const pw.EdgeInsets.only(top: 2),
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              color: done ? PdfReportTheme.success : null,
              border: pw.Border.all(
                color: done ? PdfReportTheme.success : PdfReportTheme.muted,
                width: 0.8,
              ),
            ),
          ),
          pw.SizedBox(width: 7),
          pw.Expanded(
            child: pw.Text(
              subtask.title,
              style: pw.TextStyle(
                fontSize: 9,
                color: done ? PdfReportTheme.muted : PdfReportTheme.body,
                decoration: done ? pw.TextDecoration.lineThrough : null,
              ),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            done ? l10n.statusCompleted : l10n.statusPending,
            style: pw.TextStyle(
              fontSize: 7,
              color: done ? PdfReportTheme.success : PdfReportTheme.muted,
            ),
          ),
        ],
      ),
    );
  }

  static PdfColor _projectStatusColor(ProjectStatus status) => switch (status) {
    ProjectStatus.completed => PdfReportTheme.success,
    ProjectStatus.active => PdfReportTheme.info,
    ProjectStatus.paused => PdfReportTheme.warning,
    ProjectStatus.abandoned => PdfReportTheme.muted,
  };

  static Future<void> _sharePdf(pw.Document pdf, String baseName) async {
    final dir = await getTemporaryDirectory();
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final filePath = '${dir.path}/sgi_export_item_$timestamp.pdf';
    final file = File(filePath);
    try {
      await file.writeAsBytes(await pdf.save());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          subject: baseName,
          text: baseName,
        ),
      );
    } catch (error, stack) {
      AppLogger().error(
        'SingleItemPdfExporter: could not share $baseName',
        error: error,
        stack: stack,
        category: LogCategory.storage,
        zone: LogZone.general,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
    } finally {
      scheduleTemporaryPlaintextDeletion(file);
    }
  }

  static String _sanitize(String text) {
    return text.replaceAll(RegExp(r'[^\w\sáéíóúÁÉÍÓÚñÑ]'), '_').trim();
  }
}
