// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/utils/temporary_file_cleanup.dart';

void main() {
  test('removes stale exports and every decrypted preview file', () async {
    final tempRoot = await Directory.systemTemp.createTemp('sgi_temp_cleanup_');
    addTearDown(() async {
      if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
    });
    final now = DateTime.now();
    final staleTime = now.subtract(const Duration(days: 2));
    final freshTime = now.subtract(const Duration(hours: 1));

    Future<File> makeFile(String path, DateTime modified) async {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(<int>[1, 2, 3]);
      await file.setLastModified(modified);
      return file;
    }

    final staleExport = await makeFile(
      '${tempRoot.path}/sgi_export_diary_1.pdf',
      staleTime,
    );
    final staleBackup = await makeFile(
      '${tempRoot.path}/sgi_backup_1.zip',
      staleTime,
    );
    final staleInternalBackup = await makeFile(
      '${tempRoot.path}/sgi_internal_backup_1.zip',
      staleTime,
    );
    final staleRestoreArchive = await makeFile(
      '${tempRoot.path}/sgi_restore_archive_1.zip',
      staleTime,
    );
    final staleReadableExport = await makeFile(
      '${tempRoot.path}/sgi_export_readable_1.zip',
      staleTime,
    );
    final freshExport = await makeFile(
      '${tempRoot.path}/sgi_export_finance_2.xlsx',
      freshTime,
    );
    final unrelatedFile = await makeFile(
      '${tempRoot.path}/budget.xlsx',
      staleTime,
    );
    final stalePreview = await makeFile(
      '${tempRoot.path}/sgi_decrypted_previews/stale.bin',
      staleTime,
    );
    final freshPreview = await makeFile(
      '${tempRoot.path}/sgi_decrypted_previews/fresh.bin',
      freshTime,
    );

    final removed = await cleanupAbandonedTemporaryExports(
      temporaryDirectoryProvider: () async => tempRoot,
      now: now,
    );

    expect(removed, 7);
    expect(await staleExport.exists(), isFalse);
    expect(await staleBackup.exists(), isFalse);
    expect(await staleInternalBackup.exists(), isFalse);
    expect(await staleRestoreArchive.exists(), isFalse);
    expect(await staleReadableExport.exists(), isFalse);
    expect(await stalePreview.exists(), isFalse);
    expect(await freshExport.exists(), isTrue);
    expect(await unrelatedFile.exists(), isTrue);
    expect(await freshPreview.exists(), isFalse);
  });

  test('removes abandoned backup staging directories', () async {
    final tempRoot = await Directory.systemTemp.createTemp('sgi_temp_staging_');
    addTearDown(() async {
      if (await tempRoot.exists()) await tempRoot.delete(recursive: true);
    });

    final backupStaging = Directory('${tempRoot.path}/sgi_backup_staging_1');
    final exportStaging = Directory('${tempRoot.path}/sgi_export_staging_2');
    final readableStaging = Directory(
      '${tempRoot.path}/sgi_export_staging_readable_3',
    );
    final unrelated = Directory('${tempRoot.path}/other_staging');
    await backupStaging.create(recursive: true);
    await exportStaging.create(recursive: true);
    await readableStaging.create(recursive: true);
    await unrelated.create(recursive: true);
    await File(
      '${backupStaging.path}/documents/doc.json',
    ).create(recursive: true);

    final removed = await cleanupAbandonedTemporaryExports(
      temporaryDirectoryProvider: () async => tempRoot,
      now: DateTime.now().add(const Duration(minutes: 1)),
      minimumAge: Duration.zero,
    );

    expect(removed, 3);
    expect(await backupStaging.exists(), isFalse);
    expect(await exportStaging.exists(), isFalse);
    expect(await readableStaging.exists(), isFalse);
    expect(await unrelated.exists(), isTrue);
  });
}
