// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
@Timeout(Duration(minutes: 5))
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/interfaces/storage_service_interface.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/storage_config.dart';

import '../helpers/memory_secure_value_store.dart';

void main() {
  test(
    'a maximum-size attachment survives a portable backup round trip',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'sgi_attachment_backup_test_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final secureStore = MemorySecureValueStore();
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await engine.init(rootPath: '${tempDir.path}/local_store');
      final backupManager = BackupManager(
        engine,
        secureStore: secureStore,
        temporaryDirectoryProvider: () async => tempDir,
      );
      final path = '${StorageConfig.attachmentsDir}/largest.bin';
      final bytes = Uint8List(IStorageService.maxAttachmentBytes);

      await engine.writeBytes(path, bytes);
      final backupPath = await backupManager.createExportableBackup(
        passphrase: 'a boundary passphrase',
      );
      final preview = await backupManager.previewBackup(backupPath);
      expect(preview.requiresPassphrase, isTrue);
      expect(preview.countFor(StorageConfig.attachmentsDir), 1);
      await engine.deleteFile(path);
      await backupManager.restoreFromZip(
        backupPath,
        passphrase: 'a boundary passphrase',
      );

      expect(await engine.readBytes(path), hasLength(bytes.length));
    },
  );
}
