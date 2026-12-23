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

/// One page of a multi-item report. The single-item exporter keeps the long
/// form; this compact form is for "export everything I selected" and stays
/// readable when the selection contains a dozen entries.
class BulkReportEntry {
  final String type;
  final String title;
  final String? subtitle;
  final List<PdfReportMetric> metrics;
  final List<(String, String)> fields;
  final List<(String, String)> bodies;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String> tags;

  const BulkReportEntry({
    required this.type,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.subtitle,
    this.metrics = const [],
    this.fields = const [],
    this.bodies = const [],
    this.tags = const [],
  });
}

class BulkPdfExporter {
  BulkPdfExporter._();

  static Future<void> shareTasksPdf(List<Task> tasks) async {
    if (tasks.isEmpty) return;
    final l10n = currentLocalizations();
    final document = await _buildDocument(
      entries: tasks.map((task) => _taskEntry(task, l10n)).toList(),
      title: l10n.tasks,
      l10n: l10n,
    );
    await _sharePdf(document, l10n.tasks);
  }

  static Future<void> shareGoalsPdf(List<Goal> goals) async {
    if (goals.isEmpty) return;
    final l10n = currentLocalizations();
    final document = await _buildDocument(
      entries: goals.map((goal) => _goalEntry(goal, l10n)).toList(),
      title: l10n.goals,
      l10n: l10n,
    );
    await _sharePdf(document, l10n.goals);
  }

  static Future<void> shareNotesPdf(List<Note> notes) async {
    if (notes.isEmpty) return;
    final l10n = currentLocalizations();
    final document = await _buildDocument(
      entries: notes.map((note) => _noteEntry(note, l10n)).toList(),
      title: l10n.notes,
      l10n: l10n,
    );
    await _sharePdf(document, l10n.notes);
  }

  static Future<void> shareProjectsPdf(
    List<Project> projects, {
    Map<String, String>? tagNames,
  }) async {
    if (projects.isEmpty) return;
    final l10n = currentLocalizations();
    final document = await _buildDocument(
      entries: projects
          .map((project) => _projectEntry(project, l10n, tagNames))
          .toList(),
      title: l10n.projects,
      l10n: l10n,
    );
    await _sharePdf(document, l10n.projects);
  }

  static Future<void> shareTransactionsPdf(
    List<FinanceTransaction> transactions, {
    String currencySymbol = r'$',
  }) async {
    if (transactions.isEmpty) return;
    final l10n = currentLocalizations();
    final document = await _buildDocument(
      entries: transactions
          .map((tx) => _transactionEntry(tx, l10n, currencySymbol))
          .toList(),
      title: l10n.financeTransactions,
      l10n: l10n,
    );
    await _sharePdf(document, l10n.financeTransactions);
  }

  static Future<pw.Document> buildTasksDocument(List<Task> tasks) async {
    final l10n = currentLocalizations();
    return _buildDocument(
      entries: tasks.map((task) => _taskEntry(task, l10n)).toList(),
      title: l10n.tasks,
      l10n: l10n,
    );
  }

