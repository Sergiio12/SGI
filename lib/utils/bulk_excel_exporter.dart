// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/goal.dart';
import '../models/note.dart';
import '../models/project.dart';
import '../models/task.dart';
import 'format_prefs.dart';
import 'localization.dart';
import 'logging.dart';
import 'notification_service_v2.dart';
import 'status_helpers.dart';
import 'temporary_file_cleanup.dart';

/// Small, consistent XLSX companion to [BulkPdfExporter].
///
/// Every collection uses the same readable report shell: title, generation
/// date, a styled header row, striped rows and sensible column widths.
class BulkExcelExporter {
  BulkExcelExporter._();

  static const String _accentHex = '#1F2937';
  static const String _accentLightHex = '#F3F4F6';
  static const String _mutedHex = '#6B7280';

  static Future<void> shareTasksExcel(List<Task> tasks) async {
    if (tasks.isEmpty) return;
    final l10n = currentLocalizations();
    final rows = <List<CellValue?>>[
      for (final task in tasks)
        [
          TextCellValue(task.title),
          TextCellValue(task.status.labelOf(l10n)),
          TextCellValue(task.priority.labelOf(l10n)),
          TextCellValue(
            task.dueDate == null ? '' : FormatPrefs.formatDate(task.dueDate!),
          ),
          TextCellValue(task.tags.join(', ')),
          TextCellValue(FormatPrefs.formatDateTime(task.updatedAt)),
        ],
    ];
    await _export(
      title: l10n.tasks,
      sheetName: l10n.tasks,
      headers: [
        l10n.titleField,
        l10n.status,
        l10n.sortPriority,
        l10n.sortDueDate,
        l10n.tags,
        l10n.itemUpdated,
      ],
      rows: rows,
    );
  }

  static Future<void> shareGoalsExcel(List<Goal> goals) async {
    if (goals.isEmpty) return;
    final l10n = currentLocalizations();
    final rows = <List<CellValue?>>[
      for (final goal in goals)
        [
          TextCellValue(goal.title),
          TextCellValue(goal.horizon.labelOf(l10n)),
          TextCellValue('${(goal.progress * 100).round()}%'),
          TextCellValue(FormatPrefs.formatNumber(goal.currentValue)),
          TextCellValue(FormatPrefs.formatNumber(goal.targetValue)),
          TextCellValue(goal.metricLabel),
          TextCellValue(goal.tags.join(', ')),
        ],
    ];
    await _export(
      title: l10n.goals,
      sheetName: l10n.goals,
      headers: [
        l10n.titleField,
        l10n.horizon,
        l10n.progress,
        l10n.goalCurrent,
        l10n.goalTarget,
        l10n.metric,
        l10n.tags,
      ],
      rows: rows,
    );
  }

  static Future<void> shareNotesExcel(List<Note> notes) async {
    if (notes.isEmpty) return;
    final l10n = currentLocalizations();
    final rows = <List<CellValue?>>[
      for (final note in notes)
        [
          TextCellValue(note.title),
          TextCellValue(note.notebook),
          TextCellValue(note.isPinned ? l10n.yes : l10n.no),
          TextCellValue(note.tags.join(', ')),
          TextCellValue(FormatPrefs.formatDateTime(note.updatedAt)),
        ],
    ];
    await _export(
      title: l10n.notes,
      sheetName: l10n.notes,
      headers: [
        l10n.titleField,
        l10n.notebook,
        l10n.fieldPinned,
        l10n.tags,
        l10n.itemUpdated,
      ],
      rows: rows,
    );
  }

  static Future<void> shareProjectsExcel(
    List<Project> projects, {
    Map<String, String>? tagNames,
  }) async {
    if (projects.isEmpty) return;
    final l10n = currentLocalizations();
    final rows = <List<CellValue?>>[
      for (final project in projects)
        [
          TextCellValue(project.title),
          TextCellValue(_projectStatus(project, l10n)),
          TextCellValue(project.priority.labelOf(l10n)),
          TextCellValue(FormatPrefs.formatDate(project.startDate)),
          TextCellValue(
            project.deadline == null
                ? ''
                : FormatPrefs.formatDate(project.deadline!),
          ),
          TextCellValue(
            project.tags.map((id) => tagNames?[id] ?? id).join(', '),
          ),
          TextCellValue(FormatPrefs.formatDateTime(project.updatedAt)),
        ],
    ];
    await _export(
      title: l10n.projects,
      sheetName: l10n.projects,
      headers: [
        l10n.titleField,
        l10n.status,
        l10n.sortPriority,
        l10n.startDate,
        l10n.projectTargetDate,
        l10n.tags,
        l10n.itemUpdated,
      ],
      rows: rows,
    );
  }

