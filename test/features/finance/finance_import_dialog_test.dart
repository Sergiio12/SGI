// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/features/finance/presentation/shared/finance_import_dialog.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/providers/finance_provider.dart';
import 'package:share_plus/share_plus.dart' show XFile;

import '../../helpers/mock_storage_service.dart';

final class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile(this.name, this.bytes);

  @override
  final String name;
  final Uint8List bytes;

  @override
  Uri get uri => Uri(scheme: 'file', path: name);

  @override
  XFile get xFile => XFile.fromData(bytes, name: name);

  @override
  int? lengthSync() => bytes.length;

  @override
  Future<int?> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

final class _FakeFilePicker extends FilePickerPlatform {
  _FakeFilePicker(this.file);

  final PlatformFile? file;
  FileType? requestedType;
  List<String>? requestedExtensions;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    requestedType = type;
    requestedExtensions = allowedExtensions;
    return file;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('picked CSV shows the confirmation counts and imports on accept', (
    tester,
  ) async {
    final previousPicker = FilePickerPlatform.instance;
    final bytes = Uint8List.fromList(
      utf8.encode(
        'Fecha;Tipo;Categoría;Importe\n'
        '2026-10-01;Ingresos;Salario;2000\n'
        '2026-10-02;Gastos;Comida;12,50\n'
        'roto;Gastos;Comida;1\n',
      ),
    );
    final picker = _FakeFilePicker(
      _FakePlatformFile('movimientos.csv', bytes),
    );
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = previousPicker);

    final storage = MockStorageService();
    final provider = FinanceProvider(storage: storage);
    await provider.loadTransactions();
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        theme: BrainTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () =>
                    unawaited(importFinanceTransactions(context, provider)),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    expect(picker.requestedType, FileType.custom);
    expect(picker.requestedExtensions, ['csv', 'xlsx']);
    expect(find.text('¿Importar movimientos?'), findsOneWidget);
    expect(find.text('Movimientos válidos: 2'), findsOneWidget);
    expect(find.text('Filas omitidas: 1'), findsOneWidget);

    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();

    expect(find.text('¿Importar movimientos?'), findsNothing);
    expect(provider.transactions, hasLength(2));
    expect(storage.savedFinanceTransactions, hasLength(2));
  });
}
