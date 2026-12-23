// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/storage_config.dart';
import 'package:second_brain/widgets/backup_restore_picker.dart';

Widget _appWithButton(Future<void> Function(BuildContext context) onPressed) {
  return MaterialApp(
    locale: const Locale('es'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => onPressed(context),
          child: const Text('open'),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('offers an internal backup by date and size', (tester) async {
    const backupPath = '/backups/backup_2026-10-25.zip';
    final backups = [
      InternalBackup(
        path: backupPath,
        modifiedAt: DateTime(2026, 10, 25, 8, 30),
        sizeBytes: 2048,
      ),
    ];
    BackupRestoreSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selection = await showBackupRestorePicker(
                  context,
                  internalBackups: backups,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('25/10/2026 08:30'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.text('backup_2026-10-25.zip'), findsNothing);

    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '¿Restaurar la copia del 25/10/2026 08:30 (2.0 KB)? '
        'Se sustituirán los datos actuales.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();
    expect(selection, isNull);
    expect(find.text('25/10/2026 08:30'), findsOneWidget);

    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();

    expect(selection?.isExternal, isFalse);
    expect(selection?.path, backupPath);
  });

  testWidgets('shows what the selected internal backup contains', (
    tester,
  ) async {
    const backupPath = '/backups/backup_2026-10-25.zip';
    final backups = [
      InternalBackup(
        path: backupPath,
        modifiedAt: DateTime(2026, 10, 25, 8, 30),
        sizeBytes: 2048,
      ),
    ];
    String? previewedPath;
    BackupRestoreSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selection = await showBackupRestorePicker(
                  context,
                  internalBackups: backups,
                  loadPreview: (path) async {
                    previewedPath = path;
                    return BackupPreview({
                      StorageConfig.documentsDir: 7,
                      StorageConfig.attachmentsDir: 2,
                      StorageConfig.metadataDir: 1,
                      StorageConfig.trashDir: 0,
                    });
                  },
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();

    expect(previewedPath, backupPath);
    expect(
      find.text('Documentos: 7 · Adjuntos: 2 · Metadatos: 1 · Papelera: 0'),
      findsOneWidget,
    );

    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();
    expect(selection?.path, backupPath);
  });

  testWidgets('confirms restore even when the preview cannot be read', (
    tester,
  ) async {
    const backupPath = '/backups/backup_2026-10-25.zip';
    BackupRestoreSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selection = await showBackupRestorePicker(
                  context,
                  internalBackups: [
                    InternalBackup(
                      path: backupPath,
                      modifiedAt: DateTime(2026, 10, 25, 8, 30),
                      sizeBytes: 2048,
                    ),
                  ],
                  loadPreview: (_) async =>
                      throw const FormatException('broken archive'),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No se pudo leer el contenido de la copia. '
        'La restauración lo verificará antes de sustituir datos.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();
    expect(selection?.path, backupPath);
  });

  testWidgets('waits for the preview before enabling restore', (tester) async {
    final preview = Completer<BackupPreview>();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBackupRestorePicker(
                context,
                internalBackups: [
                  InternalBackup(
                    path: '/backups/backup_2026-10-25.zip',
                    modifiedAt: DateTime(2026, 10, 25, 8, 30),
                    sizeBytes: 2048,
                  ),
                ],
                loadPreview: (_) => preview.future,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pump();

    expect(find.text('Leyendo la copia…'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Restaurar'))
          .onPressed,
      isNull,
    );

    preview.complete(BackupPreview({}));
    await tester.pumpAndSettle();

    expect(
      find.text('Documentos: 0 · Adjuntos: 0 · Metadatos: 0 · Papelera: 0'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Restaurar'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('confirms a portable backup file and its contents', (
    tester,
  ) async {
    bool? confirmed;
    await tester.pumpWidget(
      _appWithButton((context) async {
        confirmed = await showBackupFileRestoreConfirmation(
          context,
          fileName: 'sgi_backup_2026-10-25.zip',
          sizeBytes: 2048,
          preview: BackupPreview({
            StorageConfig.documentsDir: 7,
            StorageConfig.attachmentsDir: 2,
            StorageConfig.metadataDir: 1,
            StorageConfig.trashDir: 0,
          }),
        );
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('sgi_backup_2026-10-25.zip'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(
      find.text('Documentos: 7 · Adjuntos: 2 · Metadatos: 1 · Papelera: 0'),
      findsOneWidget,
    );

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });

  testWidgets('keeps a portable restore available without a preview', (
    tester,
  ) async {
    bool? confirmed;
    await tester.pumpWidget(
      _appWithButton((context) async {
        confirmed = await showBackupFileRestoreConfirmation(
          context,
          fileName: 'antigua.zip',
          sizeBytes: 10,
          preview: null,
        );
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No se pudo leer el contenido de la copia. '
        'La restauración lo verificará antes de sustituir datos.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });
}
