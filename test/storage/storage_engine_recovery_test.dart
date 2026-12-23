// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';
import 'package:second_brain/services/security/secure_value_store.dart';
import 'package:second_brain/services/storage/engine/document_envelope.dart';
import 'package:second_brain/services/storage/engine/storage_engine.dart';
import 'package:second_brain/services/storage/storage_config.dart';
import 'package:second_brain/services/storage/storage_recovery_exception.dart';

import '../helpers/legacy_cipher_fixtures.dart';
import '../helpers/memory_secure_value_store.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sgi_storage_recovery_');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('detects stored data and forgets it after clearing storage', () async {
    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
    );
    await engine.init(rootPath: root.path);

    expect(await engine.hasStoredData(), isFalse);

    await engine.writeString('documents/probe.json', 'data');
    expect(await engine.hasStoredData(), isTrue);

    await engine.clearAll();
    expect(await engine.hasStoredData(), isFalse);
  });

  test('recovery can load the existing key without a migration', () async {
    final secureStore = MemorySecureValueStore();
    final first = StorageEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    await first.init(rootPath: root.path);

    final recovering = StorageEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    await recovering.prepareRecovery(rootPath: root.path);
    expect(recovering.isEncryptionReady, isFalse);
    await recovering.loadRecoveryEncryptionKey();
    expect(recovering.isEncryptionReady, isTrue);
  });

  test('restores the original after interruption before replacement', () async {
    final documents = Directory('${root.path}/documents');
    await documents.create(recursive: true);
    final original = File('${documents.path}/record.json');
    final replacementBackup = File('${original.path}.sgi-replace-backup');
    await replacementBackup.writeAsString('old data');

    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
    );
    await engine.init(rootPath: root.path);

    expect(await engine.readString('documents/record.json'), 'old data');
    expect(await replacementBackup.exists(), isFalse);
  });

  test(
    'preserves replacement recovery data when the original is a symlink',
    () async {
      if (Platform.isWindows) return;
      final documents = Directory('${root.path}/documents');
      await documents.create(recursive: true);
      final externalDirectory = await Directory.systemTemp.createTemp(
        'sgi_external_replace_',
      );
      final outsideFile = File('${externalDirectory.path}/outside.json');
      final original = Link('${documents.path}/record.json');
      final replacementBackup = File('${original.path}.sgi-replace-backup');
      try {
        await outsideFile.writeAsString('outside data');
        await original.create(outsideFile.path);
        await replacementBackup.writeAsString('recoverable old data');

        final engine = StorageEngine(
          cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
        );
        await expectLater(
          engine.init(rootPath: root.path),
          throwsA(isA<StorageRecoveryRequiredException>()),
        );

        expect(
          await FileSystemEntity.type(original.path, followLinks: false),
          FileSystemEntityType.link,
        );
        expect(await replacementBackup.readAsString(), 'recoverable old data');
        expect(await outsideFile.readAsString(), 'outside data');
      } finally {
        try {
          await original.delete();
        } on FileSystemException {
          // The initialization failure may already have left it untouched.
        }
        if (await externalDirectory.exists()) {
          await externalDirectory.delete(recursive: true);
        }
      }
    },
  );

  test(
    'keeps the completed replacement and removes stale previous data',
    () async {
      final documents = Directory('${root.path}/documents');
      await documents.create(recursive: true);
      final original = File('${documents.path}/record.json');
      final replacementBackup = File('${original.path}.sgi-replace-backup');
      await original.writeAsString('new data');
      await replacementBackup.writeAsString('old data');

      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
      );
      await engine.init(rootPath: root.path);

      expect(await engine.readString('documents/record.json'), 'new data');
      expect(await replacementBackup.exists(), isFalse);
    },
  );

  test(
    'cleans abandoned staging files before checking for encrypted data',
    () async {
      final documents = Directory('${root.path}/documents');
      await documents.create(recursive: true);
      final original = File('${documents.path}/record.json');
      await original.writeAsString('recoverable plaintext');
      final migrationTemp = File('${original.path}.sgi-migration-tmp');
      await migrationTemp.writeAsBytes('SGIENC01partial'.codeUnits);
      final ordinaryTemp = File('${root.path}/temp/f_interrupted.tmp');
      await ordinaryTemp.parent.create(recursive: true);
      await ordinaryTemp.writeAsBytes('SGIENC01partial'.codeUnits);

      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
      );
      await engine.init(rootPath: root.path);

      expect(
        await engine.readString('documents/record.json'),
        'recoverable plaintext',
      );
      expect(await migrationTemp.exists(), isFalse);
      expect(await ordinaryTemp.exists(), isFalse);
    },
  );

  test(
    'moving to trash and restoring re-encrypts both path contexts',
    () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      final engine = StorageEngine(cipher: cipher);
      await engine.init(rootPath: root.path);
      final now = DateTime.utc(2026, 10, 6);
      final envelope = DocumentEnvelope(
        id: 'trash-note',
        type: 'note',
        createdAt: now,
        updatedAt: now,
        data: const {'title': 'Recover me'},
      );
      await engine.saveDocument(envelope);

      await engine.saveTrashDocument(envelope);
      await engine.deleteDocument(envelope.id);

      expect(await engine.loadDocument(envelope.id), isNull);
      expect(
        (await engine.loadFromTrash(envelope.id))?.data['title'],
        'Recover me',
      );
      final trashedBytes = await File(
        '${root.path}/trash/${envelope.id}.json',
      ).readAsBytes();
      expect(
        jsonDecode(
          utf8.decode(
            await cipher.decryptBytes(
              trashedBytes,
              context: 'trash/${envelope.id}.json',
            ),
          ),
        )['id'],
        envelope.id,
      );
      await expectLater(
        cipher.decryptBytes(
          trashedBytes,
          context: 'documents/${envelope.id}.json',
        ),
        throwsA(anything),
      );

      final trashed = await engine.loadFromTrash(envelope.id);
      await engine.saveDocument(trashed!);
      await engine.permanentlyDelete(envelope.id);
      expect(
        (await engine.loadDocument(envelope.id))?.data['title'],
        'Recover me',
      );
      expect(await engine.loadFromTrash(envelope.id), isNull);
      final restoredBytes = await File(
        '${root.path}/documents/${envelope.id}.json',
      ).readAsBytes();
      expect(
        jsonDecode(
          utf8.decode(
            await cipher.decryptBytes(
              restoredBytes,
              context: 'documents/${envelope.id}.json',
            ),
          ),
        )['id'],
        envelope.id,
      );
    },
  );

  test('repairs encrypted trash created with the old document AAD', () async {
    final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
    final engine = StorageEngine(cipher: cipher);
    await engine.init(rootPath: root.path);
    final now = DateTime.utc(2026, 10, 6);
    final envelope = DocumentEnvelope(
      id: 'legacy-trash-note',
      type: 'note',
      createdAt: now,
      updatedAt: now,
      data: const {'title': 'Legacy item'},
    );
    final trashFile = File('${root.path}/trash/${envelope.id}.json');
    await trashFile.parent.create(recursive: true);
    // A genuine SGIENC02 payload bound to the legacy documents path: exactly
    // what the pre-repair v2 build wrote to trash.
    await trashFile.writeAsBytes(
      await encryptWithLegacyLayout(
        cipher,
        version: LegacyCipherVersion.v2,
        context: 'documents/${envelope.id}.json',
        cleartext: utf8.encode(jsonEncode(envelope.toJson())),
      ),
    );

    final loaded = await engine.loadFromTrash(envelope.id);

    expect(loaded?.data['title'], 'Legacy item');
    final repairedBytes = await trashFile.readAsBytes();
    expect(
      jsonDecode(
        utf8.decode(
          await cipher.decryptBytes(
            repairedBytes,
            context: 'trash/${envelope.id}.json',
          ),
        ),
      )['id'],
      envelope.id,
    );
    await expectLater(
      cipher.decryptBytes(
        repairedBytes,
        context: 'documents/${envelope.id}.json',
      ),
      throwsA(anything),
    );
  });

  test('SHA-256 write fingerprints skip only unchanged documents', () async {
    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
    );
    await engine.init(rootPath: root.path);
    final now = DateTime.utc(2026, 10, 6);
    DocumentEnvelope envelope(String title) => DocumentEnvelope(
      id: 'note-id',
      type: 'note',
      createdAt: now,
      updatedAt: now,
      data: {'title': title},
    );

    expect(await engine.saveDocument(envelope('first')), isTrue);
    expect(await engine.saveDocument(envelope('first')), isFalse);
    expect(await engine.saveDocument(envelope('other')), isTrue);
    expect((await engine.loadDocument('note-id'))!.data['title'], 'other');
  });

  test(
    'clearing the documents section invalidates write fingerprints',
    () async {
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
      );
      await engine.init(rootPath: root.path);
      final now = DateTime.utc(2026, 10, 6);
      final envelope = DocumentEnvelope(
        id: 'note-id',
        type: 'note',
        createdAt: now,
        updatedAt: now,
        data: const {'title': 'same content'},
      );

      expect(await engine.saveDocument(envelope), isTrue);
      expect(await engine.saveDocument(envelope), isFalse);
      await engine.clearDirectory('documents');
      expect(await engine.saveDocument(envelope), isTrue);
      expect(
        (await engine.loadDocument('note-id'))!.data['title'],
        'same content',
      );
    },
  );

  test('rejects traversal and absolute storage paths before writing', () async {
    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
    );
    await engine.init(rootPath: root.path);

    for (final unsafePath in <String>[
      '../outside.json',
      'documents/../../outside.json',
      '/tmp/outside.json',
      r'documents\\..\\outside.json',
      'C:/outside.json',
      'documents/CON.json',
      'documents/file:stream.json',
    ]) {
      await expectLater(
        engine.writeString(unsafePath, 'must not be written'),
        throwsArgumentError,
      );
    }

    final now = DateTime.utc(2026, 10, 6);
    await expectLater(
      engine.saveDocument(
        DocumentEnvelope(
          id: '../outside',
          type: 'note',
          createdAt: now,
          updatedAt: now,
          data: const {},
        ),
      ),
      throwsArgumentError,
    );
  });

  test('does not read a document through a symbolic link', () async {
    if (Platform.isWindows) return;
    final externalDirectory = await Directory.systemTemp.createTemp(
      'sgi_external_data_',
    );
    try {
      final outsideFile = File('${externalDirectory.path}/outside.json');
      await outsideFile.writeAsString('outside data');
      final outsideAttachment = File('${externalDirectory.path}/outside.bin');
      await outsideAttachment.writeAsBytes(<int>[1, 2, 3]);
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
      );
      await engine.init(rootPath: root.path);
      final link = Link('${root.path}/documents/linked.json');
      await link.create(outsideFile.path);
      final attachmentLink = Link('${root.path}/attachments/linked.bin');
      await attachmentLink.create(outsideAttachment.path);

      expect(await engine.listDocumentIds(), isNot(contains('linked')));
      await expectLater(
        engine.loadDocument('linked'),
        throwsA(isA<StorageRecoveryRequiredException>()),
      );
      await expectLater(
        engine.readBytes('attachments/linked.bin'),
        throwsA(isA<StorageRecoveryRequiredException>()),
      );
      await expectLater(
        engine.writeBytes('attachments/linked.bin', const <int>[4, 5, 6]),
        throwsA(isA<StorageRecoveryRequiredException>()),
      );
      expect(await outsideFile.readAsString(), 'outside data');
      expect(await outsideAttachment.readAsBytes(), <int>[1, 2, 3]);

      await engine.clearDirectory('attachments');
      expect(await outsideAttachment.readAsBytes(), <int>[1, 2, 3]);
      expect(
        await FileSystemEntity.type(attachmentLink.path, followLinks: false),
        FileSystemEntityType.notFound,
      );
      await link.delete();
    } finally {
      if (await externalDirectory.exists()) {
        await externalDirectory.delete(recursive: true);
      }
    }
  });

  test(
    'storage initialization refuses symlinked managed directories',
    () async {
      if (Platform.isWindows) return;
      final externalDirectory = await Directory.systemTemp.createTemp(
        'sgi_external_storage_',
      );
      final link = Link('${root.path}/documents');
      try {
        await link.create(externalDirectory.path);
        final engine = StorageEngine(
          cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
        );

        await expectLater(
          engine.init(rootPath: root.path),
          throwsA(isA<StorageRecoveryRequiredException>()),
        );
        expect(await externalDirectory.list().isEmpty, isTrue);
      } finally {
        if (await link.exists()) await link.delete();
        if (await externalDirectory.exists()) {
          await externalDirectory.delete(recursive: true);
        }
      }
    },
  );

  test(
    'rejects a stored envelope whose id differs from its filename',
    () async {
      final legacyDocument = File('${root.path}/documents/safe-id.json');
      await legacyDocument.parent.create(recursive: true);
      final now = DateTime.utc(2026, 10, 6);
      await legacyDocument.writeAsString(
        jsonEncode(
          DocumentEnvelope(
            id: '../outside',
            type: 'note',
            createdAt: now,
            updatedAt: now,
            data: const {},
          ).toJson(),
        ),
      );

      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
      );
      await engine.init(rootPath: root.path);

      await expectLater(
        engine.loadDocument('safe-id'),
        throwsA(isA<StorageRecoveryRequiredException>()),
      );
    },
  );

  test('migrates v1 files to SGIENC03 and rejects ciphertext swaps', () async {
    final secureStore = MemorySecureValueStore();
    final legacyCipher = SecureDataCipher(secureStore: secureStore);
    final firstEngine = StorageEngine(cipher: legacyCipher);
    await firstEngine.init(rootPath: root.path);

    final cleartext = List<int>.generate(150000, (index) => index % 233);
    final legacyCiphertext = await legacyCipher.encryptBytes(cleartext);
    final file = File('${root.path}/attachments/legacy.bin');
    await file.writeAsBytes(legacyCiphertext, flush: true);
    // Simulate a store created before the format marker existed: without it,
    // the startup migration must still inspect v1 files.
    await File('${root.path}/storage_format_v2').delete();

    final reopenedEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: secureStore),
    );
    await reopenedEngine.init(rootPath: root.path);
    final migratedCiphertext = await file.readAsBytes();
    expect(
      SecureDataCipher(
        secureStore: secureStore,
      ).encryptedFormatVersion(migratedCiphertext),
      3,
    );
    expect(await reopenedEngine.readBytes('attachments/legacy.bin'), cleartext);

    final swappedFile = File('${root.path}/attachments/swapped.bin');
    await swappedFile.writeAsBytes(migratedCiphertext, flush: true);
    final bytesToPreserve = await swappedFile.readAsBytes();
    await expectLater(
      reopenedEngine.readBytes('attachments/swapped.bin'),
      throwsA(isA<StorageRecoveryRequiredException>()),
    );
    expect(await swappedFile.readAsBytes(), bytesToPreserve);
  });

  test('a document from a newer schema fails closed', () async {
    final engine = StorageEngine(
      cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
    );
    await engine.init(rootPath: root.path);
    final now = DateTime.utc(2026, 11, 15);
    await engine.writeString(
      'documents/future.json',
      jsonEncode({
        'id': 'future',
        'type': 'note',
        'schemaVersion': StorageConfig.currentSchemaVersion + 1,
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        'data': {'title': 'From a newer app'},
      }),
    );

    await expectLater(
      engine.loadDocument('future'),
      throwsA(isA<StorageRecoveryRequiredException>()),
    );
  });

  test(
    'authenticated document corruption surfaces a recovery-required error',
    () async {
      final engine = StorageEngine(
        cipher: SecureDataCipher(secureStore: MemorySecureValueStore()),
      );
      await engine.init(rootPath: root.path);
      final now = DateTime.utc(2026, 10, 6);
      await engine.saveDocument(
        DocumentEnvelope(
          id: 'protected-note',
          type: 'note',
          createdAt: now,
          updatedAt: now,
          data: {'title': 'protected'},
        ),
      );

      final file = File('${root.path}/documents/protected-note.json');
      final ciphertext = await file.readAsBytes();
      ciphertext[ciphertext.length - 1] ^= 1;
      await file.writeAsBytes(ciphertext);

      await expectLater(
        engine.loadDocument('protected-note'),
        throwsA(isA<StorageRecoveryRequiredException>()),
      );
    },
  );

  test('damaged ciphertext magic is not migrated or overwritten', () async {
    final originalSecureStore = MemorySecureValueStore();
    final originalEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: originalSecureStore),
    );
    await originalEngine.init(rootPath: root.path);
    final now = DateTime.utc(2026, 10, 6);
    await originalEngine.saveDocument(
      DocumentEnvelope(
        id: 'protected-note',
        type: 'note',
        createdAt: now,
        updatedAt: now,
        data: {'title': 'protected'},
      ),
    );

    final file = File('${root.path}/documents/protected-note.json');
    final damagedCiphertext = await file.readAsBytes();
    damagedCiphertext[0] ^= 1;
    await file.writeAsBytes(damagedCiphertext, flush: true);
    final bytesToPreserve = await file.readAsBytes();

    // With the original device key unavailable, startup must recognize the
    // damaged encrypted header and must not create a replacement key or
    // reinterpret/re-encrypt the ciphertext as a legacy document.
    final missingKeyStore = MemorySecureValueStore();
    final unavailableEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: missingKeyStore),
    );
    await expectLater(
      unavailableEngine.init(rootPath: root.path),
      throwsA(isA<SecureDataKeyUnavailableException>()),
    );
    expect(await missingKeyStore.read('sgi.local-data-key.v1'), isNull);
    expect(await file.readAsBytes(), bytesToPreserve);

    // With the original key, initialization succeeds but reading the damaged
    // file remains fail-closed and leaves the exact original bytes untouched.
    final reopenedEngine = StorageEngine(
      cipher: SecureDataCipher(secureStore: originalSecureStore),
    );
    await reopenedEngine.init(rootPath: root.path);
    await expectLater(
      reopenedEngine.loadDocument('protected-note'),
      throwsA(isA<StorageRecoveryRequiredException>()),
    );
    expect(await file.readAsBytes(), bytesToPreserve);
  });

  test('an unreadable secure store fails closed when data exists', () async {
    final cipher = SecureDataCipher(secureStore: _UnreadableSecureStore());
    await expectLater(
      cipher.initialize(containsEncryptedFiles: true),
      throwsA(isA<SecureDataKeyUnavailableException>()),
    );
  });

  test(
    'an unreadable secure store keeps the platform error on a fresh install',
    () async {
      final cipher = SecureDataCipher(secureStore: _UnreadableSecureStore());
      await expectLater(
        cipher.initialize(containsEncryptedFiles: false),
        throwsA(isA<StateError>()),
      );
    },
  );
}

class _UnreadableSecureStore implements SecureValueStore {
  @override
  Future<String?> read(String key) =>
      Future<String?>.error(StateError('keystore unavailable'));

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}