  static Future<void> _export({
    required String title,
    required String sheetName,
    required List<String> headers,
    required List<List<CellValue?>> rows,
  }) async {
    try {
      final bytes = _buildWorkbook(
        title: title,
        sheetName: sheetName,
        headers: headers,
        rows: rows,
      );
      final dir = await getTemporaryDirectory();
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final filePath =
          '${dir.path}/sgi_export_${_slug(sheetName)}_$timestamp.xlsx';
      final file = File(filePath);
      try {
        await file.writeAsBytes(bytes);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(filePath)], subject: title, text: title),
        );
      } finally {
        scheduleTemporaryPlaintextDeletion(file);
      }
    } catch (error, stack) {
      AppLogger().error(
        'BulkExcelExporter: could not export $sheetName',
        error: error,
        stack: stack,
        category: LogCategory.storage,
        zone: LogZone.general,
      );
      showErrorDialog(currentLocalizations().errorOccurred);
    }
  }

  static List<int> _buildWorkbook({
    required String title,
    required String sheetName,
    required List<String> headers,
    required List<List<CellValue?>> rows,
  }) {
    final l10n = currentLocalizations();
    final excel = Excel.createExcel();
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];
    final accent = ExcelColor.fromHexString(_accentHex);
    final muted = ExcelColor.fromHexString(_mutedHex);
    final light = ExcelColor.fromHexString(_accentLightHex);
    final lastColumn = headers.length - 1;

    excel.appendRow(sheetName, [TextCellValue(title)]);
    excel.appendRow(sheetName, [
      TextCellValue(
        l10n.pdfReportGeneratedOn(FormatPrefs.formatDateTime(DateTime.now())),
      ),
    ]);
    excel.appendRow(sheetName, [null]);
    excel.appendRow(sheetName, [
      for (final header in headers) TextCellValue(header),
    ]);
    for (final row in rows) {
      excel.appendRow(sheetName, row);
    }

    sheet.cell(CellIndex.indexByString('A1')).cellStyle = CellStyle(
      fontSize: 18,
      bold: true,
      fontColorHex: accent,
    );
    sheet.cell(CellIndex.indexByString('A2')).cellStyle = CellStyle(
      fontSize: 10,
      fontColorHex: muted,
    );
    for (var column = 0; column <= lastColumn; column++) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 3))
          .cellStyle = CellStyle(
        bold: true,
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
        backgroundColorHex: accent,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );
    }
    for (var rowIndex = 4; rowIndex < rows.length + 4; rowIndex++) {
      if (rowIndex.isOdd) {
        for (var column = 0; column <= lastColumn; column++) {
          sheet
              .cell(
                CellIndex.indexByColumnRow(
                  columnIndex: column,
                  rowIndex: rowIndex,
                ),
              )
              .cellStyle = CellStyle(
            backgroundColorHex: light,
          );
        }
      }
    }
    for (var column = 0; column <= lastColumn; column++) {
      var width = headers[column].length + 4;
      for (final row in rows) {
        final value = row[column];
        if (value is TextCellValue) {
          final length = value.value.text?.length ?? 0;
          if (length + 2 > width) width = length + 2;
        }
      }
      sheet.setColumnWidth(column, width.clamp(12, 44).toDouble());
    }
    sheet.setRowHeight(0, 28);
    sheet.setRowHeight(3, 22);
    excel.merge(
      sheetName,
      CellIndex.indexByString('A1'),
      CellIndex.indexByColumnRow(columnIndex: lastColumn, rowIndex: 0),
    );
    excel.merge(
      sheetName,
      CellIndex.indexByString('A2'),
      CellIndex.indexByColumnRow(columnIndex: lastColumn, rowIndex: 1),
    );
    return excel.encode()!;
  }

  static String _projectStatus(Project project, AppLocalizations l10n) =>
      project.status.labelOf(l10n);

  static String _slug(String value) {
    final slug = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty ? 'export' : slug;
  }
}
