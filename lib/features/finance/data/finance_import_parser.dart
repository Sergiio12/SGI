// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart'
    show InputStreamBase, OutputStream, ZipDecoder;
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;

import '../../../models/finance_transaction.dart';

enum FinanceImportError {
  unsupportedFile,
  fileTooLarge,
  tooManyRows,
  invalidFormat,
}

class FinanceImportException implements Exception {
  const FinanceImportException(this.code);

  final FinanceImportError code;

  @override
  String toString() => 'FinanceImportException(${code.name})';
}

class FinanceImportRow {
  const FinanceImportRow({
    required this.date,
    required this.type,
    required this.amount,
    this.category = '',
    this.description = '',
    this.notes = '',
  });

  final DateTime date;
  final TransactionType type;

  /// Absolute amount; the transaction type carries the income/expense sign.
  final double amount;
  final String category;
  final String description;
  final String notes;
}

class FinanceImportPreview {
  const FinanceImportPreview({
    required this.rows,
    required this.skippedRows,
    required this.totalRows,
  });

  final List<FinanceImportRow> rows;
  final int skippedRows;
  final int totalRows;

  bool get hasRows => rows.isNotEmpty;
}

/// Reads the SGI export layout from CSV or XLSX files. CSV accepts comma,
/// semicolon or tab delimiters and ES/EN headers; XLSX reads the first sheet.
class FinanceImportParser {
  FinanceImportParser._();

  static const int maxFileBytes = 8 * 1024 * 1024;
  static const int maxRows = 5000;
  static const int maxXlsxExpandedBytes = 64 * 1024 * 1024;
  static const int maxXlsxEntries = 4096;
  static const int _maxCsvRawRows = maxRows + 64;

  static FinanceImportPreview parse({
    required String fileName,
    required List<int> bytes,
  }) {
    if (bytes.length > maxFileBytes) {
      throw const FinanceImportException(FinanceImportError.fileTooLarge);
    }
    final extension = p.extension(fileName).toLowerCase();
    final table = switch (extension) {
      '.csv' => _decodeCsv(bytes),
      '.xlsx' => _decodeXlsx(bytes),
      _ => throw const FinanceImportException(
        FinanceImportError.unsupportedFile,
      ),
    };
    return _parseTable(table);
  }

  static List<List<String>> _decodeCsv(List<int> bytes) {
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    String text;
    try {
      text = utf8.decode(data);
    } on FormatException {
      // Spreadsheet CSV exports on Spanish Windows often use Windows-1252.
      text = latin1.decode(data);
    }
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    return _parseCsvText(text, _detectDelimiter(text));
  }

