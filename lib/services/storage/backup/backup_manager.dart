// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show min;
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:uuid/uuid.dart';

import '../../../utils/logging.dart';
import '../../../utils/portable_path.dart';
import '../../security/backup_passphrase_policy.dart';
import '../../security/secure_value_store.dart';
import '../engine/storage_engine.dart';
import '../storage_config.dart';

/// An automatic same-device backup and the facts the user needs to trust it.
class InternalBackup {
  const InternalBackup({
    required this.path,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final String path;
  final DateTime modifiedAt;
  final int sizeBytes;
}

/// File counts per stored section, read from a backup without restoring it.
class BackupPreview {
  BackupPreview(Map<String, int> counts, {this.requiresPassphrase = false})
    : counts = Map.unmodifiable(counts);

  final Map<String, int> counts;

  /// Portable archives need the passphrase chosen when they were exported;
  /// internal archives rely on this device's key.
  final bool requiresPassphrase;

  int countFor(String section) => counts[section] ?? 0;
}

class BackupManager {
  BackupManager(
    this._engine, {
    SecureValueStore? secureStore,
    Future<Directory> Function()? temporaryDirectoryProvider,
  }) : _secureStore = secureStore ?? PlatformSecureValueStore(),
       _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? path_provider.getTemporaryDirectory;

  /// Newest first; older copies are deleted once this many exist.
  static const int maxInternalBackups = 7;

  /// Keep at least one copy, but do not let seven full-size archives fill the
  /// device. The current store is capped at 104 MiB, so two full archives fit
  /// comfortably; small stores still keep seven.
  static const int maxInternalBackupBytes = 256 * 1024 * 1024;
  static const String _pinHashStoreKey = 'sgi.app-lock.pin-hash.v1';
  static const String _manifestFileName = 'sgi_backup_manifest.json';
  static const String _internalManifestFileName =
      'sgi_internal_backup_manifest.json';
  static const String _integrityFileName = 'sgi_backup_integrity_manifest.enc';
  static const String _backupFormat = 'sgi-encrypted-backup';
  static const String _internalBackupFormat = 'sgi-internal-backup';
  static const String _inventoryFormat = 'sgi-backup-inventory';
  static const String _portableInventoryContext =
      'SGI portable backup inventory v2';
  static const String _internalInventoryContext =
      'SGI internal backup inventory v2';
  static const String _internalSecureValuesContext =
      'SGI internal backup secure values v1';
  static const int _backupFormatVersion = 3;
  static const int _maxIntegrityBytes = 16 * 1024 * 1024;
  static const int _maxArchiveBytes = 128 * 1024 * 1024;
  static const int _maxStoredArchiveBytes = _maxArchiveBytes + 64 * 1024;
  static const int _maxArchiveEntryCount = 10000;
  // A 64 MiB attachment is encrypted with a header and one 16-byte tag per
  // 64 KiB block, so its entry is slightly larger than the attachment limit.
  static const int _maxArchiveEntryBytes = 65 * 1024 * 1024;
  static const int _maxArchiveExpandedBytes = 128 * 1024 * 1024;
  static const int _maxManifestBytes = 64 * 1024;
  static const int _maxCentralDirectoryBytes = 8 * 1024 * 1024;
  static const int _zipEocdMinBytes = 22;
  static const int _zipMaxCommentBytes = 65535;
  static const int _zipEocdSignature = 0x06054b50;
  static const int _zipCentralFileSignature = 0x02014b50;
  static const int _zipLocalFileSignature = 0x04034b50;
  static const int _zipZip64LocatorSignature = 0x07064b50;
  static const int _zipZip64Sentinel = 0xffffffff;
  static const List<String> _reservedStorageSuffixes = [
    '.sgi-migration-tmp',
    '.sgi-replace-backup',
  ];

  static const List<String> _backupDirectories = [
    StorageConfig.documentsDir,
    StorageConfig.attachmentsDir,
    StorageConfig.metadataDir,
    StorageConfig.trashDir,
  ];

  final StorageEngine _engine;
  final SecureValueStore _secureStore;
  final Future<Directory> Function() _temporaryDirectoryProvider;
  Future<void> _operationTail = Future<void>.value();

  /// Backups and restores read and replace the same directories. Running two
  /// at once produces a backup of a half-restored store, so they queue.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _operationTail.then((_) => action());
    _operationTail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<List<InternalBackup>> listInternalBackups() async {
    final backupsDir = Directory(await _engine.getBackupsPath());
    if (await FileSystemEntity.type(backupsDir.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      return <InternalBackup>[];
    }
    final backups = <InternalBackup>[];
    await for (final entity in backupsDir.list(followLinks: false)) {
      if (entity is! File ||
          !entity.path.endsWith('.zip') ||
          await FileSystemEntity.type(entity.path, followLinks: false) !=
              FileSystemEntityType.file) {
        continue;
      }
      try {
        final stat = await entity.stat();
        backups.add(
          InternalBackup(
            path: entity.path,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
          ),
        );
      } on FileSystemException {
        // A copy removed while the list was being read is simply not offered.
      }
    }
    backups.sort((first, second) {
      final byDate = second.modifiedAt.compareTo(first.modifiedAt);
      return byDate != 0 ? byDate : second.path.compareTo(first.path);
    });
    return backups;
  }

  /// Counts the files in each stored section of a supported backup.
  ///
  /// Opening an internal archive decrypts its outer layer, but the payloads are
  /// only listed, never decrypted or written. Restore repeats every integrity
  /// and decryption check before touching the current store.
  Future<BackupPreview> previewBackup(String zipPath) =>
      _exclusive(() => _previewBackup(zipPath));

  Future<BackupPreview> _previewBackup(String zipPath) async {
    final decoded = await _readArchive(zipPath);
    try {
      final archive = decoded.archive;
      final hasInternalManifest = archive.files.any(
        (file) => file.isFile && file.name == _internalManifestFileName,
      );
      final hasPortableManifest = _manifestFromArchive(archive) != null;
      if (hasInternalManifest == hasPortableManifest) {
        throw const FormatException(
          'The selected file is not a supported backup.',
        );
      }
      if (hasInternalManifest && !decoded.wasEncryptedAtRest) {
        throw const FormatException(
          'An internal backup must be encrypted with the local device key.',
        );
      }

      final counts = <String, int>{
        for (final dir in _backupDirectories) dir: 0,
      };
      for (final file in archive.files) {
        if (!file.isFile ||
            file.name == _internalManifestFileName ||
            file.name == _manifestFileName ||
            file.name == _integrityFileName) {
          continue;
        }
        final relativePath = _safeArchivePath(file.name);
        final section = relativePath.split('/').first;
        if (!counts.containsKey(section)) {
          throw FormatException('Unexpected backup entry: $relativePath');
        }
        counts[section] = counts[section]! + 1;
      }
      return BackupPreview(counts, requiresPassphrase: hasPortableManifest);
    } finally {
      await decoded.close();
    }
  }

  Future<void> _writeEncryptedIntegrityManifest(
    Directory staging, {
    required String context,
  }) async {
    // Hashing every byte of a large backup on the UI isolate froze the app for
    // seconds. The inventory only needs paths, sizes and digests, so build it
    // in a worker isolate and stream each file instead of loading it whole.
    final stagingPath = staging.path;
    final entries = await Isolate.run(() => _buildBackupInventory(stagingPath));
    entries.sort(
      (left, right) =>
          (left['path']! as String).compareTo(right['path']! as String),
    );
    final inventory = utf8.encode(
      jsonEncode(<String, Object>{
        'format': _inventoryFormat,
        'version': 1,
        'entries': entries,
      }),
    );
    if (inventory.length > _maxIntegrityBytes) {
      throw const FormatException(
        'The backup integrity manifest exceeds its size limit.',
      );
    }
    final encrypted = await _engine.encryptPayload(inventory, context: context);
    if (encrypted.length > _maxIntegrityBytes) {
      throw const FormatException(
        'The encrypted backup integrity manifest exceeds its size limit.',
      );
    }
    await File(
      '${staging.path}/$_integrityFileName',
    ).writeAsBytes(encrypted, flush: true);
  }

  /// Canonical JSON for the manifest MAC. Map keys are sorted recursively so
  /// the writer and the reader never depend on JSON object ordering.
  static String _canonicalJson(Object? value) {
    Object? normalize(Object? item) {
      if (item is Map) {
        final keys = item.keys.map((key) => key.toString()).toList()..sort();
        return {for (final key in keys) key: normalize(item[key])};
      }
      if (item is List) return item.map(normalize).toList();
      return item;
    }

    return jsonEncode(normalize(value));
  }

  static String _manifestId() => const Uuid().v4();

  /// The PIN verifier is optional backup metadata. A damaged platform secure
  /// store must not prevent the encrypted data backup from being created.
  Future<String?> _readPinHashForBackup() async {
    try {
      return await _secureStore.read(_pinHashStoreKey);
    } catch (error, stack) {
      AppLogger().warning(
        'BackupManager: could not read the PIN verifier; creating backup without it',
        category: LogCategory.backup,
        error: error,
        stack: stack,
      );
      return null;
    }
  }

  Future<void> _addManifestMac(
    Map<String, dynamic> manifest, {
    List<int>? key,
  }) async {
    final byteKey = key == null ? null : List<int>.from(key);
    final payload = Map<String, dynamic>.from(manifest)..remove('mac');
    final tag = byteKey == null
        ? await _engine.backupManifestMac(utf8.encode(_canonicalJson(payload)))
        : await _engine.backupManifestMacWithKey(
            byteKey,
            utf8.encode(_canonicalJson(payload)),
          );
    manifest['mac'] = base64UrlEncode(tag);
  }

  Future<bool> _verifyManifestMac(
    Map<String, dynamic> manifest, {
    List<int>? key,
  }) async {
    final raw = manifest['mac'];
    if (raw is! String || raw.isEmpty) return false;
    final payload = Map<String, dynamic>.from(manifest)..remove('mac');
    final byteKey = key == null ? null : List<int>.from(key);
    final expected = byteKey == null
        ? await _engine.backupManifestMac(utf8.encode(_canonicalJson(payload)))
        : await _engine.backupManifestMacWithKey(
            byteKey,
            utf8.encode(_canonicalJson(payload)),
          );
    try {
      final actual = base64Url.decode(raw);
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) {
        diff |= actual[i] ^ expected[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }

  /// Creates a same-install recovery archive. Each entry is already encrypted
  /// by StorageEngine, and the outer ZIP is encrypted with the device key too.
  Future<String> createInternalBackup({bool force = false}) =>
      _exclusive(() => _createInternalBackup(force: force));

  Future<String> _createInternalBackup({required bool force}) async {
    AppLogger().info(
      'BackupManager: starting internal backup',
      category: LogCategory.backup,
    );
    final backupsDir = await _engine.getBackupsPath();
    final todayPrefix = _datePrefix();
    final existing = await _listBackups(backupsDir);
    if (!force) {
      final todays = existing
          .where((name) => name.startsWith('backup_$todayPrefix'))
          .toList();
      if (todays.isNotEmpty) {
        final todaysPath =
            '$backupsDir${Platform.pathSeparator}${todays.first}';
        // A zero-byte or truncated leftover must not block today's only
        // recovery point. Larger but corrupt files are caught on restore;
        // recreating here covers the common interrupted-write case.
        var usable = false;
        try {
          usable = await File(todaysPath).length() > 0;
        } on FileSystemException {
          usable = false;
        }
        if (usable) {
          AppLogger().info(
            'BackupManager: backup for today already exists, skipping',
            category: LogCategory.backup,
          );
          return todaysPath;
        }
        await _engine.deleteFile('${StorageConfig.backupsDir}/${todays.first}');
      }
    }

    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final fileName = 'backup_$timestamp.zip';
    final tempDir = await _temporaryDirectoryProvider();
    final stagingDir = Directory(
      '${tempDir.path}/sgi_backup_staging_${DateTime.now().microsecondsSinceEpoch}',
    );
    final tempZipPath =
        '${tempDir.path}/sgi_internal_backup_${DateTime.now().microsecondsSinceEpoch}.zip';
    await stagingDir.create(recursive: true);
    try {
      await _copyToStaging(stagingDir);
      await _writeEncryptedIntegrityManifest(
        stagingDir,
        context: _internalInventoryContext,
      );
      final pinHash = await _readPinHashForBackup();
      final secureValues = <String, String>{_pinHashStoreKey: ?pinHash};
      final encryptedSecureValues = await _engine.encryptPayload(
        utf8.encode(jsonEncode(secureValues)),
        context: _internalSecureValuesContext,
      );
      final internalManifest = <String, dynamic>{
        'format': _internalBackupFormat,
        'version': 3,
        'manifestId': _manifestId(),
        'integrityFile': _integrityFileName,
        'secureValuesCiphertext': base64Encode(encryptedSecureValues),
      };
      await _addManifestMac(internalManifest);
      await File(
        '${stagingDir.path}/$_internalManifestFileName',
      ).writeAsString(jsonEncode(internalManifest), flush: true);
      await _createZipFile(stagingDir, tempZipPath);
      await _engine.importFile(
        File(tempZipPath),
        '${StorageConfig.backupsDir}/$fileName',
      );
    } finally {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
      final tempZip = File(tempZipPath);
      if (await tempZip.exists()) await tempZip.delete();
    }

    await _retainLastBackups(backupsDir);
    final zipPath = '$backupsDir${Platform.pathSeparator}$fileName';
    AppLogger().info(
      'BackupManager: encrypted internal backup created',
      category: LogCategory.backup,
    );
    return zipPath;
  }

  /// Creates a portable archive. Data files remain encrypted in the archive;
  /// only the local data key is wrapped with the user's passphrase.
  Future<String> createExportableBackup({required String passphrase}) =>
      _exclusive(() => _createExportableBackup(passphrase: passphrase));

  Future<String> _createExportableBackup({required String passphrase}) async {
    final passphraseCharacters = BackupPassphrasePolicy.characterCount(
      passphrase,
    );
    if (passphraseCharacters < BackupPassphrasePolicy.minimumCharacters) {
      throw ArgumentError.value(
        passphraseCharacters,
        'passphrase.characters',
        'Backup passphrases must contain at least 12 characters.',
      );
    }
    final tempDir = await _temporaryDirectoryProvider();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final stagingDir = Directory(
      '${tempDir.path}/sgi_export_staging_${DateTime.now().microsecondsSinceEpoch}',
    );
    final zipPath = '${tempDir.path}/sgi_backup_$timestamp.zip';
    await stagingDir.create(recursive: true);
    try {
      await _copyToStaging(stagingDir);
      await _writeEncryptedIntegrityManifest(
        stagingDir,
        context: _portableInventoryContext,
      );
      final pinHash = await _readPinHashForBackup();
      final secureValues = <String, String>{_pinHashStoreKey: ?pinHash};
      final manifest = <String, dynamic>{
        'format': _backupFormat,
        'version': _backupFormatVersion,
        'manifestId': _manifestId(),
        'integrityFile': _integrityFileName,
        'keyEnvelope': await _engine.wrapKeyForBackup(
          passphrase,
          secureValues: secureValues,
        ),
      };
      await _addManifestMac(manifest);
      await File(
        '${stagingDir.path}/$_manifestFileName',
      ).writeAsString(jsonEncode(manifest), flush: true);
      await _createZipFile(stagingDir, zipPath);
    } finally {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    }
    AppLogger().info(
      'BackupManager: password-protected export created',
      category: LogCategory.backup,
    );
    return zipPath;
  }

  /// Opens the platform picker, previews the selected archive and lets the
  /// caller confirm it before replacing data. Portable archives additionally
  /// request a passphrase through [requestPassphrase]. Returns false if the user
  /// cancels.
  Future<bool> restoreFromFile({
    required Future<String?> Function() requestPassphrase,
    Future<bool> Function(String path, BackupPreview? preview)? confirmRestore,
    Future<void> Function()? beforeRestore,
  }) async {
    final pickedFile = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (pickedFile == null) return false;
    final path = pickedFile.path;
    if (path == null) return false;

    BackupPreview? preview;
    try {
      preview = await previewBackup(path);
    } catch (error, stack) {
      // Old plaintext archives are still restorable but cannot be previewed.
      // The confirmation stays available and restore validates the archive.
      AppLogger().warning(
        'Could not preview the selected backup file',
        category: LogCategory.backup,
        error: error,
        stack: stack,
      );
    }
    if (confirmRestore != null && !await confirmRestore(path, preview)) {
      return false;
    }

    final needsPassphrase =
        preview?.requiresPassphrase ?? await _requiresPassphrase(path);
    final passphrase = needsPassphrase ? await requestPassphrase() : null;
    if (needsPassphrase && passphrase == null) return false;
    // Callers persist provider state that may have changed while the picker
    // or passphrase dialog was open. Flush it at the last possible moment.
    if (beforeRestore != null) await beforeRestore();
    await restoreFromZip(path, passphrase: passphrase);
    return true;
  }

  Future<bool> _requiresPassphrase(String zipPath) async {
    final decoded = await _readArchive(zipPath);
    try {
      return _manifestFromArchive(decoded.archive) != null;
    } finally {
      await decoded.close();
    }
  }

  /// Restores old plaintext ZIPs, same-install internal backups and portable
  /// encrypted backups. Restored bytes are always re-encrypted with this
  /// installation's current key before being written to app storage.
  Future<void> restoreFromZip(String zipPath, {String? passphrase}) =>
      _exclusive(() => _restoreFromZip(zipPath, passphrase: passphrase));

  Future<void> _restoreFromZip(String zipPath, {String? passphrase}) async {
    final keyRecoveryMode = !_engine.isEncryptionReady;
    final decodedArchive = await _readArchive(zipPath);
    try {
      final archive = decodedArchive.archive;
      final manifest = _manifestFromArchive(archive);
      final hasInternalManifest = archive.files.any(
        (file) => file.isFile && file.name == _internalManifestFileName,
      );
      if (manifest != null && hasInternalManifest) {
        throw const FormatException(
          'The archive contains conflicting backup manifests.',
        );
      }
      if (hasInternalManifest && !decodedArchive.wasEncryptedAtRest) {
        throw const FormatException(
          'An internal backup must be encrypted with the local device key.',
        );
      }

      List<int>? sourceKey;
      var restoredSecureValues = <String, String>{};
      var hasSecureValueManifest = false;
      _InternalBackupManifest? internalManifest;

      if (manifest != null) {
        if (!BackupPassphrasePolicy.isProvidedForRestore(passphrase)) {
          throw const BackupPassphraseRequiredException();
        }
        final restorePassphrase = passphrase!;
        final envelope = manifest['keyEnvelope'];
        if (envelope is! Map) {
          throw const FormatException('Backup key envelope is missing.');
        }
        final keyEnvelope = Map<String, dynamic>.from(envelope);
        sourceKey = await _engine.unwrapBackupKey(
          keyEnvelope,
          restorePassphrase,
        );
        if (manifest['version'] == 3 &&
            !await _verifyManifestMac(manifest, key: sourceKey)) {
          throw const FormatException(
            'The portable backup manifest is not authentic.',
          );
        }
        restoredSecureValues = await _engine.unwrapBackupSecureValues(
          keyEnvelope,
          restorePassphrase,
        );
        hasSecureValueManifest = true;
      } else if (decodedArchive.wasEncryptedAtRest) {
        internalManifest = await _internalManifestFromArchive(archive);
        if (internalManifest != null) {
          restoredSecureValues = internalManifest.secureValues;
          hasSecureValueManifest = true;
        }
      }
      if (keyRecoveryMode && (manifest == null || sourceKey == null)) {
        throw const FormatException(
          'A password-protected portable backup is required to recover the local key.',
        );
      }

      final portableVersion = manifest?['version'] as int?;
      final hasAuthenticatedInventory =
          (portableVersion ?? 0) >= 2 || (internalManifest?.version ?? 0) >= 2;
      final expectedInventory = hasAuthenticatedInventory
          ? await _readIntegrityManifest(
              archive,
              context: (portableVersion ?? 0) >= 2
                  ? _portableInventoryContext
                  : _internalInventoryContext,
              key: (portableVersion ?? 0) >= 2 ? sourceKey : null,
            )
          : null;

      final previousPinHash = await _secureStore.read(_pinHashStoreKey);

      // Stage every entry first. Authentication, limits and decryption all run
      // before the current store is touched; a failure discards the staging tree
      // and leaves the old data byte-for-byte intact. Entries are decompressed
      // one at a time so a full backup is never held in memory at once.
      var commitStarted = false;
      try {
        await _engine.beginRestoreTransaction();
        final seenPaths = <String>{};
        var expandedBytes = 0;
        var entryCount = 0;
        for (final file in archive.files) {
          if (file.isSymbolicLink) {
            throw const FormatException(
              'Symbolic links are not allowed in backups.',
            );
          }
          if (!file.isFile ||
              file.name == _manifestFileName ||
              file.name == _internalManifestFileName ||
              file.name == _integrityFileName) {
            continue;
          }
          final relativePath = _safeArchivePath(file.name);
          if (!_backupDirectories.contains(relativePath.split('/').first)) {
            throw FormatException('Unexpected backup entry: $relativePath');
          }
          if (!seenPaths.add(relativePath.toLowerCase())) {
            throw FormatException('Duplicate backup entry: $relativePath');
          }
          if (file.size < 0 || file.size > _maxArchiveEntryBytes) {
            throw const FormatException(
              'A ZIP entry exceeds the 65 MiB file limit.',
            );
          }
          if (expandedBytes > _maxArchiveExpandedBytes - file.size) {
            throw const FormatException(
              'ZIP contents exceed the 128 MiB expanded-data limit.',
            );
          }
          final bytes = _fileBytesBounded(file, _maxArchiveEntryBytes);
          expandedBytes += bytes.length;
          if (expandedBytes > _maxArchiveExpandedBytes) {
            throw const FormatException(
              'ZIP contents exceed the 128 MiB expanded-data limit.',
            );
          }
          entryCount++;

          final encrypted = _engine.isEncryptedPayload(bytes);
          // v1 portable and internal backups carry a (non-inventory) manifest,
          // so encrypted entries without any manifest are an orphaned archive.
          if (encrypted &&
              manifest == null &&
              internalManifest == null &&
              !decodedArchive.wasEncryptedAtRest) {
            throw const FormatException(
              'Encrypted backup data is missing its authenticated manifest.',
            );
          }
          if (!encrypted && manifest != null) {
            throw const FormatException(
              'The encrypted backup contains a plaintext data file.',
            );
          }
          if (encrypted &&
              _engine.isPathBoundPayload(bytes) &&
              !hasAuthenticatedInventory) {
            throw const FormatException(
              'Path-bound backup data requires its authenticated v2 manifest.',
            );
          }
          if (expectedInventory != null) {
            final expected = expectedInventory.remove(relativePath);
            if (expected == null || expected.size != bytes.length) {
              throw const FormatException(
                'The backup entry inventory does not match the archive.',
              );
            }
            final digest = base64UrlEncode((await Sha256().hash(bytes)).bytes);
            if (digest != expected.digest) {
              throw const FormatException(
                'A backup entry does not match its authenticated digest.',
              );
            }
          }

          if (encrypted) {
            await _engine.stageRestoreEncryptedBytes(
              relativePath,
              bytes,
              sourceKey: sourceKey,
              destinationKey: keyRecoveryMode ? sourceKey : null,
            );
          } else if (keyRecoveryMode) {
            await _engine.stageRestoreFileWithKey(
              relativePath,
              bytes,
              sourceKey!,
            );
          } else {
            await _engine.stageRestoreFile(relativePath, bytes);
          }
        }
        if (entryCount == 0) {
          throw const FormatException('The selected backup contains no data.');
        }
        if (expectedInventory != null && expectedInventory.isNotEmpty) {
          throw const FormatException(
            'The backup entry inventory does not match the archive.',
          );
        }

        final hasStoredPinVerifier =
            hasSecureValueManifest &&
            restoredSecureValues[_pinHashStoreKey] != null;
        final needsLegacyPinMigration =
            (hasSecureValueManifest && !hasStoredPinVerifier) ||
            (!hasSecureValueManifest && !decodedArchive.wasEncryptedAtRest);

        // The staged tree is complete and authenticated. In key-recovery mode
        // write the commit intent first so a crash after the secure-store key
        // replacement still resumes the swap; a crash before activation
        // discards the staged copy and leaves the old store readable.
        if (keyRecoveryMode) {
          final recoveredKey = sourceKey!;
          await _engine.writeKeyRecoveryRestoreCommit(
            destinationKey: recoveredKey,
          );
          await _engine.activateRecoveredEncryptionKey(recoveredKey);
        }

        commitStarted = true;
        await _engine.commitRestoreTransaction();

        // The restore deletes the old root marker because it may be encrypted
        // with the previous key. Write a fresh one now; if this fails, the next
        // startup sees no marker and rebuilds it from the active key.
        try {
          await _engine.rewriteFormatMarker();
        } catch (error, stack) {
          AppLogger().warning(
            'Backup restore completed but the storage format marker could not be rewritten',
            category: LogCategory.backup,
            error: error,
            stack: stack,
          );
        }

        // Secure storage is outside the restored directories and cannot join
        // their transaction. Write the verifier only after the data commit:
        // if the process dies here, the old PIN still opens the new settings
        // instead of leaving a lock whose verifier belongs to another backup.
        if (hasStoredPinVerifier) {
          try {
            await _restoreSecureValues(restoredSecureValues);
          } catch (error, stack) {
            AppLogger().warning(
              'Backup restore completed but the restored PIN verifier could not be applied',
              category: LogCategory.backup,
              error: error,
              stack: stack,
            );
          }
        }

        // Legacy archives keep the PIN hash inside settings, which is only
        // readable after the swap. A failure here must not turn a committed
        // restore into "restore failed": the documents are already the new ones.
        if (needsLegacyPinMigration) {
          try {
            await _migrateLegacyPinSetting();
          } catch (error, stack) {
            AppLogger().warning(
              'Backup restore completed but the legacy PIN metadata could not be migrated',
              category: LogCategory.backup,
              error: error,
              stack: stack,
            );
          }
        }
      } catch (error, stack) {
        AppLogger().error(
          commitStarted
              ? 'Backup restore failed while committing; startup will resume it'
              : 'Backup restore failed; the current store was left untouched',
          category: LogCategory.backup,
          error: error,
          stack: stack,
        );
        if (!commitStarted) {
          try {
            await _engine.abortRestoreTransaction();
          } catch (abortError, abortStack) {
            AppLogger().error(
              'Could not discard the staged restore',
              category: LogCategory.backup,
              error: abortError,
              stack: abortStack,
            );
          }
        }
        // Only undo the PIN verifier when the store was never swapped. Once the
        // commit has started the restored settings may already be the source of
        // truth: deleting their verifier would leave "lock enabled" with no way
        // to unlock. The previous verifier is still a valid unlock for the
        // settings that remain, so restore it when one exists.
        if (!commitStarted || previousPinHash != null) {
          try {
            if (previousPinHash == null) {
              await _secureStore.delete(_pinHashStoreKey);
            } else {
              await _secureStore.write(_pinHashStoreKey, previousPinHash);
            }
          } catch (secureStoreError, secureStoreStack) {
            AppLogger().error(
              'Could not restore the previous PIN verifier after a failed backup restore',
              category: LogCategory.backup,
              error: secureStoreError,
              stack: secureStoreStack,
            );
          }
        }
        rethrow;
      }
      AppLogger().info(
        'BackupManager: restore completed successfully',
        category: LogCategory.backup,
      );
    } finally {
      await decodedArchive.close();
    }
  }

  Future<void> _restoreSecureValues(Map<String, String> values) async {
    final pinHash = values[_pinHashStoreKey];
    if (pinHash == null) {
      await _secureStore.delete(_pinHashStoreKey);
      await _disablePinLockWithoutVerifier();
      return;
    }
    if (pinHash.isEmpty || pinHash.length > 512) {
      throw const FormatException('Invalid PIN verifier in backup metadata.');
    }
    await _secureStore.write(_pinHashStoreKey, pinHash);
  }

  Future<void> _migrateLegacyPinSetting() async {
    final settings = await _readRestoredSettings();
    if (settings == null) {
      await _secureStore.delete(_pinHashStoreKey);
      return;
    }
    final legacyHash = settings['pin_hash'];
    if (legacyHash is String && legacyHash.isNotEmpty) {
      await _secureStore.write(_pinHashStoreKey, legacyHash);
      settings.remove('pin_hash');
      await _writeRestoredSettings(settings);
      return;
    }
    await _secureStore.delete(_pinHashStoreKey);
    await _disablePinLockWithoutVerifier(settings: settings);
  }

  Future<void> _disablePinLockWithoutVerifier({
    Map<String, dynamic>? settings,
  }) async {
    final restoredSettings = settings ?? await _readRestoredSettings();
    if (restoredSettings == null ||
        restoredSettings['pin_lock_enabled'] != true) {
      return;
    }
    restoredSettings['pin_lock_enabled'] = false;
    await _writeRestoredSettings(restoredSettings);
  }

  Future<Map<String, dynamic>?> _readRestoredSettings() async {
    final json = await _engine.readString(
      '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
    );
    if (json == null) return null;
    final decoded = jsonDecode(json);
    if (decoded is! Map) {
      throw const FormatException('Invalid settings in the selected backup.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> _writeRestoredSettings(Map<String, dynamic> settings) =>
      _engine.writeString(
        '${StorageConfig.metadataDir}/${StorageConfig.settingsFile}',
        jsonEncode(settings),
      );

  Future<_DecodedArchive> _readArchive(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const FormatException('The selected backup file does not exist.');
    }
    final storedLength = await file.length();
    if (storedLength > _maxStoredArchiveBytes) {
      throw const FormatException(
        'The selected backup exceeds the 128 MiB archive-size limit.',
      );
    }

    // Read only a header to decide whether the outer layer is encrypted. A
    // decrypted internal backup goes to a temporary file and is consumed by a
    // streaming ZIP reader, so the whole archive is never held in RAM twice.
    final prefix = await _readPrefix(file, 64);
    final encryptedAtRest = _engine.isEncryptedPayload(prefix);
    File archiveFile = file;
    File? temporaryFile;
    try {
      if (encryptedAtRest) {
        final tempDir = await _temporaryDirectoryProvider();
        temporaryFile = File(
          '${tempDir.path}/sgi_restore_archive_${DateTime.now().microsecondsSinceEpoch}.zip',
        );
        await _engine.decryptExternalFileTo(
          file,
          temporaryFile,
          context: _engine.contextForFilePath(path),
        );
        archiveFile = temporaryFile;
      }
      final archiveLength = await archiveFile.length();
      if (archiveLength > _maxArchiveBytes) {
        throw const FormatException(
          'The ZIP archive exceeds the 128 MiB size limit.',
        );
      }
      final entryCount = await _validateArchiveFile(archiveFile);
      final input = InputFileStream(archiveFile.path);
      try {
        final archive = ZipDecoder().decodeBuffer(input);
        if (archive.files.length != entryCount) {
          throw const FormatException('The ZIP directory is inconsistent.');
        }
        return _DecodedArchive(
          archive,
          encryptedAtRest,
          input: input,
          temporaryFile: temporaryFile,
        );
      } catch (_) {
        await input.close();
        rethrow;
      }
    } catch (_) {
      try {
        if (temporaryFile != null && await temporaryFile.exists()) {
          await temporaryFile.delete();
        }
      } catch (_) {
        // Leave the temp file for the startup sweep; preserve the real error.
      }
      rethrow;
    }
  }

  Future<Uint8List> _readPrefix(File file, int maximumBytes) async {
    final handle = await file.open();
    try {
      return await handle.read(maximumBytes);
    } finally {
      await handle.close();
    }
  }

  /// Validates an archive from disk with bounded random reads. The full ZIP is
  /// never materialised just to check its directory and local headers.
  Future<int> _validateArchiveFile(File file) async {
    final input = InputFileStream(file.path);
    try {
      return _validateZipStream(input);
    } finally {
      await input.close();
    }
  }

  int _validateZipStream(InputFileStream input) {
    final fileLength = input.length;
    if (fileLength < _zipEocdMinBytes) {
      throw const FormatException(
        'The selected file is not a valid ZIP archive.',
      );
    }
    int u16At(int offset) {
      if (offset < 0 || offset + 2 > fileLength) {
        throw const FormatException('ZIP data has invalid bounds.');
      }
      input.position = offset;
      return input.readUint16();
    }

    int u32At(int offset) {
      if (offset < 0 || offset + 4 > fileLength) {
        throw const FormatException('ZIP data has invalid bounds.');
      }
      input.position = offset;
      return input.readUint32();
    }

    Uint8List bytesAt(int offset, int length) {
      if (offset < 0 || length < 0 || offset + length > fileLength) {
        throw const FormatException('ZIP data has invalid bounds.');
      }
      input.position = offset;
      return input.readBytes(length).toUint8List();
    }

    final tailLength = min(fileLength, _zipEocdMinBytes + _zipMaxCommentBytes);
    final tailOffset = fileLength - tailLength;
    final tail = bytesAt(tailOffset, tailLength);
    var eocdOffset = -1;
    for (var index = tail.length - _zipEocdMinBytes; index >= 0; index--) {
      if (_zipUint32(tail, index) != _zipEocdSignature) continue;
      final commentLength = _zipUint16(tail, index + 20);
      if (index + _zipEocdMinBytes + commentLength == tail.length) {
        eocdOffset = tailOffset + index;
        break;
      }
    }
    if (eocdOffset < 0) {
      throw const FormatException(
        'The ZIP end-of-directory record is missing.',
      );
    }

    final diskNumber = u16At(eocdOffset + 4);
    final directoryDisk = u16At(eocdOffset + 6);
    final entriesOnDisk = u16At(eocdOffset + 8);
    final entryCount = u16At(eocdOffset + 10);
    final directorySize = u32At(eocdOffset + 12);
    final directoryOffset = u32At(eocdOffset + 16);
    final hasZip64Locator =
        eocdOffset >= 20 && u32At(eocdOffset - 20) == _zipZip64LocatorSignature;
    if (hasZip64Locator ||
        diskNumber != 0 ||
        directoryDisk != 0 ||
        entriesOnDisk != entryCount ||
        entryCount == 0xffff ||
        directorySize == _zipZip64Sentinel ||
        directoryOffset == _zipZip64Sentinel) {
      throw const FormatException(
        'Multi-disk and ZIP64 backups are not supported.',
      );
    }
    if (entryCount > _maxArchiveEntryCount ||
        directorySize > _maxCentralDirectoryBytes) {
      throw const FormatException(
        'The ZIP directory exceeds supported limits.',
      );
    }
    final directoryEnd = directoryOffset + directorySize;
    if (directoryEnd > eocdOffset || directoryEnd > fileLength) {
      throw const FormatException('The ZIP directory has invalid bounds.');
    }
    final directory = bytesAt(directoryOffset, directorySize);

    var cursor = 0;
    var declaredExpandedBytes = 0;
    for (var index = 0; index < entryCount; index++) {
      if (cursor + 46 > directory.length ||
          _zipUint32(directory, cursor) != _zipCentralFileSignature) {
        throw const FormatException('The ZIP directory entry is malformed.');
      }
      final creator = _zipUint16(directory, cursor + 4) >> 8;
      final flags = _zipUint16(directory, cursor + 8);
      final expandedSize = _zipUint32(directory, cursor + 24);
      final nameLength = _zipUint16(directory, cursor + 28);
      final extraLength = _zipUint16(directory, cursor + 30);
      final commentLength = _zipUint16(directory, cursor + 32);
      final startDisk = _zipUint16(directory, cursor + 34);
      final externalAttributes = _zipUint32(directory, cursor + 38);
      final compressedSize = _zipUint32(directory, cursor + 20);
      final localHeaderOffset = _zipUint32(directory, cursor + 42);
      if ((flags & 0x0041) != 0 ||
          startDisk != 0 ||
          expandedSize == _zipZip64Sentinel ||
          compressedSize == _zipZip64Sentinel ||
          localHeaderOffset == _zipZip64Sentinel) {
        throw const FormatException(
          'Encrypted, multi-disk and ZIP64 entries are not supported.',
        );
      }
      if (nameLength == 0) {
        throw const FormatException('A ZIP entry has no file name.');
      }
      final unixMode = externalAttributes >> 16;
      if (creator == 3 && (unixMode & 0xf000) == 0xa000) {
        throw const FormatException(
          'Symbolic links are not allowed in backups.',
        );
      }
      if (expandedSize > _maxArchiveEntryBytes ||
          declaredExpandedBytes > _maxArchiveExpandedBytes - expandedSize) {
        throw const FormatException(
          'ZIP contents exceed the configured per-file or total size limit.',
        );
      }
      declaredExpandedBytes += expandedSize;
      final next = cursor + 46 + nameLength + extraLength + commentLength;
      if (next > directory.length ||
          localHeaderOffset >= directoryOffset ||
          localHeaderOffset + 30 > directoryOffset) {
        throw const FormatException(
          'A ZIP entry has invalid directory bounds.',
        );
      }
      final local = bytesAt(localHeaderOffset, 30);
      if (_zipUint32(local, 0) != _zipLocalFileSignature) {
        throw const FormatException('A ZIP entry has an invalid local header.');
      }
      final localFlags = _zipUint16(local, 6);
      final localCompressionMethod = _zipUint16(local, 8);
      final localNameLength = _zipUint16(local, 26);
      final localExtraLength = _zipUint16(local, 28);
      if (localFlags != flags ||
          localCompressionMethod != _zipUint16(directory, cursor + 10) ||
          localNameLength != nameLength) {
        throw const FormatException('ZIP local and central headers differ.');
      }
      final localName = bytesAt(localHeaderOffset + 30, nameLength);
      final centralName = directory.sublist(
        cursor + 46,
        cursor + 46 + nameLength,
      );
      if (!_sameBytes(localName, centralName)) {
        throw const FormatException('ZIP local and central file names differ.');
      }
      final localDataOffset =
          localHeaderOffset + 30 + nameLength + localExtraLength;
      if (localDataOffset > directoryOffset ||
          compressedSize > directoryOffset - localDataOffset) {
        throw const FormatException('ZIP file data overlaps its directory.');
      }
      cursor = next;
    }
    if (cursor != directory.length) {
      throw const FormatException('The ZIP directory length is inconsistent.');
    }
    return entryCount;
  }

  bool _sameBytes(List<int> first, List<int> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }

  int _zipUint16(Uint8List bytes, int offset) =>
      bytes[offset] | (bytes[offset + 1] << 8);

  int _zipUint32(Uint8List bytes, int offset) =>
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);

  Future<_InternalBackupManifest?> _internalManifestFromArchive(
    Archive archive,
  ) async {
    final manifests = archive.files
        .where((file) => file.isFile && file.name == _internalManifestFileName)
        .toList();
    if (manifests.length > 1) {
      throw const FormatException('Duplicate internal backup manifests.');
    }
    if (manifests.isEmpty) return null;

    final decoded = jsonDecode(
      utf8.decode(_fileBytesBounded(manifests.single, _maxManifestBytes)),
    );
    if (decoded is! Map ||
        decoded['format'] != _internalBackupFormat ||
        decoded['version'] is! int ||
        !const [1, 2, 3].contains(decoded['version']) ||
        decoded['secureValuesCiphertext'] is! String ||
        ((decoded['version'] as int) >= 2 &&
            decoded['integrityFile'] != _integrityFileName)) {
      throw const FormatException('Invalid internal backup manifest.');
    }
    if (decoded['version'] == 3) {
      if (decoded['manifestId'] is! String ||
          decoded['mac'] is! String ||
          (_engine.isEncryptionReady &&
              !await _verifyManifestMac(Map<String, dynamic>.from(decoded)))) {
        throw const FormatException(
          'The internal backup manifest is not authentic.',
        );
      }
    }
    final encryptedMetadata = base64Decode(
      decoded['secureValuesCiphertext'] as String,
    );
    // SGIENC03-era metadata is context-bound; pre-v3 manifests carry the
    // legacy generic payload, which authenticates without a context.
    final metadataContext = _engine.isPathBoundPayload(encryptedMetadata)
        ? _internalSecureValuesContext
        : null;
    final clearMetadata = await _engine.decryptPayload(
      encryptedMetadata,
      context: metadataContext,
    );
    final values = jsonDecode(utf8.decode(clearMetadata));
    if (values is! Map) {
      throw const FormatException('Invalid internal backup metadata.');
    }
    final secureValues = <String, String>{};
    for (final entry in values.entries) {
      if (entry.key is! String || entry.value is! String) {
        throw const FormatException('Invalid internal backup metadata.');
      }
      secureValues[entry.key as String] = entry.value as String;
    }
    return _InternalBackupManifest(
      version: decoded['version'] as int,
      secureValues: secureValues,
    );
  }

  Map<String, dynamic>? _manifestFromArchive(Archive archive) {
    final manifests = archive.files
        .where((file) => file.isFile && file.name == _manifestFileName)
        .toList();
    if (manifests.length > 1) {
      throw const FormatException('Duplicate portable backup manifests.');
    }
    if (manifests.isEmpty) return null;

    final decoded = jsonDecode(
      utf8.decode(_fileBytesBounded(manifests.single, _maxManifestBytes)),
    );
    if (decoded is! Map) {
      throw const FormatException('Invalid encrypted backup manifest.');
    }
    final manifest = Map<String, dynamic>.from(decoded);
    final version = manifest['version'];
    if (manifest['format'] != _backupFormat ||
        version is! int ||
        version < 1 ||
        version > _backupFormatVersion ||
        (version >= 2 && manifest['integrityFile'] != _integrityFileName) ||
        (version == 3 &&
            (manifest['manifestId'] is! String ||
                manifest['mac'] is! String))) {
      throw const FormatException('Unsupported encrypted backup format.');
    }
    return manifest;
  }

  Future<Map<String, _InventoryEntry>> _readIntegrityManifest(
    Archive archive, {
    required String context,
    List<int>? key,
  }) async {
    final manifests = archive.files
        .where((file) => file.isFile && file.name == _integrityFileName)
        .toList();
    if (manifests.length != 1) {
      throw const FormatException(
        'The backup is missing its authenticated integrity manifest.',
      );
    }
    final encryptedInventory = _fileBytesBounded(
      manifests.single,
      _maxIntegrityBytes,
    );
    final clearInventory = key == null
        ? await _engine.decryptPayload(encryptedInventory, context: context)
        : await _engine.decryptPayloadWithKey(
            encryptedInventory,
            key,
            context: context,
          );
    if (clearInventory.length > _maxIntegrityBytes) {
      throw const FormatException(
        'The backup integrity manifest is too large.',
      );
    }
    final decoded = jsonDecode(utf8.decode(clearInventory));
    if (decoded is! Map ||
        decoded['format'] != _inventoryFormat ||
        decoded['version'] is! int ||
        decoded['version'] != 1 ||
        decoded['entries'] is! List) {
      throw const FormatException('The backup integrity manifest is invalid.');
    }

    final rawEntries = decoded['entries'] as List;
    final dataFileCount = archive.files
        .where(
          (file) =>
              file.isFile &&
              file.name != _manifestFileName &&
              file.name != _internalManifestFileName &&
              file.name != _integrityFileName,
        )
        .length;
    if (rawEntries.length != dataFileCount ||
        rawEntries.length > _maxArchiveEntryCount) {
      throw const FormatException(
        'The backup entry inventory does not match the archive.',
      );
    }

    final expected = <String, _InventoryEntry>{};
    final seenPaths = <String>{};
    for (final rawEntry in rawEntries) {
      if (rawEntry is! Map) {
        throw const FormatException('Invalid backup integrity entry.');
      }
      final entry = Map<String, dynamic>.from(rawEntry);
      final rawPath = entry['path'];
      final size = entry['size'];
      final expectedDigest = entry['sha256'];
      if (rawPath is! String ||
          size is! int ||
          size < 0 ||
          expectedDigest is! String) {
        throw const FormatException('Invalid backup integrity entry.');
      }
      final relativePath = _safeArchivePath(rawPath);
      if (relativePath != rawPath ||
          !seenPaths.add(relativePath.toLowerCase())) {
        throw const FormatException(
          'Duplicate or non-canonical path in backup integrity manifest.',
        );
      }
      final expectedHashBytes = base64Url.decode(expectedDigest);
      if (expectedHashBytes.length != 32 ||
          base64UrlEncode(expectedHashBytes) != expectedDigest) {
        throw const FormatException('Invalid backup entry digest.');
      }
      expected[relativePath] = _InventoryEntry(size, expectedDigest);
    }
    return expected;
  }

  static String _safeArchivePath(String path) {
    final normalized = path.replaceAll('\\', '/');
    if (normalized.startsWith('/') ||
        normalized.contains(':') ||
        normalized.contains('\u0000')) {
      throw FormatException('Unsafe backup path: $path');
    }
    final segments = normalized.split('/');
    if (utf8.encode(normalized).length > 4096 ||
        segments.any((segment) {
          final windowsName = segment.split('.').first.toUpperCase();
          final lowerSegment = segment.toLowerCase();
          return segment.isEmpty ||
              segment == '.' ||
              segment == '..' ||
              utf8.encode(segment).length > 255 ||
              segment.endsWith('.') ||
              segment.endsWith(' ') ||
              segment.codeUnits.any(
                (unit) =>
                    unit < 0x20 ||
                    unit == 0x7f ||
                    '<>"|?*'.codeUnits.contains(unit),
              ) ||
              reservedWindowsNames.contains(windowsName) ||
              _reservedStorageSuffixes.any(
                (suffix) => lowerSegment.endsWith(suffix),
              );
        })) {
      throw FormatException('Unsafe backup path: $path');
    }
    return segments.join('/');
  }

  Future<void> _copyToStaging(Directory staging) async {
    final rootPath = await _engine.getRootPath();
    final budget = _BackupContentBudget();
    for (final directory in _backupDirectories) {
      final source = Directory('$rootPath/$directory');
      final sourceType = await FileSystemEntity.type(
        source.path,
        followLinks: false,
      );
      if (sourceType == FileSystemEntityType.notFound) continue;
      if (sourceType != FileSystemEntityType.directory) {
        throw StateError(
          'A managed storage directory is not a regular directory.',
        );
      }
      await _copyDirectory(
        source,
        Directory('${staging.path}/$directory'),
        budget,
      );
    }
  }

  Future<void> _copyDirectory(
    Directory source,
    Directory destination,
    _BackupContentBudget budget,
  ) async {
    await destination.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      // `entity.uri.pathSegments.last` is an empty string for directories,
      // whose URI ends in '/', so derive the name from the path instead.
      final name = p.basename(entity.path);
      if (entity is File) {
        final lowerName = name.toLowerCase();
        if (_reservedStorageSuffixes.any(
          (suffix) => lowerName.endsWith(suffix),
        )) {
          throw StateError(
            'An unresolved storage recovery file prevents backup creation.',
          );
        }
        budget.add(await entity.length());
        await entity.copy('${destination.path}/$name');
      } else if (entity is Directory) {
        await _copyDirectory(
          entity,
          Directory('${destination.path}/$name'),
          budget,
        );
      } else if (entity is Link) {
        throw StateError(
          'A symbolic link prevents a complete encrypted backup.',
        );
      }
    }
  }

  /// Streams the staging directory into [zipPath] off the UI isolate. The old
  /// implementation held every entry and the whole compressed archive in
  /// memory at once.
  Future<void> _createZipFile(Directory sourceDirectory, String zipPath) async {
    final sourcePath = sourceDirectory.path;
    await Isolate.run(() async {
      final encoder = ZipFileEncoder();
      try {
        await encoder.zipDirectoryAsync(
          Directory(sourcePath),
          filename: zipPath,
          followLinks: false,
        );
      } catch (_) {
        // zipDirectoryAsync closes only on success. An open output stream makes
        // the caller's staging-directory cleanup hang on Windows.
        try {
          encoder.closeSync();
        } catch (_) {
          // The stream may already be closed.
        }
        rethrow;
      }
    });
    final length = await File(zipPath).length();
    if (length > _maxArchiveBytes) {
      await File(zipPath).delete();
      throw const FormatException(
        'The ZIP archive exceeds the 128 MiB compressed-size limit.',
      );
    }
  }

  Uint8List _fileBytesBounded(ArchiveFile file, int maximumBytes) {
    if (file.size < 0 || file.size > maximumBytes) {
      throw FormatException(
        'Backup entry exceeds its size limit: ${file.name}',
      );
    }
    final output = _BoundedArchiveOutputStream(maximumBytes);
    try {
      // `ZipDecoder` stores a lazy `FileContent` in the entry, which makes
      // `ArchiveFile.decompress` a no-op and leaves the sink empty. Releasing
      // that cached content first forces the inflater to stream from the raw
      // bytes into our capped sink instead of materializing the whole entry.
      // Pass a capped sink directly to the inflater. Do not use `file.content`
      // or `writeContent`, which can materialize a ZIP bomb before a check.
      file.clear();
      file.decompress(output);
    } on _ArchiveOutputLimitException {
      throw FormatException(
        'Backup entry exceeds its size limit: ${file.name}',
      );
    }
    if (output.length != file.size) {
      throw FormatException(
        'ZIP entry size does not match its directory: ${file.name}',
      );
    }
    return output.takeBytes();
  }

  String _datePrefix() => DateTime.now().toIso8601String().split('T').first;

  Future<List<String>> _listBackups(String backupsDir) async {
    final dir = Directory(backupsDir);
    if (await FileSystemEntity.type(dir.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      return <String>[];
    }
    final files = <String>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File &&
          entity.path.endsWith('.zip') &&
          await FileSystemEntity.type(entity.path, followLinks: false) ==
              FileSystemEntityType.file) {
        files.add(p.basename(entity.path));
      }
    }
    files.sort((first, second) => second.compareTo(first));
    return files;
  }

  Future<void> _retainLastBackups(String backupsDir) async {
    final files = await _listBackups(backupsDir);
    final sizes = <String, int>{};
    var totalBytes = 0;
    for (final name in files) {
      var size = 0;
      try {
        size = await File('$backupsDir/$name').length();
      } on FileSystemException {
        // A copy removed while the list was being read is not counted.
      }
      sizes[name] = size;
      totalBytes += size;
    }

    while (files.length > maxInternalBackups ||
        (files.length > 1 && totalBytes > maxInternalBackupBytes)) {
      final old = files.removeLast();
      final size = sizes.remove(old) ?? 0;
      final removed = await _engine.deleteFile(
        '${StorageConfig.backupsDir}/$old',
      );
      if (!removed) {
        // Keep the remaining copies and accounting intact; the next backup
        // will try again instead of looping on a file that cannot be removed.
        AppLogger().warning(
          'BackupManager: could not remove an old internal backup',
          category: LogCategory.backup,
        );
        break;
      }
      totalBytes -= size;
    }
  }
}

/// Builds the authenticated backup inventory off the UI isolate. The closure
/// receives only a path, so it is safe to send to a worker isolate.
Future<List<Map<String, Object>>> _buildBackupInventory(
  String stagingPath,
) async {
  final staging = Directory(stagingPath);
  final entries = <Map<String, Object>>[];
  final seenPaths = <String>{};
  await for (final entity in staging.list(
    recursive: true,
    followLinks: false,
  )) {
    if (entity is! File) continue;
    final relativePath = p
        .relative(entity.path, from: stagingPath)
        .split(p.separator)
        .join('/');
    if (BackupManager._safeArchivePath(relativePath) != relativePath ||
        !seenPaths.add(relativePath.toLowerCase())) {
      throw const FormatException(
        'A backup path is not unique and in canonical portable form.',
      );
    }
    final expectedSize = await entity.length();
    final sink = Sha256().newHashSink();
    var readBytes = 0;
    await for (final chunk in entity.openRead()) {
      readBytes += chunk.length;
      sink.add(chunk);
    }
    sink.close();
    if (readBytes != expectedSize) {
      throw const FileSystemException(
        'A backup entry changed while its integrity data was being created.',
      );
    }
    final digest = await sink.hash();
    entries.add(<String, Object>{
      'path': relativePath,
      'size': expectedSize,
      'sha256': base64UrlEncode(digest.bytes),
    });
  }
  return entries;
}

/// An [OutputStream] that refuses to buffer more than [_maximumBytes].
///
/// Extending the concrete stream (rather than [OutputStreamBase]) is required
/// because the zlib inflater performs LZ77 back-references through
/// [OutputStream.subset], which the abstract base does not expose.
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
      throw const FormatException('Invalid ZIP output length.');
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
    if (length > _maximumBytes - nextBytes) {
      throw _ArchiveOutputLimitException();
    }
  }

  Uint8List takeBytes() => Uint8List.fromList(getBytes());
}

class _ArchiveOutputLimitException implements Exception {}

class _InternalBackupManifest {
  const _InternalBackupManifest({
    required this.version,
    required this.secureValues,
  });

  final int version;
  final Map<String, String> secureValues;
}

class _DecodedArchive {
  const _DecodedArchive(
    this.archive,
    this.wasEncryptedAtRest, {
    required this.input,
    this.temporaryFile,
  });

  final Archive archive;
  final bool wasEncryptedAtRest;
  final InputFileStream input;
  final File? temporaryFile;

  Future<void> close() async {
    try {
      await input.close();
    } catch (_) {
      // A closed or already replaced handle must not turn a committed restore
      // into a reported failure.
    }
    final temp = temporaryFile;
    try {
      if (temp != null && await temp.exists()) await temp.delete();
    } catch (_) {
      // Temporary plaintext cleanup is best effort.
    }
  }
}

class _InventoryEntry {
  const _InventoryEntry(this.size, this.digest);

  final int size;
  final String digest;
}

class _BackupContentBudget {
  int _entryCount = 0;
  int _totalBytes = 0;

  void add(int size) {
    if (size < 0 || size > BackupManager._maxArchiveEntryBytes) {
      throw const FormatException(
        'A backup entry exceeds the 65 MiB per-file limit.',
      );
    }
    if (++_entryCount > BackupManager._maxArchiveEntryCount) {
      throw const FormatException('A backup exceeds the 10000-file limit.');
    }
    if (_totalBytes > BackupManager._maxArchiveExpandedBytes - size) {
      throw const FormatException(
        'Backup contents exceed the 128 MiB expanded-data limit.',
      );
    }
    _totalBytes += size;
  }
}

class BackupPassphraseRequiredException implements Exception {
  const BackupPassphraseRequiredException();

  @override
  String toString() => 'This backup requires its passphrase.';
}
