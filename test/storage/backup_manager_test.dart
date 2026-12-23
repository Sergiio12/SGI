// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/security/secure_value_store.dart';
import 'package:second_brain/services/storage/backup/backup_manager.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/storage_config.dart';

import '../helpers/memory_secure_value_store.dart';

void main() {
  late Directory tempDir;
  late MemorySecureValueStore secureStore;
  late StorageEngine engine;
  late BackupManager backupManager;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_backup_test_');
    secureStore = MemorySecureValueStore();
    engine = StorageEngine(cipher: SecureDataCipher(secureStore: secureStore));
    await engine.init(rootPath: '${tempDir.path}/local_store');
    backupManager = BackupManager(
      engine,
      secureStore: secureStore,
      temporaryDirectoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('the restore journal is encrypted at rest', () async {
    await engine.beginRestoreTransaction();
    final journal = File(
      '${tempDir.path}/local_store/${StorageConfig.tempDir}/'
      'restore_transaction.json',
    );
    final bytes = await journal.readAsBytes();
    expect(
      SecureDataCipher(secureStore: secureStore).encryptedFormatVersion(bytes),
      3,
    );
    expect(
      utf8.decode(bytes, allowMalformed: true),
      isNot(contains('staging')),
    );
    await engine.abortRestoreTransaction();
  });

  test(
    'portable backup creation enforces the Unicode character minimum',
    () async {
      final sixEmoji = List.filled(6, '😀').join();

      await expectLater(
        backupManager.createExportableBackup(passphrase: sixEmoji),
        throwsArgumentError,
      );
    },
  );

  test('backup continues when the PIN verifier cannot be read', () async {
    await engine.writeString(
      '${StorageConfig.documentsDir}/data.json',
      'backup payload',
    );
    final brokenSecureStore = _FailingReadSecureStore();
    final manager = BackupManager(
      engine,
      secureStore: brokenSecureStore,
      temporaryDirectoryProvider: () async => tempDir,
    );

    final internalPath = await manager.createInternalBackup(force: true);
    expect(await File(internalPath).exists(), isTrue);

    final portablePath = await manager.createExportableBackup(
      passphrase: 'valid recovery phrase',
    );
    expect(await File(portablePath).exists(), isTrue);
  });

  test('portable backup restores encrypted data and the PIN verifier', () async {
    const passphrase = 'correct horse battery staple';
    const oldValue = 'private backup payload';
    const oldPinHash = 'pbkdf2-sha256\$120000\$salt\$digest';
    await engine.writeString(
      '${StorageConfig.documentsDir}/profile.json',
      jsonEncode({'value': oldValue}),
    );
    await engine.writeString(
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
      jsonEncode({'pin_lock_enabled': true}),
    );
    await secureStore.write('sgi.app-lock.pin-hash.v1', oldPinHash);

    final backupPath = await backupManager.createExportableBackup(
      passphrase: passphrase,
    );
    final zipBytes = await File(backupPath).readAsBytes();
    expect(engine.isEncryptedPayload(zipBytes), isFalse);
    expect(
      utf8.decode(zipBytes, allowMalformed: true),
      isNot(contains(oldValue)),
    );

    await engine.writeString(
      '${StorageConfig.documentsDir}/profile.json',
      jsonEncode({'value': 'new value'}),
    );
    await secureStore.write('sgi.app-lock.pin-hash.v1', 'new verifier');

    await backupManager.restoreFromZip(backupPath, passphrase: passphrase);

    expect(
      jsonDecode(
        (await engine.readString(
          '${StorageConfig.documentsDir}/profile.json',
        ))!,
      ),
      {'value': oldValue},
    );
    expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), oldPinHash);
    expect(
      engine.isEncryptedPayload(
        await File(
          '${tempDir.path}/local_store/${StorageConfig.documentsDir}/profile.json',
        ).readAsBytes(),
      ),
      isTrue,
    );
  });

  test(
    'legacy encrypted v1 portable backups restore without an inventory',
    () async {
      const passphrase = 'legacy portable recovery phrase';
      const relativePath = '${StorageConfig.documentsDir}/legacy-v1.json';
      const savedValue = '{"legacy":true}';
      final encryptedPayload = await engine.encryptPayload(
        utf8.encode(savedValue),
      );
      final manifestBytes = utf8.encode(
        jsonEncode(<String, Object>{
          'format': 'sgi-encrypted-backup',
          'version': 1,
          'keyEnvelope': await engine.wrapKeyForBackup(passphrase),
        }),
      );
      final archive = Archive()
        ..addFile(
          ArchiveFile(relativePath, encryptedPayload.length, encryptedPayload),
        )
        ..addFile(
          ArchiveFile(
            'sgi_backup_manifest.json',
            manifestBytes.length,
            manifestBytes,
          ),
        );
      final backupPath = '${tempDir.path}/legacy_encrypted_v1.zip';
      await File(backupPath).writeAsBytes(ZipEncoder().encode(archive)!);

      await engine.writeString(relativePath, 'current value');
      await backupManager.restoreFromZip(backupPath, passphrase: passphrase);

      expect(await engine.readString(relativePath), savedValue);
      final restoredBytes = await File(
        '${tempDir.path}/local_store/$relativePath',
      ).readAsBytes();
      expect(engine.isPathBoundPayload(restoredBytes), isTrue);
    },
  );

  test(
    'legacy v2 portable backups restore with their authenticated inventory',
    () async {
      const passphrase = 'v2 portable recovery phrase';
      const relativePath = '${StorageConfig.documentsDir}/legacy-v2.json';
      const savedValue = '{"legacyV2":true}';
      final encryptedPayload = await engine.encryptPayload(
        utf8.encode(savedValue),
        context: relativePath,
      );
      final digest = base64UrlEncode(
        (await Sha256().hash(encryptedPayload)).bytes,
      );
      final inventory = utf8.encode(
        jsonEncode(<String, Object>{
          'format': 'sgi-backup-inventory',
          'version': 1,
          'entries': <Object>[
            <String, Object>{
              'path': relativePath,
              'size': encryptedPayload.length,
              'sha256': digest,
            },
          ],
        }),
      );
      final encryptedInventory = await engine.encryptPayload(
        inventory,
        context: 'SGI portable backup inventory v2',
      );
      final manifestBytes = utf8.encode(
        jsonEncode(<String, Object>{
          'format': 'sgi-encrypted-backup',
          'version': 2,
          'integrityFile': 'sgi_backup_integrity_manifest.enc',
          'keyEnvelope': await engine.wrapKeyForBackup(passphrase),
        }),
      );
      final archive = Archive()
        ..addFile(
          ArchiveFile(relativePath, encryptedPayload.length, encryptedPayload),
        )
        ..addFile(
          ArchiveFile(
            'sgi_backup_integrity_manifest.enc',
            encryptedInventory.length,
            encryptedInventory,
          ),
        )
        ..addFile(
          ArchiveFile(
            'sgi_backup_manifest.json',
            manifestBytes.length,
            manifestBytes,
          ),
        );
      final backupPath = '${tempDir.path}/legacy_encrypted_v2.zip';
      await File(
        backupPath,
      ).writeAsBytes(ZipEncoder().encode(archive)!, flush: true);

      await engine.writeString(relativePath, 'current value');
      await backupManager.restoreFromZip(backupPath, passphrase: passphrase);

      expect(await engine.readString(relativePath), savedValue);
    },
  );

  test('internal rollback backup restores its secure PIN verifier', () async {
    await engine.writeString(
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
      jsonEncode({'pin_lock_enabled': true}),
    );
    await secureStore.write('sgi.app-lock.pin-hash.v1', 'original verifier');
    final path = await backupManager.createInternalBackup(force: true);

    await engine.writeString(
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
      jsonEncode({'pin_lock_enabled': false}),
    );
    await secureStore.delete('sgi.app-lock.pin-hash.v1');
    await backupManager.restoreFromZip(path);

    expect(
      await secureStore.read('sgi.app-lock.pin-hash.v1'),
      'original verifier',
    );
    final settings =
        jsonDecode(
              (await engine.readString(
                '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
              ))!,
            )
            as Map<String, dynamic>;
    expect(settings['pin_lock_enabled'], isTrue);
  });

  test('backup preview counts files per section without restoring', () async {
    await engine.writeString('${StorageConfig.documentsDir}/a.json', '{}');
    await engine.writeString('${StorageConfig.documentsDir}/b.json', '{}');
    await engine.writeString(
      '${StorageConfig.attachmentsDir}/photo.bin',
      'attachment',
    );
    await engine.writeString(
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
      '{}',
    );
    await engine.writeString('${StorageConfig.trashDir}/c.json', '{}');
    final path = await backupManager.createInternalBackup(force: true);

    final preview = await backupManager.previewBackup(path);

    expect(preview.countFor(StorageConfig.documentsDir), 2);
    expect(preview.countFor(StorageConfig.attachmentsDir), 1);
    expect(preview.countFor(StorageConfig.metadataDir), 1);
    expect(preview.countFor(StorageConfig.trashDir), 1);
    expect(preview.requiresPassphrase, isFalse);

    final portable = await backupManager.createExportableBackup(
      passphrase: 'correct horse battery staple',
    );
    final portablePreview = await backupManager.previewBackup(portable);

    expect(portablePreview.countFor(StorageConfig.documentsDir), 2);
    expect(portablePreview.countFor(StorageConfig.attachmentsDir), 1);
    expect(portablePreview.countFor(StorageConfig.metadataDir), 1);
    expect(portablePreview.countFor(StorageConfig.trashDir), 1);
    expect(portablePreview.requiresPassphrase, isTrue);
  });

  test('backup preview rejects a legacy plaintext archive', () async {
    final archive = Archive()
      ..addFile(
        ArchiveFile(
          '${StorageConfig.documentsDir}/legacy.json',
          2,
          utf8.encode('{}'),
        ),
      );
    final path = '${tempDir.path}/legacy_plain.zip';
    await File(path).writeAsBytes(ZipEncoder().encode(archive)!);

    await expectLater(backupManager.previewBackup(path), throwsFormatException);
  });

  test(
    'startup recovery restores an internal backup after engine init',
    () async {
      const backupValue = 'value saved for startup recovery';
      const currentValue = 'current value to replace';
      const documentPath =
          '${StorageConfig.documentsDir}/startup-recovery.json';
      const settingsPath =
          '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}';
      await engine.writeString(documentPath, backupValue);
      await engine.writeString(settingsPath, jsonEncode({'theme': 'saved'}));
      final internalBackup = await backupManager.createInternalBackup(
        force: true,
      );
      final listedBackup = (await backupManager.listInternalBackups()).single;
      expect(listedBackup.path, internalBackup);
      expect(listedBackup.sizeBytes, await File(internalBackup).length());
      expect(
        listedBackup.modifiedAt.isAfter(
          DateTime.now().subtract(const Duration(minutes: 1)),
        ),
        isTrue,
      );
      await engine.writeString(documentPath, currentValue);
      await engine.writeString(settingsPath, jsonEncode({'theme': 'current'}));

      final settingsFile = File('${tempDir.path}/local_store/$settingsPath');
      final damagedSettings = await settingsFile.readAsBytes();
      damagedSettings[0] ^= 1;
      await settingsFile.writeAsBytes(damagedSettings, flush: true);
      final bytesBeforeRecovery = await settingsFile.readAsBytes();

      // The startup recovery route re-initializes the storage engine before
      // asking BackupManager to inspect the selected same-device archive. The
      // damaged ciphertext magic must not be migrated or rewritten as plaintext.
      final recoveryEngine = StorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await recoveryEngine.init(rootPath: '${tempDir.path}/local_store');
      expect(await settingsFile.readAsBytes(), bytesBeforeRecovery);
      final recoveryManager = BackupManager(
        recoveryEngine,
        secureStore: secureStore,
        temporaryDirectoryProvider: () async => tempDir,
      );
      await recoveryManager.restoreFromZip(internalBackup);

      expect(await recoveryEngine.readString(documentPath), backupValue);
      expect(
        jsonDecode((await recoveryEngine.readString(settingsPath))!)['theme'],
        'saved',
      );
      expect(recoveryEngine.isEncryptionReady, isTrue);
    },
  );

  test('an interrupted restore commit resumes on engine init', () async {
    const relativePath = '${StorageConfig.documentsDir}/restored.json';
    await engine.writeString(relativePath, 'current value');

    await engine.beginRestoreTransaction();
    await engine.stageRestoreFile(relativePath, utf8.encode('restored value'));
    final tempPath = '${tempDir.path}/local_store/${StorageConfig.tempDir}';
    final staging = (await Directory(
      tempPath,
    ).list().toList()).whereType<Directory>().single;
    final stagingName = staging.path.split(Platform.pathSeparator).last;
    final journal = File('$tempPath/restore_transaction.json');
    await journal.writeAsString(
      jsonEncode(<String, Object>{
        'version': 1,
        'phase': 'commit',
        'staging': stagingName,
      }),
      flush: true,
    );

    // The process died between the swap renames; init must finish the commit.
    final restarted = StorageEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    await restarted.init(rootPath: '${tempDir.path}/local_store');

    expect(await restarted.readString(relativePath), 'restored value');
    expect(await journal.exists(), isFalse);
    expect(await staging.exists(), isFalse);
  });

  test(
    'portable backup rejects removed entries before replacing storage',
    () async {
      const passphrase = 'authenticated backup inventory phrase';
      const relativePath = '${StorageConfig.documentsDir}/inventory-note.json';
      const secondPath = '${StorageConfig.documentsDir}/inventory-control.json';
      await engine.writeString(relativePath, 'saved value');
      await engine.writeString(secondPath, 'second saved value');
      final backupPath = await backupManager.createExportableBackup(
        passphrase: passphrase,
      );
      await engine.writeString(relativePath, 'current value');
      await engine.writeString(secondPath, 'second current value');

      final originalArchive = ZipDecoder().decodeBytes(
        await File(backupPath).readAsBytes(),
      );
      final tamperedArchive = Archive();
      for (final entry in originalArchive.files) {
        if (entry.name != relativePath) tamperedArchive.addFile(entry);
      }
      final tamperedPath = '${tempDir.path}/backup_with_removed_entry.zip';
      await File(
        tamperedPath,
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive)!, flush: true);

      await expectLater(
        backupManager.restoreFromZip(tamperedPath, passphrase: passphrase),
        throwsA(anything),
      );
      expect(await engine.readString(relativePath), 'current value');
      expect(await engine.readString(secondPath), 'second current value');
    },
  );

  test(
    'portable inventory rejects altered entry bytes before replacing storage',
    () async {
      const passphrase = 'authenticated backup inventory phrase';
      const relativePath =
          '${StorageConfig.documentsDir}/tampered-inventory.json';
      await engine.writeString(relativePath, 'saved value');
      final backupPath = await backupManager.createExportableBackup(
        passphrase: passphrase,
      );
      await engine.writeString(relativePath, 'current value');

      final originalArchive = ZipDecoder().decodeBytes(
        await File(backupPath).readAsBytes(),
      );
      final tamperedArchive = Archive();
      for (final entry in originalArchive.files) {
        if (entry.name == relativePath) {
          final bytes = List<int>.from(entry.content as List<int>);
          bytes[28] ^= 1;
          tamperedArchive.addFile(ArchiveFile(entry.name, bytes.length, bytes));
        } else {
          tamperedArchive.addFile(entry);
        }
      }
      final tamperedPath = '${tempDir.path}/altered_inventory_entry.zip';
      await File(
        tamperedPath,
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive)!, flush: true);

      await expectLater(
        backupManager.restoreFromZip(tamperedPath, passphrase: passphrase),
        throwsA(isA<FormatException>()),
      );
      expect(await engine.readString(relativePath), 'current value');
    },
  );

  test(
    'v2 portable inventory cannot be bypassed by downgrading its manifest',
    () async {
      const passphrase = 'authenticated backup inventory phrase';
      const relativePath = '${StorageConfig.documentsDir}/downgrade-note.json';
      await engine.writeString(relativePath, 'saved value');
      final backupPath = await backupManager.createExportableBackup(
        passphrase: passphrase,
      );

      final originalArchive = ZipDecoder().decodeBytes(
        await File(backupPath).readAsBytes(),
      );
      final tamperedArchive = Archive();
      for (final entry in originalArchive.files) {
        if (entry.name == 'sgi_backup_integrity_manifest.enc') continue;
        if (entry.name == 'sgi_backup_manifest.json') {
          final manifest =
              jsonDecode(utf8.decode(entry.content as List<int>))
                  as Map<String, dynamic>;
          manifest['version'] = 1;
          manifest.remove('integrityFile');
          final bytes = utf8.encode(jsonEncode(manifest));
          tamperedArchive.addFile(ArchiveFile(entry.name, bytes.length, bytes));
        } else {
          tamperedArchive.addFile(entry);
        }
      }
      final tamperedPath = '${tempDir.path}/downgraded_backup.zip';
      await File(
        tamperedPath,
      ).writeAsBytes(ZipEncoder().encode(tamperedArchive)!, flush: true);

      await expectLater(
        backupManager.restoreFromZip(tamperedPath, passphrase: passphrase),
        throwsA(anything),
      );
      expect(await engine.readString(relativePath), 'saved value');
    },
  );

  test('failed staging keeps the current local key untouched', () async {
    const passphrase = 'staging failure recovery phrase';
    const relativePath = '${StorageConfig.documentsDir}/staging-failure.json';
    await engine.writeString(relativePath, 'saved value');
    final backupPath = await backupManager.createExportableBackup(
      passphrase: passphrase,
    );

    final original = ZipDecoder().decodeBytes(
      await File(backupPath).readAsBytes(),
    );
    final tampered = Archive();
    for (final entry in original.files) {
      if (entry.name == relativePath) {
        final bytes = List<int>.from(entry.content as List<int>);
        bytes[28] ^= 1;
        tampered.addFile(ArchiveFile(entry.name, bytes.length, bytes));
      } else {
        tampered.addFile(entry);
      }
    }
    final tamperedPath = '${tempDir.path}/failed-staging.zip';
    await File(
      tamperedPath,
    ).writeAsBytes(ZipEncoder().encode(tampered)!, flush: true);

    final recoveryStore = MemorySecureValueStore();
    final recoveryRoot = Directory('${tempDir.path}/recovery_store');
    final recoveryEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: recoveryStore),
    );
    await recoveryEngine.prepareRecovery(rootPath: recoveryRoot.path);
    final recoveryManager = BackupManager(
      recoveryEngine,
      secureStore: recoveryStore,
      temporaryDirectoryProvider: () async => tempDir,
    );

    await expectLater(
      recoveryManager.restoreFromZip(tamperedPath, passphrase: passphrase),
      throwsA(anything),
    );
    expect(await recoveryStore.read('sgi.local-data-key.v1'), isNull);
  });

  test('portable recovery replaces an incompatible format marker', () async {
    const passphrase = 'old marker recovery phrase';
    const relativePath = '${StorageConfig.documentsDir}/restored-marker.json';
    await engine.writeString(relativePath, 'from backup');
    final backupPath = await backupManager.createExportableBackup(
      passphrase: passphrase,
    );

    final oldStore = MemorySecureValueStore();
    final oldEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: oldStore),
    );
    await oldEngine.init(rootPath: '${tempDir.path}/old_store');
    await oldEngine.writeString(relativePath, 'old local value');

    final recoveryStore = MemorySecureValueStore();
    final recoveryEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: recoveryStore),
    );
    await recoveryEngine.prepareRecovery(rootPath: '${tempDir.path}/old_store');
    expect(recoveryEngine.isEncryptionReady, isFalse);
    final recoveryManager = BackupManager(
      recoveryEngine,
      secureStore: recoveryStore,
      temporaryDirectoryProvider: () async => tempDir,
    );

    await recoveryManager.restoreFromZip(backupPath, passphrase: passphrase);
    await recoveryEngine.init();
    expect(await recoveryEngine.readString(relativePath), 'from backup');
  });

  test('wrong passphrase leaves the current store untouched', () async {
    await engine.writeString(
      '${StorageConfig.documentsDir}/profile.json',
      'before export',
    );
    final backupPath = await backupManager.createExportableBackup(
      passphrase: 'valid recovery phrase',
    );
    await engine.writeString(
      '${StorageConfig.documentsDir}/profile.json',
      'current value',
    );

    await expectLater(
      backupManager.restoreFromZip(
        backupPath,
        passphrase: 'incorrect recovery phrase',
      ),
      throwsA(anything),
    );
    expect(
      await engine.readString('${StorageConfig.documentsDir}/profile.json'),
      'current value',
    );
  });

  test(
    'restoring without a backed-up PIN verifier disables a stale app lock',
    () async {
      await engine.writeString(
        '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
        jsonEncode({'pin_lock_enabled': true}),
      );
      final backupPath = await backupManager.createExportableBackup(
        passphrase: 'valid recovery phrase',
      );
      await secureStore.write('sgi.app-lock.pin-hash.v1', 'stale verifier');

      await backupManager.restoreFromZip(
        backupPath,
        passphrase: 'valid recovery phrase',
      );

      final settings =
          jsonDecode(
                (await engine.readString(
                  '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
                ))!,
              )
              as Map<String, dynamic>;
      expect(settings['pin_lock_enabled'], isFalse);
      expect(await secureStore.read('sgi.app-lock.pin-hash.v1'), isNull);
    },
  );

  test('portable backup recovers a missing local data key', () async {
    await engine.writeString(
      '${StorageConfig.documentsDir}/recovery.json',
      'recover me',
    );
    final backupPath = await backupManager.createExportableBackup(
      passphrase: 'portable recovery phrase',
    );

    final recoveryStore = MemorySecureValueStore();
    final recoveryRoot = '${tempDir.path}/recovered_store';
    final recoveryEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: recoveryStore),
    );
    await recoveryEngine.prepareRecovery(rootPath: recoveryRoot);
    final recoveryManager = BackupManager(
      recoveryEngine,
      secureStore: recoveryStore,
      temporaryDirectoryProvider: () async => tempDir,
    );

    await recoveryManager.restoreFromZip(
      backupPath,
      passphrase: 'portable recovery phrase',
    );

    expect(recoveryEngine.isEncryptionReady, isTrue);
    expect(
      await recoveryEngine.readString(
        '${StorageConfig.documentsDir}/recovery.json',
      ),
      'recover me',
    );
    final reopened = StorageEngine(
      cipher: SecureDataCipher(secureStore: recoveryStore),
    );
    await reopened.init(rootPath: recoveryRoot);
    expect(
      await reopened.readString('${StorageConfig.documentsDir}/recovery.json'),
      'recover me',
    );
  });

  test(
    'a key-recovery commit intent without its installed key keeps the old store',
    () async {
      const relativePath = '${StorageConfig.documentsDir}/keep.json';
      await engine.writeString(relativePath, 'old value');
      final newKey = List<int>.generate(32, (i) => i + 41);
      final recoveryEngine = StorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await recoveryEngine.prepareRecovery(
        rootPath: '${tempDir.path}/local_store',
      );
      await recoveryEngine.beginRestoreTransaction();
      await recoveryEngine.stageRestoreFileWithKey(
        relativePath,
        utf8.encode('new value'),
        newKey,
      );
      await recoveryEngine.writeKeyRecoveryRestoreCommit(
        destinationKey: newKey,
      );

      final restarted = StorageEngine(
        cipher: SecureDataCipher(secureStore: secureStore),
      );
      await restarted.init(rootPath: '${tempDir.path}/local_store');

      expect(await restarted.readString(relativePath), 'old value');
      expect(
        await File(
          '${tempDir.path}/local_store/${StorageConfig.tempDir}/'
          'restore_transaction.json',
        ).exists(),
        isFalse,
      );
    },
  );

  test(
    'a key-recovery commit intent resumes after the key was installed',
    () async {
      const relativePath = '${StorageConfig.documentsDir}/restored.json';
      await engine.writeString(relativePath, 'old value');
      final newKey = List<int>.generate(32, (i) => i + 73);
      final recoveryStore = MemorySecureValueStore();
      final recoveryEngine = StorageEngine(
        cipher: SecureDataCipher(secureStore: recoveryStore),
      );
      await recoveryEngine.prepareRecovery(
        rootPath: '${tempDir.path}/local_store',
      );
      await recoveryEngine.beginRestoreTransaction();
      await recoveryEngine.stageRestoreFileWithKey(
        relativePath,
        utf8.encode('restored value'),
        newKey,
      );
      await recoveryEngine.writeKeyRecoveryRestoreCommit(
        destinationKey: newKey,
      );
      // Simulate a crash after activation but before the directories were
      // swapped: the secure store already holds the new key.
      await recoveryStore.write('sgi.local-data-key.v1', base64Encode(newKey));

      final restarted = StorageEngine(
        cipher: SecureDataCipher(secureStore: recoveryStore),
      );
      await restarted.init(rootPath: '${tempDir.path}/local_store');

      expect(await restarted.readString(relativePath), 'restored value');
      expect(
        await File(
          '${tempDir.path}/local_store/${StorageConfig.tempDir}/'
          'restore_transaction.json',
        ).exists(),
        isFalse,
      );
    },
  );

  test('legacy plaintext ZIP imports are re-encrypted at rest', () async {
    final archive = Archive()
      ..addFile(
        ArchiveFile(
          '${StorageConfig.documentsDir}/legacy.json',
          utf8.encode('{"message":"old"}').length,
          utf8.encode('{"message":"old"}'),
        ),
      );
    final zipPath = '${tempDir.path}/legacy.zip';
    await File(zipPath).writeAsBytes(ZipEncoder().encode(archive)!);

    await backupManager.restoreFromZip(zipPath);

    expect(
      await engine.readString('${StorageConfig.documentsDir}/legacy.json'),
      '{"message":"old"}',
    );
    expect(
      engine.isEncryptedPayload(
        await File(
          '${tempDir.path}/local_store/${StorageConfig.documentsDir}/legacy.json',
        ).readAsBytes(),
      ),
      isTrue,
    );
  });

  test(
    'rejects ZIPs with excessive entry counts before changing storage',
    () async {
      await engine.writeString(
        '${StorageConfig.documentsDir}/before.json',
        'keep this data',
      );
      final archive = Archive();
      for (var index = 0; index < 10001; index++) {
        archive.addFile(
          ArchiveFile(
            '${StorageConfig.documentsDir}/entry_$index.json',
            0,
            <int>[],
          ),
        );
      }
      final zipPath = '${tempDir.path}/too_many_entries.zip';
      await File(zipPath).writeAsBytes(ZipEncoder().encode(archive)!);

      await expectLater(
        backupManager.restoreFromZip(zipPath),
        throwsA(isA<FormatException>()),
      );
      expect(
        await engine.readString('${StorageConfig.documentsDir}/before.json'),
        'keep this data',
      );
    },
  );

  test('refuses to export an unresolved storage recovery artifact', () async {
    final recoveryArtifact = File(
      '${tempDir.path}/local_store/${StorageConfig.documentsDir}/'
      'record.json.sgi-replace-backup',
    );
    await recoveryArtifact.writeAsString('preserve me');

    await expectLater(
      backupManager.createExportableBackup(passphrase: 'valid recovery phrase'),
      throwsA(isA<StateError>()),
    );
    expect(await recoveryArtifact.readAsString(), 'preserve me');
  });

  test('rejects reserved storage recovery paths in imported ZIPs', () async {
    await engine.writeString(
      '${StorageConfig.documentsDir}/before.json',
      'keep this data',
    );
    final archive = Archive();
    for (final reservedName in ['.sgi-replace-backup', '.sgi-migration-tmp']) {
      final path = '${StorageConfig.documentsDir}/record.json$reservedName';
      archive.addFile(ArchiveFile(path, 0, <int>[]));
    }
    final zipPath = '${tempDir.path}/reserved_storage_paths.zip';
    await File(zipPath).writeAsBytes(ZipEncoder().encode(archive)!);

    await expectLater(
      backupManager.restoreFromZip(zipPath),
      throwsA(isA<FormatException>()),
    );
    expect(
      await engine.readString('${StorageConfig.documentsDir}/before.json'),
      'keep this data',
    );
  });

  test('rejects a ZIP entry whose output exceeds its declared size', () async {
    await engine.writeString(
      '${StorageConfig.documentsDir}/before.json',
      'keep this data',
    );
    final archive = Archive()
      ..addFile(
        ArchiveFile(
          '${StorageConfig.documentsDir}/tampered.json',
          1024,
          List<int>.filled(1024, 0x41),
        ),
      );
    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    _rewriteZipUncompressedSizes(zipBytes, 1);
    final zipPath = '${tempDir.path}/tampered_size.zip';
    await File(zipPath).writeAsBytes(zipBytes);

    await expectLater(
      backupManager.restoreFromZip(zipPath),
      throwsA(isA<FormatException>()),
    );
    expect(
      await engine.readString('${StorageConfig.documentsDir}/before.json'),
      'keep this data',
    );
  });
}

class _FailingReadSecureStore implements SecureValueStore {
  @override
  Future<String?> read(String key) async {
    throw StateError('secure store unavailable');
  }

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}

void _rewriteZipUncompressedSizes(Uint8List bytes, int size) {
  var localHeaderFound = false;
  var centralHeaderFound = false;
  for (var offset = 0; offset <= bytes.length - 4; offset++) {
    final signature =
        bytes[offset] |
        (bytes[offset + 1] << 8) |
        (bytes[offset + 2] << 16) |
        (bytes[offset + 3] << 24);
    if (signature == 0x04034b50 && offset + 26 <= bytes.length) {
      _writeUint32(bytes, offset + 22, size);
      localHeaderFound = true;
    } else if (signature == 0x02014b50 && offset + 28 <= bytes.length) {
      _writeUint32(bytes, offset + 24, size);
      centralHeaderFound = true;
    }
  }
  if (!localHeaderFound || !centralHeaderFound) {
    throw StateError('ZIP headers were not found in the test archive.');
  }
}

void _writeUint32(Uint8List bytes, int offset, int value) {
  for (var index = 0; index < 4; index++) {
    bytes[offset + index] = (value >> (8 * index)) & 0xff;
  }
}