  static String _detectDelimiter(String text) {
    var comma = 0;
    var semicolon = 0;
    var tab = 0;
    var inQuotes = false;
    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if (code == 0x22) {
        if (inQuotes && i + 1 < text.length && text.codeUnitAt(i + 1) == 0x22) {
          i++;
        } else {
          inQuotes = !inQuotes;
        }
        continue;
      }
      if (inQuotes) continue;
      if (code == 0x0A || code == 0x0D) {
        if (comma + semicolon + tab > 0) break;
        continue;
      }
      if (code == 0x2C) {
        comma++;
      } else if (code == 0x3B) {
        semicolon++;
      } else if (code == 0x09) {
        tab++;
      }
    }
    if (semicolon > comma && semicolon >= tab) return ';';
    if (tab > comma && tab > semicolon) return '\t';
    return ',';
  }

  static List<List<String>> _parseCsvText(String text, String delimiter) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(char);
        }
      } else if (char == '"' && field.isEmpty) {
        inQuotes = true;
      } else if (char == delimiter) {
        row.add(field.toString());
        field.clear();
      } else if (char == '\r' || char == '\n') {
        if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') {
          i++;
        }
        row.add(field.toString());
        field.clear();
        rows.add(row);
        if (rows.length > _maxCsvRawRows) {
          throw const FinanceImportException(FinanceImportError.tooManyRows);
        }
        row = <String>[];
      } else {
        field.write(char);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  static List<List<String>> _decodeXlsx(List<int> bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      if (archive.files.length > maxXlsxEntries) {
        throw const FinanceImportException(FinanceImportError.fileTooLarge);
      }
      var expandedBytes = 0;
      for (final entry in archive.files) {
        if (entry.isSymbolicLink) {
          throw const FinanceImportException(FinanceImportError.invalidFormat);
        }
        if (!entry.isFile) continue;
        if (entry.size < 0 ||
            entry.size > maxXlsxExpandedBytes - expandedBytes) {
          throw const FinanceImportException(FinanceImportError.fileTooLarge);
        }
        // Do not trust the uncompressed size declared in the ZIP header: a
        // forged header can claim a few bytes while the deflate stream expands
        // far beyond it. Inflate each entry into a capped sink and require the
        // real output to match the declared size before Excel decodes it.
        final output = _BoundedArchiveOutputStream(entry.size);
        try {
          entry.clear();
          entry.decompress(output);
        } on _ArchiveOutputLimitException {
          throw const FinanceImportException(FinanceImportError.fileTooLarge);
        } on FinanceImportException {
          rethrow;
        } catch (_) {
          throw const FinanceImportException(FinanceImportError.invalidFormat);
        }
        if (output.length != entry.size) {
          throw const FinanceImportException(FinanceImportError.invalidFormat);
        }
        expandedBytes += entry.size;
      }
      final excel = Excel.decodeBytes(bytes);
      for (final table in excel.tables.values) {
        if (table.rows.isEmpty) continue;
        return table.rows
            .map((row) => row.map(_xlsxCellText).toList())
            .toList();
      }
      return const [];
    } on FinanceImportException {
      rethrow;
    } catch (_) {
      throw const FinanceImportException(FinanceImportError.invalidFormat);
    }
  }

  static String _xlsxCellText(Data? cell) {
    final value = cell?.value;
    if (value == null) return '';
    if (value is DateCellValue) {
      return '${_pad4(value.year)}-${_pad2(value.month)}-${_pad2(value.day)}';
    }
    if (value is DateTimeCellValue) {
      final date = DateTime(
        value.year,
        value.month,
        value.day,
        value.hour,
        value.minute,
        value.second,
      );
      return '${_pad4(date.year)}-${_pad2(date.month)}-${_pad2(date.day)} '
          '${_pad2(date.hour)}:${_pad2(date.minute)}';
    }
    return value.toString().trim();
  }

  static FinanceImportPreview _parseTable(List<List<String>> rawRows) {
    final rows = rawRows
        .map((row) => row.map((cell) => cell.trim()).toList())
        .toList();
    final headerIndex = rows.indexWhere((row) => row.any((c) => c.isNotEmpty));
    if (headerIndex == -1) {
      throw const FinanceImportException(FinanceImportError.invalidFormat);
    }
    final columns = <String, int>{};
    final header = rows[headerIndex];
    for (var i = 0; i < header.length; i++) {
      final key = _headerKey(header[i]);
      if (key != null) columns.putIfAbsent(key, () => i);
    }
    if (!columns.containsKey('date') ||
        !columns.containsKey('type') ||
        !columns.containsKey('amount')) {
      throw const FinanceImportException(FinanceImportError.invalidFormat);
    }

    final dataRows = rows
        .skip(headerIndex + 1)
        .where((row) => row.any((cell) => cell.isNotEmpty))
        .toList();
    if (dataRows.length > maxRows) {
      throw const FinanceImportException(FinanceImportError.tooManyRows);
    }

    final parsed = <FinanceImportRow>[];
    var skipped = 0;
    for (final cells in dataRows) {
      String cell(String key) {
        final index = columns[key];
        if (index == null || index >= cells.length) return '';
        return cells[index];
      }

      final dateText = cell('date');
      final typeText = cell('type');
      final category = cell('category');
      // The XLSX export ends with totals rows that leave date, type and
      // category empty; they must not be reported as broken transactions.
      if (dateText.isEmpty && typeText.isEmpty && category.isEmpty) continue;
      final date = _parseDate(dateText);
      final type = _parseType(typeText);
      final amount = type == null ? null : _parseAmount(cell('amount'), type);
      if (date == null || type == null || amount == null) {
        skipped++;
        continue;
      }
      parsed.add(
        FinanceImportRow(
          date: date,
          type: type,
          amount: amount,
          category: category,
          description: cell('description'),
          notes: cell('notes'),
        ),
      );
    }
    return FinanceImportPreview(
      rows: List.unmodifiable(parsed),
      skippedRows: skipped,
      totalRows: parsed.length + skipped,
    );
  }

  static String? _headerKey(String raw) {
    return switch (_normalize(raw)) {
      'fecha' || 'date' => 'date',
      'tipo' || 'type' => 'type',
      'categoria' || 'category' => 'category',
      'descripcion' || 'description' || 'concepto' => 'description',
      'importe' || 'amount' || 'monto' || 'cantidad' => 'amount',
      'notas' || 'notes' || 'observaciones' => 'notes',
      _ => null,
    };
  }

  static TransactionType? _parseType(String raw) {
    return switch (_normalize(raw)) {
      'ingreso' || 'ingresos' || 'income' => TransactionType.income,
      'gasto' || 'gastos' || 'expense' || 'expenses' => TransactionType.expense,
      _ => null,
    };
  }

  static DateTime? _parseDate(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final iso = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?$',
    ).firstMatch(value);
    if (iso != null) {
      return _buildDateTime(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
        hour: iso.group(4) == null ? 0 : int.parse(iso.group(4)!),
        minute: iso.group(5) == null ? 0 : int.parse(iso.group(5)!),
        second: iso.group(6) == null ? 0 : int.parse(iso.group(6)!),
      );
    }
    final dayFirst = RegExp(
      r'^(\d{1,2})/(\d{1,2})/(\d{4})(?:[ T](\d{1,2}):(\d{2}))?$',
    ).firstMatch(value);
    if (dayFirst != null) {
      return _buildDateTime(
        int.parse(dayFirst.group(3)!),
        int.parse(dayFirst.group(2)!),
        int.parse(dayFirst.group(1)!),
        hour: dayFirst.group(4) == null ? 0 : int.parse(dayFirst.group(4)!),
        minute: dayFirst.group(5) == null ? 0 : int.parse(dayFirst.group(5)!),
      );
    }
    final yearFirst = RegExp(r'^(\d{4})/(\d{1,2})/(\d{1,2})$')
        .firstMatch(value);
    if (yearFirst != null) {
      return _buildDateTime(
        int.parse(yearFirst.group(1)!),
        int.parse(yearFirst.group(2)!),
        int.parse(yearFirst.group(3)!),
      );
    }
    return null;
  }

  static DateTime? _buildDateTime(
    int year,
    int month,
    int day, {
    int hour = 0,
    int minute = 0,
    int second = 0,
  }) {
    if (month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31 ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        second < 0 ||
        second > 59 ||
        year < 1) {
      return null;
    }
    final date = DateTime(year, month, day, hour, minute, second);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  static double? _parseAmount(String raw, TransactionType type) {
    var text = raw.trim();
    if (text.isEmpty) return null;
    var negative = false;
    if (text.startsWith('(') && text.endsWith(')')) {
      negative = true;
      text = text.substring(1, text.length - 1).trim();
    }
    text = text.replaceAll(RegExp(r'[€$£\s\u00A0]'), '');
    if (text.startsWith('+') || text.startsWith('-')) {
      if (text.startsWith('-')) negative = true;
      text = text.substring(1);
    }
    if (text.isEmpty || !RegExp(r'^[0-9.,]+$').hasMatch(text)) return null;
    if (negative && type == TransactionType.income) return null;

    final lastDot = text.lastIndexOf('.');
    final lastComma = text.lastIndexOf(',');
    String normalized;
    if (lastDot >= 0 && lastComma >= 0) {
      final decimal = lastDot > lastComma ? '.' : ',';
      final thousands = decimal == '.' ? ',' : '.';
      if (decimal.allMatches(text).length != 1) return null;
      final pieces = text.split(decimal);
      if (pieces.length != 2 || pieces[0].isEmpty || pieces[1].isEmpty) {
        return null;
      }
      final integerPart = pieces[0];
      if (integerPart.contains(thousands)) {
        final groups = integerPart.split(thousands);
        if (groups.first.isEmpty ||
            groups.first.length > 3 ||
            groups.skip(1).any((group) => group.length != 3)) {
          return null;
        }
      }
      normalized = '${integerPart.replaceAll(thousands, '')}.${pieces[1]}';
    } else if (lastDot >= 0 || lastComma >= 0) {
      final separator = lastDot >= 0 ? '.' : ',';
      final parts = text.split(separator);
      if (parts.length > 2) {
        if (parts.first.isEmpty ||
            parts.first.length > 3 ||
            parts.skip(1).any((part) => part.length != 3)) {
          return null;
        }
        normalized = parts.join();
      } else {
        if (parts[0].isEmpty || parts[1].isEmpty) return null;
        final fraction = parts[1];
        final looksLikeThousands =
            fraction.length == 3 &&
            parts[0].isNotEmpty &&
            !parts[0].startsWith('0');
        normalized = looksLikeThousands
            ? parts.join()
            : '${parts[0]}.$fraction';
      }
    } else {
      normalized = text;
    }
    if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(normalized)) return null;
    final value = double.tryParse(normalized);
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  static String _normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('ä', 'a')
        .replaceAll('â', 'a')
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ë', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ì', 'i')
        .replaceAll('ï', 'i')
        .replaceAll('î', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ò', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ù', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('û', 'u')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _pad2(int value) => value.toString().padLeft(2, '0');

  static String _pad4(int value) => value.toString().padLeft(4, '0');
}

/// An [OutputStream] that refuses to buffer more than its declared entry size.
///
/// Extends the concrete stream because the archive inflater needs the LZ77
/// back-reference subset exposed by [OutputStream].
class _BoundedArchiveOutputStream extends OutputStream {
  _BoundedArchiveOutputStream(this._maximumBytes);

  final int _maximumBytes;

  @override
  void writeByte(int value) {
    _ensureCapacity(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, [int? len]) {
    final count = len ?? bytes.length;
    if (count < 0 || count > bytes.length) {
      throw const FinanceImportException(FinanceImportError.invalidFormat);
    }
    _ensureCapacity(count);
    super.writeBytes(bytes, count);
  }

  @override
  void writeInputStream(InputStreamBase stream) {
    _ensureCapacity(stream.length);
    super.writeInputStream(stream);
  }

  void _ensureCapacity(int nextBytes) {
    if (nextBytes < 0 || length > _maximumBytes - nextBytes) {
      throw _ArchiveOutputLimitException();
    }
  }
}

class _ArchiveOutputLimitException implements Exception {}
