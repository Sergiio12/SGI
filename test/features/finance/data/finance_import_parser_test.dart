// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:second_brain/features/finance/data/finance_import_parser.dart';
import 'package:second_brain/models/finance_transaction.dart';
import 'package:second_brain/utils/finance_exporter.dart';

Matcher throwsImportError(FinanceImportError code) => throwsA(
  isA<FinanceImportException>().having((error) => error.code, 'code', code),
);

int _u32(List<int> bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);

/// Rewrites the first central-directory entry's declared uncompressed size
/// while leaving its compressed data unchanged (a forged ZIP header).
List<int> _withCentralUncompressedSize(List<int> zip, int newSize) {
  final out = List<int>.from(zip);
  var eocd = -1;
  for (var i = out.length - 22; i >= 0; i--) {
    if (_u32(out, i) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  expect(eocd, greaterThanOrEqualTo(0));
  final cursor = _u32(out, eocd + 16);
  expect(_u32(out, cursor), 0x02014b50);
  out[cursor + 24] = newSize & 0xff;
  out[cursor + 25] = (newSize >> 8) & 0xff;
  out[cursor + 26] = (newSize >> 16) & 0xff;
  out[cursor + 27] = (newSize >> 24) & 0xff;
  return out;
}

void main() {
  test('parses semicolon CSV with BOM, quotes, decimal commas and skips invalid rows', () {
    final csv =
        '\uFEFFFecha;Tipo;Categoría;Descripción;Importe;Notas\r\n'
        '2026-10-01 08:30;Ingresos;Salario;Nómina;2.500,50;Pago mensual\r\n'
        '02/10/2026;Gastos;Comida;"Supermercado; semanal";-45,25;"Compra ""grande"""\r\n'
        ';Gastos;Comida;Sin fecha;10,00;\r\n'
        '31/02/2026;Gastos;Comida;Fecha imposible;5,00;\r\n'
        ';;;;;;\r\n';

    final preview = FinanceImportParser.parse(
      fileName: 'movimientos.csv',
      bytes: utf8.encode(csv),
    );

    expect(preview.rows, hasLength(2));
    expect(preview.skippedRows, 2);
    expect(preview.totalRows, 4);

    final income = preview.rows[0];
    expect(income.type, TransactionType.income);
    expect(income.date, DateTime(2026, 10, 1, 8, 30));
    expect(income.category, 'Salario');
    expect(income.description, 'Nómina');
    expect(income.amount, 2500.50);
    expect(income.notes, 'Pago mensual');

    final expense = preview.rows[1];
    expect(expense.type, TransactionType.expense);
    expect(expense.date, DateTime(2026, 10, 2));
    expect(expense.category, 'Comida');
    expect(expense.description, 'Supermercado; semanal');
    expect(expense.amount, 45.25);
    expect(expense.notes, 'Compra "grande"');
  });

  test(
    'round-trips the SGI XLSX export and ignores its totals footer',
    () async {
      await initializeDateFormatting();
      final previousLocale = Intl.defaultLocale;
      Intl.defaultLocale = 'es';
      addTearDown(() => Intl.defaultLocale = previousLocale);
      const labels = FinanceExportLabels(
        sheetName: 'Finanzas',
        date: 'Fecha',
        type: 'Tipo',
        income: 'Ingresos',
        expense: 'Gastos',
        category: 'Categoría',
        description: 'Descripción',
        amount: 'Monto',
        notes: 'Notas',
      );
      final transactions = [
        FinanceTransaction(
          id: 'income',
          amount: 2000,
          type: TransactionType.income,
          category: 'Salario',
          description: 'Nómina',
          date: DateTime(2026, 10, 1, 9, 15),
          notes: 'Pago',
          createdAt: DateTime(2026, 10, 1),
          updatedAt: DateTime(2026, 10, 1),
        ),
        FinanceTransaction(
          id: 'expense',
          amount: 750.50,
          type: TransactionType.expense,
          category: 'Vivienda',
          description: 'Alquiler',
          date: DateTime(2026, 10, 2),
          createdAt: DateTime(2026, 10, 2),
          updatedAt: DateTime(2026, 10, 2),
        ),
      ];
      final bytes = FinanceExporter.buildTransactionsWorkbook(
        transactions: transactions,
        currencySymbol: '€',
        labels: labels,
      );
      expect(bytes, isNotNull);

      final preview = FinanceImportParser.parse(
        fileName: 'finanzas.xlsx',
        bytes: bytes!,
      );

      expect(preview.rows, hasLength(2));
      expect(preview.skippedRows, 0);
      expect(preview.rows[0].type, TransactionType.income);
      expect(preview.rows[0].date, DateTime(2026, 10, 1, 9, 15));
      expect(preview.rows[0].amount, 2000);
      expect(preview.rows[0].category, 'Salario');
      expect(preview.rows[0].description, 'Nómina');
      expect(preview.rows[0].notes, 'Pago');
      expect(preview.rows[1].type, TransactionType.expense);
      expect(preview.rows[1].date, DateTime(2026, 10, 2));
      expect(preview.rows[1].amount, 750.50);
      expect(preview.rows[1].category, 'Vivienda');
      expect(preview.rows[1].description, 'Alquiler');
    },
  );

  test(
    'accepts English headers, optional columns and thousands separators',
    () {
      final preview = FinanceImportParser.parse(
        fileName: 'transactions.csv',
        bytes: utf8.encode(
          'Date,Type,Amount\n'
          '2026-01-15,income,1000.00\n'
          '16/01/2026,expense,"(12,50)"\n'
          '17/01/2026,expense,1.234\n'
          '18/01/2026,expense,0\n',
        ),
      );

      expect(preview.rows, hasLength(3));
      expect(preview.skippedRows, 1);
      expect(preview.rows.map((row) => row.amount), [1000.0, 12.5, 1234.0]);
      expect(preview.rows[0].category, isEmpty);
      expect(preview.rows[0].description, isEmpty);
      expect(preview.rows[1].type, TransactionType.expense);
    },
  );

  test(
    'rejects malformed amounts and negative income instead of rewriting them',
    () {
      final preview = FinanceImportParser.parse(
        fileName: 'amounts.csv',
        bytes: utf8.encode(
          'Date,Type,Amount\n'
          '2026-01-15,expense,1.2.3\n'
          '2026-01-16,expense,12abc34\n'
          '2026-01-17,income,-100\n'
          '2026-01-18,expense,"12,50"\n',
        ),
      );
      expect(preview.rows, hasLength(1));
      expect(preview.rows.single.date, DateTime(2026, 1, 18));
      expect(preview.rows.single.amount, 12.5);
      expect(preview.skippedRows, 3);
    },
  );

  test('rejects an XLSX whose uncompressed contents exceed the limit', () {
    final big = List<int>.filled(
      FinanceImportParser.maxXlsxExpandedBytes + 1,
      0,
    );
    final archive = Archive()
      ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', big.length, big));
    final zip = ZipEncoder().encode(archive)!;
    expect(
      () => FinanceImportParser.parse(fileName: 'bomb.xlsx', bytes: zip),
      throwsImportError(FinanceImportError.fileTooLarge),
    );
  });

  test('rejects an XLSX whose ZIP header lies about its expanded size', () {
    final content = List<int>.filled(4096, 65);
    final archive = Archive()
      ..addFile(
        ArchiveFile.noCompress(
          'xl/worksheets/sheet1.xml',
          content.length,
          Uint8List.fromList(content),
        ),
      );
    final forged = _withCentralUncompressedSize(
      ZipEncoder().encode(archive)!,
      1,
    );
    expect(
      () => FinanceImportParser.parse(fileName: 'forged.xlsx', bytes: forged),
      throwsImportError(FinanceImportError.fileTooLarge),
    );
  });

  test('falls back to Latin-1 for legacy CSV exports', () {
    final preview = FinanceImportParser.parse(
      fileName: 'legacy.csv',
      bytes: latin1.encode(
        'Fecha;Tipo;Descripción;Importe\n'
        '2026-01-01;Gastos;Café;3,50\n',
      ),
    );

    expect(preview.rows, hasLength(1));
    expect(preview.rows.single.description, 'Café');
    expect(preview.rows.single.amount, 3.5);
  });

  test('rejects unsupported, malformed and oversized inputs with typed errors', () {
    expect(
      () => FinanceImportParser.parse(
        fileName: 'notas.txt',
        bytes: utf8.encode('hola'),
      ),
      throwsImportError(FinanceImportError.unsupportedFile),
    );
    expect(
      () => FinanceImportParser.parse(
        fileName: 'roto.csv',
        bytes: utf8.encode('Fecha,Tipo\n2026-01-01,Gastos\n'),
      ),
      throwsImportError(FinanceImportError.invalidFormat),
    );
    expect(
      () => FinanceImportParser.parse(
        fileName: 'muchas.csv',
        bytes: utf8.encode(
          'Fecha,Tipo,Importe\n'
          '${List.generate(FinanceImportParser.maxRows + 1, (i) => '2026-01-01,Gastos,1.00').join('\n')}',
        ),
      ),
      throwsImportError(FinanceImportError.tooManyRows),
    );
    expect(
      () => FinanceImportParser.parse(
        fileName: 'grande.csv',
        bytes: List<int>.filled(FinanceImportParser.maxFileBytes + 1, 0),
      ),
      throwsImportError(FinanceImportError.fileTooLarge),
    );
  });
}