  static Future<pw.Document> _buildDocument({
    required List<BulkReportEntry> entries,
    required String title,
    required AppLocalizations l10n,
  }) async {
    final theme = await PdfReportTheme.loadTheme();
    final document = pw.Document(
      title: '$title (${entries.length})',
      author: 'SGI · Second Brain',
      subject: title,
      creator: 'SGI · Second Brain',
      producer: 'SGI',
    );
    final entriesContent = <pw.Widget>[];
    for (var i = 0; i < entries.length; i++) {
      if (i > 0) entriesContent.add(pw.NewPage());
      entriesContent.addAll(_entryPage(entries[i], l10n));
    }
    entriesContent.add(PdfReportTheme.disclaimer(l10n));

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: PdfReportTheme.pageMargin,
        theme: theme,
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : PdfReportTheme.runningHeader(reportType: title, title: title),
        footer: (context) => PdfReportTheme.footer(context, l10n),
        build: (context) => entriesContent,
      ),
    );
    return document;
  }

  static List<pw.Widget> _entryPage(
    BulkReportEntry entry,
    AppLocalizations l10n,
  ) {
    return [
      PdfReportTheme.reportHeader(
        l10n: l10n,
        reportType: entry.type,
        title: entry.title,
        subtitle: entry.subtitle,
      ),
      if (entry.metrics.isNotEmpty) ...[
        PdfReportTheme.sectionTitle(l10n.pdfReportSummary),
        PdfReportTheme.summaryCards(entry.metrics),
      ],
      if (entry.fields.isNotEmpty) ...[
        PdfReportTheme.sectionTitle(l10n.details),
        PdfReportTheme.fieldTable(entry.fields),
      ],
      for (final body in entry.bodies) ...[
        PdfReportTheme.sectionTitle(body.$1),
        PdfReportTheme.bodyText(body.$2),
      ],
      PdfReportTheme.sectionTitle(l10n.pdfReportMetadata),
      PdfReportTheme.fieldTable([
        (l10n.itemCreated, FormatPrefs.formatDateTime(entry.createdAt)),
        (l10n.itemUpdated, FormatPrefs.formatDateTime(entry.updatedAt)),
        if (entry.tags.isNotEmpty) (l10n.tags, entry.tags.join(', ')),
      ]),
    ];
  }

  static BulkReportEntry _taskEntry(Task task, AppLocalizations l10n) {
    final done = task.subtasks.where((subtask) => subtask.isDone).length;
    return BulkReportEntry(
      type: l10n.task,
      title: task.title,
      subtitle: '${task.status.labelOf(l10n)} · ${task.priority.labelOf(l10n)}',
      metrics: [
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
          task.dueDate == null ? l10n.pdfReportNotSet : _taskDate(l10n, task),
        ),
      ],
      fields: [
        (l10n.estimatedHours, _hours(task.estimatedHours)),
        if (task.actualHours != null)
          (l10n.actualHours, _hours(task.actualHours!)),
        if (task.subtasks.isNotEmpty)
          (l10n.subtasks, l10n.progressOfTotal(done, task.subtasks.length)),
      ],
      bodies: [
        if (task.description.isNotEmpty)
          (l10n.financeDescription, task.description),
      ],
      createdAt: task.createdAt,
      updatedAt: task.updatedAt,
      tags: task.tags,
    );
  }

  static BulkReportEntry _goalEntry(Goal goal, AppLocalizations l10n) {
    final percent = (goal.progress * 100).round();
    return BulkReportEntry(
      type: l10n.objective,
      title: goal.title,
      subtitle: '${goal.horizon.labelOf(l10n)} · ${goal.metricLabel}',
      metrics: [
        PdfReportMetric(
          l10n.progress,
          '$percent%',
          color: PdfReportTheme.accent,
        ),
        PdfReportMetric(l10n.horizon, goal.horizon.labelOf(l10n)),
        PdfReportMetric(l10n.metric, goal.metricLabel),
      ],
      fields: [
        (l10n.goalCurrent, FormatPrefs.formatNumber(goal.currentValue)),
        (l10n.goalTarget, FormatPrefs.formatNumber(goal.targetValue)),
        (l10n.progress, '$percent%'),
      ],
      bodies: [
        if (goal.description.isNotEmpty)
          (l10n.financeDescription, goal.description),
      ],
      createdAt: goal.createdAt,
      updatedAt: goal.updatedAt,
      tags: goal.tags,
    );
  }

  static BulkReportEntry _projectEntry(
    Project project,
    AppLocalizations l10n,
    Map<String, String>? tagNames,
  ) {
    final status = project.status.labelOf(l10n);
    return BulkReportEntry(
      type: l10n.project,
      title: project.title,
      subtitle: status,
      metrics: [
        PdfReportMetric(l10n.status, status),
        PdfReportMetric(
          l10n.sortPriority,
          project.priority.labelOf(l10n),
          color: PdfReportTheme.priorityColor(project.priority),
        ),
        PdfReportMetric(
          l10n.projectTargetDate,
          project.deadline == null
              ? l10n.pdfReportNotSet
              : FormatPrefs.formatDate(project.deadline!),
        ),
      ],
      fields: [
        (l10n.startDate, FormatPrefs.formatDate(project.startDate)),
        if (project.objective.isNotEmpty) (l10n.objective, project.objective),
        if (project.goalIds.isNotEmpty)
          (l10n.goals, '${project.goalIds.length}'),
      ],
      bodies: [
        if (project.description.isNotEmpty)
          (l10n.financeDescription, project.description),
      ],
      createdAt: project.createdAt,
      updatedAt: project.updatedAt,
      tags: project.tags.map((id) => tagNames?[id] ?? id).toList(),
    );
  }

  static BulkReportEntry _noteEntry(Note note, AppLocalizations l10n) {
    final title = note.title.isEmpty ? l10n.note : note.title;
    return BulkReportEntry(
      type: l10n.note,
      title: title,
      subtitle: note.notebook.isEmpty ? null : note.notebook,
      metrics: [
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
      ],
      bodies: [
        if (note.content.isNotEmpty) (l10n.content, note.content),
        if (note.attachments.isNotEmpty)
          (
            l10n.pdfReportAttachments,
            note.attachments
                .map(
                  (attachment) =>
                      '${attachment.fileName} · '
                      '${formatBytes(attachment.size)}',
                )
                .join('\n'),
          ),
      ],
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      tags: note.tags,
    );
  }

  static BulkReportEntry _transactionEntry(
    FinanceTransaction tx,
    AppLocalizations l10n,
    String currencySymbol,
  ) {
    final isIncome = tx.type == TransactionType.income;
    return BulkReportEntry(
      type: l10n.transactionLabel,
      title: tx.description.isEmpty ? tx.category : tx.description,
      subtitle:
          '${isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense}'
          ' · ${FormatPrefs.formatDate(tx.date)}',
      metrics: [
        PdfReportMetric(
          l10n.financeAmount,
          FormatPrefs.formatMoney(tx.amount, symbol: currencySymbol),
          color: isIncome ? PdfReportTheme.success : PdfReportTheme.danger,
        ),
        PdfReportMetric(
          l10n.type,
          isIncome ? l10n.financeTypeIncome : l10n.financeTypeExpense,
        ),
        PdfReportMetric(l10n.financeCategory, tx.category),
      ],
      fields: [
        (l10n.financeCategory, tx.category),
        (l10n.dateLabel, FormatPrefs.formatDateTime(tx.date)),
      ],
      bodies: [
        if (tx.description.isNotEmpty)
          (l10n.financeDescription, tx.description),
        if (tx.notes.isNotEmpty) (l10n.financeNotes, tx.notes),
      ],
      createdAt: tx.createdAt,
      updatedAt: tx.updatedAt,
      tags: tx.tags,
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

  static Future<void> _sharePdf(pw.Document pdf, String baseName) async {
    final dir = await getTemporaryDirectory();
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final filePath = '${dir.path}/sgi_export_bulk_$timestamp.pdf';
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
      // This runs from a fire-and-forget button handler; a full temp disk or a
      // failed share must not escape as a global "unexpected error" dialog.
      AppLogger().error(
        'BulkPdfExporter: could not share $baseName',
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
}
