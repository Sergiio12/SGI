// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../utils/logging.dart';
import '../../../utils/portable_path.dart';
import '../../security/secure_data_cipher.dart';
import '../../security/secure_value_store.dart';
import '../storage_config.dart';
import '../storage_recovery_exception.dart';
import 'document_envelope.dart';

typedef UnreadableDocumentCallback = void Function(String id, Object error);

class StorageEngine {
  StorageEngine({SecureDataCipher? cipher})
    : _cipher =
          cipher ?? SecureDataCipher(secureStore: PlatformSecureValueStore());

  final SecureDataCipher _cipher;
  final Sha256 _fingerprintHash = Sha256();
  Directory? _root;
  int _temporaryFileSequence = 0;
  bool _initialized = false;
  String? _initializedRootPath;

  /// Lets the storage service drop its identity cache when a document is
  /// removed outside a bulk save (for example, moved to trash).
  void Function(String id)? onDocumentDeleted;
  static const String _replaceBackupSuffix = '.sgi-replace-backup';
  static const Set<String> _storageDirectories = <String>{
    StorageConfig.documentsDir,
    StorageConfig.attachmentsDir,
    StorageConfig.metadataDir,
    StorageConfig.backupsDir,
    StorageConfig.trashDir,
    StorageConfig.tempDir,
  };
  static final RegExp _windowsDrivePrefix = RegExp(r'^[a-zA-Z]:');
  static final RegExp _invalidPathSegmentCharacters = RegExp(
    r'[\x00-\x1f<>:"|?*]',
  );
  static const String _restoreJournalName = 'restore_transaction.json';
  static const String _formatMarkerPath = 'storage_format_v2';
  static const String _restoreStagingPrefix = 'restore_';
  static const String _restoreOldSuffix = '.sgi-restore-old';
  static final RegExp _restoreStagingName = RegExp(r'^restore_[0-9]+$');
  static const List<String> _restorableDirectories = [
    StorageConfig.documentsDir,
    StorageConfig.attachmentsDir,
    StorageConfig.metadataDir,
    StorageConfig.trashDir,
  ];

  /// Staging directory of the restore in progress, if any.
  Directory? _restoreStaging;

  /// Fingerprints of the payloads read from or written to disk during this
  /// process, keyed by document id. Saving an unchanged document becomes a
  /// no-op, which keeps bulk saves (providers persist whole lists) from
  /// rewriting every file.
  final Map<String, String> _written = {};

  bool get isEncryptionReady => _cipher.isInitialized;

  /// Drops the cached write fingerprints. Call it whenever the documents
  /// directory is replaced from the outside (backup restore) so the next
  /// save is not wrongly skipped.
  void forgetWrittenState() => _written.clear();

  Future<void> init({String? rootPath}) async {
    // AppBootstrap and the onboarding check can share one engine. Initializing
    // it twice would rescan and re-authenticate the whole store twice.
    if (_initialized &&
        (rootPath == null || rootPath == _initializedRootPath)) {
      return;
    }
    await _prepareRoot(rootPath: rootPath);
    await _initializeEncryptionAndMigrate();
    _initialized = true;
    _initializedRootPath = _root?.path;
    AppLogger().info(
      'StorageEngine initialized with encrypted local storage',
      category: LogCategory.storage,
    );
  }

  /// Prepares the data root without initializing its key. Used only by the
  /// recovery flow when ciphertext exists but the platform key is unavailable.
  Future<void> prepareRecovery({String? rootPath}) =>
      _prepareRoot(rootPath: rootPath);

  /// Loads an existing platform key for backup recovery without running the
  /// storage migration. Damaged documents or a damaged marker must not hide
  /// the same-device internal backups.
  Future<void> loadRecoveryEncryptionKey() async {
    if (_root == null) await _prepareRoot();
    await _cipher.initialize(containsEncryptedFiles: true);
  }

  Future<void> _prepareRoot({String? rootPath}) async {
    if (rootPath != null) {
      _root = Directory(rootPath);
    } else if (_root == null) {
      final appDir = await getApplicationDocumentsDirectory();
      _root = Platform.isWindows || Platform.isLinux || Platform.isMacOS
          ? await _desktopRoot(appDir)
          : Directory('${appDir.parent.path}/${StorageConfig.rootDir}');
    }
    await _ensureDirectories();
    await _prepareStorageFiles();
  }

  /// Desktop builds used to put `brain/` beside the user's Documents folder
  /// (the home directory). Keep the new per-app location, moving an existing
  /// store once so the upgrade does not look like data loss.
  Future<Directory> _desktopRoot(Directory appDir) async {
    final support = await getApplicationSupportDirectory();
    final target = Directory('${support.path}/${StorageConfig.rootDir}');
    if (await target.exists()) return target;

    final legacy = Directory('${appDir.parent.path}/${StorageConfig.rootDir}');
    if (!await legacy.exists()) return target;

    try {
      await target.parent.create(recursive: true);
      await legacy.rename(target.path);
      AppLogger().info(
        'Migrated desktop storage root to ${target.path}',
        category: LogCategory.storage,
      );
      return target;
    } on FileSystemException catch (error, stack) {
      // Renaming can fail across volumes. Keep using the old location rather
      // than making the existing data unreachable; the next launch retries.
      AppLogger().warning(
        'Could not move the desktop storage root; keeping the old location',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      return legacy;
    }
  }

  /// Removes leftovers from interrupted migrations/replacements in one walk.
  Future<void> _prepareStorageFiles() async {
    // A restore journal has to be resolved before the migration walk: a commit
    // in progress owns the managed directories and its staging contents must
    // not be mistaken for abandoned temporary files.
    await _prepareRestoreJournalCipher();
    await _recoverRestoreTransaction();
    final tempPath = Directory('${_root!.path}/${StorageConfig.tempDir}').path;
    await for (final entity in _root!.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      if (entity.path.endsWith(_replaceBackupSuffix)) {
        final originalPath = entity.path.substring(
          0,
          entity.path.length - _replaceBackupSuffix.length,
        );
        final original = File(originalPath);
        final originalType = await FileSystemEntity.type(
          original.path,
          followLinks: false,
        );
        if (originalType == FileSystemEntityType.file) {
          await entity.delete();
        } else if (originalType == FileSystemEntityType.notFound) {
          await entity.rename(original.path);
        } else {
          throw StorageRecoveryRequiredException(
            'An interrupted storage replacement has an unsafe destination.',
            path: original.path,
          );
        }
        continue;
      }

      if (entity.path.endsWith('.sgi-migration-tmp')) {
        await entity.delete();
        continue;
      }

      if (p.equals(entity.parent.path, tempPath)) {
        final name = entity.uri.pathSegments.last;
        if ((name.startsWith('f_') || name.startsWith('import_')) &&
            name.endsWith('.tmp')) {
          await entity.delete();
        }
      }
    }
  }

  String get _restoreJournalPath =>
      _fullPath('${StorageConfig.tempDir}/$_restoreJournalName');

  /// Starts a restore in an isolated directory. The current store is untouched
  /// until [commitRestoreTransaction] runs, so a failed write only discards the
  /// staged copy.
  Future<void> beginRestoreTransaction() async {
    await _recoverRestoreTransaction();
    final stagingName =
        '$_restoreStagingPrefix${DateTime.now().microsecondsSinceEpoch}';
    final staging = Directory(
      _fullPath('${StorageConfig.tempDir}/$stagingName'),
    );
    await staging.create(recursive: true);
    for (final directory in _restorableDirectories) {
      await Directory('${staging.path}/$directory').create(recursive: true);
    }
    _restoreStaging = staging;
    await _writeRestoreJournal(phase: 'staging', stagingName: stagingName);
  }

  /// Encrypts one restored file with the final path as AAD and writes it to the
  /// staging tree. Calling [commitRestoreTransaction] later moves it into place
  /// without re-encrypting.
  Future<void> stageRestoreFile(String relativePath, List<int> cleartext) =>
      _stageRestoreFile(relativePath, cleartext);

  /// Stages an entry under a key that has not been installed yet. Used while
  /// validating a portable backup so a later failure leaves the local key
  /// untouched.
  Future<void> stageRestoreFileWithKey(
    String relativePath,
    List<int> cleartext,
    List<int> key,
  ) => _stageRestoreFile(relativePath, cleartext, key: key);

  /// Re-encrypts an already encrypted backup entry into the staging tree
  /// without holding the clear text or the new ciphertext in memory.
  Future<void> stageRestoreEncryptedBytes(
    String relativePath,
    List<int> encryptedBytes, {
    List<int>? sourceKey,
    List<int>? destinationKey,
  }) async {
    final target = _restoreTarget(relativePath);
    await target.parent.create(recursive: true);
    await _cipher.transcodeBytesToFile(
      encryptedBytes,
      target,
      sourceKey: sourceKey,
      destinationKey: destinationKey,
      sourceContext: relativePath,
      destinationContext: relativePath,
    );
  }

  File _restoreTarget(String relativePath) {
    final staging = _restoreStaging;
    if (staging == null) {
      throw StateError('No restore transaction is in progress.');
    }
    _validateRelativePath(relativePath);
    if (!_restorableDirectories.contains(relativePath.split('/').first)) {
      throw ArgumentError.value(
        relativePath,
        'relativePath',
        'Restored files must live in a managed data directory.',
      );
    }
    return File('${staging.path}/$relativePath');
  }

  Future<void> _stageRestoreFile(
    String relativePath,
    List<int> cleartext, {
    List<int>? key,
  }) async {
    final target = _restoreTarget(relativePath);
    await target.parent.create(recursive: true);
    await _cipher.encryptBytesToFile(
      cleartext,
      target,
      context: relativePath,
      key: key,
    );
  }

  /// Swaps the staged directories into place. The journal is resolved by the
  /// same routine used at startup, so an interrupted commit resumes instead of
  /// leaving a half-restored store.
  Future<void> commitRestoreTransaction() async {
    final staging = _restoreStaging;
    if (staging == null) {
      throw StateError('No restore transaction is in progress.');
    }
    await _writeRestoreJournal(
      phase: 'commit',
      stagingName: p.basename(staging.path),
    );
    await _recoverRestoreTransaction();
  }

  /// Writes a durable commit intent before a key-recovery restore replaces
  /// the platform data key. Startup uses the fingerprint to finish the swap
  /// only when the new key was installed, and otherwise preserves the old
  /// store instead of locking it behind a replaced key.
  Future<void> writeKeyRecoveryRestoreCommit({
    required List<int> destinationKey,
  }) async {
    final staging = _restoreStaging;
    if (staging == null) {
      throw StateError('No restore transaction is in progress.');
    }
    final fingerprint = await _cipher.keyFingerprint(destinationKey);
    await _writeRestoreJournal(
      phase: 'commit',
      stagingName: p.basename(staging.path),
      keyFingerprint: fingerprint,
    );
  }

  Future<void> abortRestoreTransaction() async {
    _restoreStaging = null;
    final journal = File(_restoreJournalPath);
    if (await journal.exists()) await journal.delete();
    await _cleanupRestoreLeftovers();
  }

  /// The journal names the staging directory that a commit must finish. It is
  /// path-bound ciphertext from v2 onward, so a tampered journal cannot point
  /// recovery at an arbitrary directory. A v1 plaintext journal is still read
  /// once for upgrades.
  Future<void> _prepareRestoreJournalCipher() async {
    final journal = File(_restoreJournalPath);
    if (!await journal.exists()) return;
    final bytes = await journal.readAsBytes();
    if (_cipher.looksLikeEncryptedBytes(bytes)) {
      await _cipher.initialize(containsEncryptedFiles: true);
    }
  }

  Future<void> _writeRestoreJournal({
    required String phase,
    required String stagingName,
    String? keyFingerprint,
  }) async {
    final journal = File(_restoreJournalPath);
    final temporary = File('${journal.path}.tmp');
    final cleartext = utf8.encode(
      jsonEncode(<String, Object>{
        'version': _cipher.isInitialized ? 2 : 1,
        'phase': phase,
        'staging': stagingName,
        'keyFingerprint': ?keyFingerprint,
      }),
    );
    if (_cipher.isInitialized) {
      final encrypted = await _cipher.encryptBytes(
        cleartext,
        context: _restoreJournalPath,
      );
      await temporary.writeAsBytes(encrypted, flush: true);
    } else {
      // Key-recovery restores happen before the backup key is activated. There
      // is no local key to authenticate the journal with yet; the staging tree
      // itself is still authenticated with the backup key.
      await temporary.writeAsBytes(cleartext, flush: true);
    }
    await _atomicReplace(temporary, journal);
  }

  Future<void> _recoverRestoreTransaction() async {
    final journal = File(_restoreJournalPath);
    final journalType = await FileSystemEntity.type(
      journal.path,
      followLinks: false,
    );
    if (journalType == FileSystemEntityType.notFound) {
      await _cleanupRestoreLeftovers();
      return;
    }
    if (journalType != FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'The restore journal is not a regular file.',
        path: journal.path,
      );
    }

    final Object? decoded;
    final bool encryptedJournal;
    try {
      final bytes = await journal.readAsBytes();
      encryptedJournal = _cipher.looksLikeEncryptedBytes(bytes);
      final cleartext = encryptedJournal
          ? await _cipher.decryptBytes(bytes, context: _restoreJournalPath)
          : bytes;
      decoded = jsonDecode(utf8.decode(cleartext));
    } on Object {
      throw StorageRecoveryRequiredException(
        'The restore journal is damaged or not authentic.',
        path: journal.path,
      );
    }
    final version = decoded is Map ? decoded['version'] : null;
    final keyFingerprint = decoded is Map ? decoded['keyFingerprint'] : null;
    if (decoded is! Map ||
        (version != 1 && version != 2) ||
        (decoded['phase'] != 'staging' && decoded['phase'] != 'commit') ||
        decoded['staging'] is! String ||
        !_restoreStagingName.hasMatch(decoded['staging'] as String) ||
        (keyFingerprint != null &&
            (keyFingerprint is! String || keyFingerprint.isEmpty))) {
      throw StorageRecoveryRequiredException(
        'The restore journal is invalid.',
        path: journal.path,
      );
    }
    final phase = decoded['phase'] as String;
    if (phase == 'commit' && keyFingerprint is String) {
      final installedFingerprint = await _cipher.storedKeyFingerprint();
      if (installedFingerprint != keyFingerprint) {
        if (encryptedJournal) {
          throw StorageRecoveryRequiredException(
            'The restore journal belongs to a different data key.',
            path: journal.path,
          );
        }
        // Key recovery wrote the commit intent before installing the backup
        // key. If the installed key does not match, activation never happened,
        // so the old store is intact: discard the staged copy and keep it.
        final pendingStaging = Directory(
          _fullPath('${StorageConfig.tempDir}/${decoded['staging']}'),
        );
        final pendingType = await FileSystemEntity.type(
          pendingStaging.path,
          followLinks: false,
        );
        if (pendingType == FileSystemEntityType.directory) {
          await _deleteDirectoryContents(pendingStaging);
          await pendingStaging.delete();
        }
        await journal.delete();
        _restoreStaging = null;
        _written.clear();
        await _cleanupRestoreLeftovers();
        AppLogger().warning(
          'Discarded a key-recovery restore whose key was never installed',
          category: LogCategory.storage,
        );
        return;
      }
    }
    final staging = Directory(
      _fullPath('${StorageConfig.tempDir}/${decoded['staging']}'),
    );
    final stagingType = await FileSystemEntity.type(
      staging.path,
      followLinks: false,
    );
    if (stagingType != FileSystemEntityType.notFound &&
        stagingType != FileSystemEntityType.directory) {
      throw StorageRecoveryRequiredException(
        'The restore staging area is not a regular directory.',
        path: staging.path,
      );
    }

    if (phase == 'staging') {
      // Nothing was swapped yet; the current store is the good copy.
      if (stagingType == FileSystemEntityType.directory) {
        await staging.delete(recursive: true);
      }
    } else {
      for (final name in _restorableDirectories) {
        final source = Directory('${staging.path}/$name');
        final sourceType = await FileSystemEntity.type(
          source.path,
          followLinks: false,
        );
        if (sourceType == FileSystemEntityType.notFound) {
          // The rename already happened. Verify the destination survived
          // instead of deleting it and completing the loss.
          if (await FileSystemEntity.type(
                _fullPath(name),
                followLinks: false,
              ) !=
              FileSystemEntityType.directory) {
            throw StorageRecoveryRequiredException(
              'A restored storage directory is missing.',
              path: _fullPath(name),
            );
          }
          continue;
        }
        if (sourceType != FileSystemEntityType.directory) {
          throw StorageRecoveryRequiredException(
            'Staged restore data is not a regular directory.',
            path: source.path,
          );
        }
        await _installRestoredDirectory(name, source);
      }
      if (stagingType == FileSystemEntityType.directory) {
        await staging.delete(recursive: true);
      }

      // The marker is outside the restored directories and may be encrypted
      // with the previous key. Delete it now; the normal startup path writes a
      // fresh marker with the active key.
      final marker = File(_fullPath(_formatMarkerPath));
      if (await FileSystemEntity.type(marker.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        await marker.delete();
      }
    }

    await journal.delete();
    _restoreStaging = null;
    _written.clear();
    await _cleanupRestoreLeftovers();
    AppLogger().info(
      'Restore transaction ${phase == 'commit' ? 'committed' : 'discarded'}',
      category: LogCategory.storage,
    );
  }

  Future<void> _installRestoredDirectory(String name, Directory source) async {
    final destinationPath = _fullPath(name);
    final destinationType = await FileSystemEntity.type(
      destinationPath,
      followLinks: false,
    );
    final previous = Directory('$destinationPath$_restoreOldSuffix');

    if (destinationType != FileSystemEntityType.directory) {
      if (destinationType != FileSystemEntityType.notFound) {
        // A file or link where a managed directory belongs. Deleting the
        // entity itself never follows a link.
        await File(destinationPath).delete();
      }
      await source.rename(destinationPath);
      await _deleteRestoreDirectory(previous);
      return;
    }

    // Keep the old directory until the swap succeeds. Startup resolves the
    // two-directory state if the process dies between the renames.
    await _deleteRestoreDirectory(previous);
    await Directory(destinationPath).rename(previous.path);
    try {
      await source.rename(destinationPath);
    } catch (error, stack) {
      try {
        await previous.rename(destinationPath);
      } on Object {
        // Leave the old data at the suffixed path for startup recovery.
      }
      Error.throwWithStackTrace(error, stack);
    }
    await _deleteRestoreDirectory(previous);
  }

  Future<void> _deleteRestoreDirectory(Directory directory) async {
    final type = await FileSystemEntity.type(
      directory.path,
      followLinks: false,
    );
    if (type == FileSystemEntityType.notFound) return;
    if (type != FileSystemEntityType.directory) {
      await File(directory.path).delete();
      return;
    }
    await _deleteDirectoryContents(directory);
    await directory.delete();
  }

  Future<void> _cleanupRestoreLeftovers() async {
    final root = _root;
    if (root == null) return;
    await for (final entity in root.list(followLinks: false)) {
      if (!p.basename(entity.path).endsWith(_restoreOldSuffix)) continue;
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      if (type == FileSystemEntityType.directory) {
        await _deleteRestoreDirectory(Directory(entity.path));
      } else {
        await File(entity.path).delete();
      }
    }

    final tempPath = _fullPath(StorageConfig.tempDir);
    final tempType = await FileSystemEntity.type(tempPath, followLinks: false);
    if (tempType != FileSystemEntityType.directory) return;
    await for (final entity in Directory(tempPath).list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (name == '$_restoreJournalName.tmp') {
        await File(entity.path).delete();
        continue;
      }
      if (!_restoreStagingName.hasMatch(name)) continue;
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      if (type == FileSystemEntityType.directory) {
        await _deleteRestoreDirectory(Directory(entity.path));
      } else {
        await File(entity.path).delete();
      }
    }
  }

  Future<void> _ensureDirectories() async {
    final root = _root!;
    var rootType = await FileSystemEntity.type(root.path, followLinks: false);
    if (rootType == FileSystemEntityType.notFound) {
      await root.create(recursive: true);
      rootType = await FileSystemEntity.type(root.path, followLinks: false);
    }
    if (rootType != FileSystemEntityType.directory) {
      throw StorageRecoveryRequiredException(
        'The storage root is not a regular directory.',
        path: root.path,
      );
    }

    final dirs = [
      StorageConfig.documentsDir,
      StorageConfig.attachmentsDir,
      StorageConfig.metadataDir,
      StorageConfig.backupsDir,
      StorageConfig.trashDir,
      StorageConfig.tempDir,
    ];
    for (final name in dirs) {
      final directory = Directory(_fullPath(name));
      var type = await FileSystemEntity.type(
        directory.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.notFound) {
        await directory.create(recursive: true);
        type = await FileSystemEntity.type(directory.path, followLinks: false);
      }
      if (type != FileSystemEntityType.directory) {
        throw StorageRecoveryRequiredException(
          'A storage directory is not a regular directory.',
          path: directory.path,
        );
      }
    }
  }

  Future<void> _initializeEncryptionAndMigrate() async {
    final marker = File(_fullPath(_formatMarkerPath));
    final markerVersion = await _cipher.fileFormatVersion(marker);
    if (markerVersion != 0) {
      try {
        // The marker is itself path-bound ciphertext. A damaged marker is not
        // treated as plaintext: the store may need recovery. Authentication
        // failures are mapped to the recovery flow instead of escaping as a
        // generic cryptography exception.
        if (markerVersion != 2 && markerVersion != 3) {
          throw StorageRecoveryRequiredException(
            'The storage format marker is damaged.',
            path: marker.path,
          );
        }
        await _cipher.initialize(containsEncryptedFiles: true);
        final markerText = utf8
            .decode(
              await _cipher.decryptBytes(
                await marker.readAsBytes(),
                context: _formatMarkerPath,
              ),
            )
            .trim();
        if (markerText != '1') {
          throw StorageRecoveryRequiredException(
            'The storage format marker is invalid.',
            path: marker.path,
          );
        }
        if (markerVersion == 3) {
          // Every file written by this app since the marker was rewritten is
          // v3. A legacy file cannot appear after that point except through an
          // unsupported external modification.
          return;
        }
        // A v2 marker means this store was initialized by an SGIENC02-era
        // build: everything is at least v2, so only the v2 leftovers need the
        // v3 pass. The marker is rewritten last for the same crash-safety
        // property as the initial migration.
        await _migrateStoreToV3();
        await _writeFormatMarker();
        return;
      } on StorageRecoveryRequiredException {
        rethrow;
      } on SecureDataKeyUnavailableException {
        // The startup failure screen knows how to offer portable recovery for
        // this specific exception; wrapping it as a generic recovery error
        // would hide the only path back to the data.
        rethrow;
      } catch (error, stack) {
        Error.throwWithStackTrace(
          StorageRecoveryRequiredException(
            'The storage format marker could not be authenticated.',
            path: marker.path,
            cause: error,
          ),
          stack,
        );
      }
    }

    final existingFiles = <({File file, int version})>[];
    var containsEncryptedFiles = false;
    await for (final entity in _root!.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final version = await _cipher.fileFormatVersion(entity);
      existingFiles.add((file: entity, version: version));
      if (version != 0) {
        containsEncryptedFiles = true;
      }
    }

    await _cipher.initialize(containsEncryptedFiles: containsEncryptedFiles);

    // Legacy plaintext is encrypted and v1/v2 ciphertext is re-encrypted
    // with SGIENC03's wider record prefix. Structurally encrypted files with
    // a damaged magic are deliberately left untouched for the recovery flow.
    // The version read above is reused so startup does not read every header
    // twice.
    for (final entry in existingFiles) {
      final file = entry.file;
      if (!await file.exists()) continue;
      if (entry.version == 0) {
        await _encryptLegacyFile(file, _relativePathFor(file));
      } else if (entry.version == 1 || entry.version == 2) {
        await _migrateLegacyCiphertext(file, _relativePathFor(file));
      }
    }

    // The marker is written last: a crash during migration leaves no marker,
    // so the next start re-runs the scan instead of silently skipping files.
    await _writeFormatMarker();
  }

  /// Rewrites the root marker with the active key. Restores delete the old
  /// marker (it may be encrypted with a previous key), so this closes the
  /// window where a restart could see no marker.
  Future<void> rewriteFormatMarker() => _writeFormatMarker();

  Future<void> _writeFormatMarker() async {
    try {
      await writeString(_formatMarkerPath, '1');
    } catch (error, stack) {
      AppLogger().warning(
        'Could not write the storage format marker; the next start will scan again',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
  }

  Future<void> _migrateStoreToV3() async {
    await for (final entity in _root!.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final version = await _cipher.fileFormatVersion(entity);
      if (version != 1 && version != 2) continue;
      final file = entity;
      if (!await file.exists()) continue;
      await _migrateLegacyCiphertext(file, _relativePathFor(file));
    }
  }

  Future<void> _encryptLegacyFile(File source, String context) async {
    final temporary = File('${source.path}.sgi-migration-tmp');
    try {
      await _cipher.encryptFile(source, temporary, context: context);
      await _atomicReplace(temporary, source);
    } catch (error, stack) {
      Error.throwWithStackTrace(
        StorageRecoveryRequiredException(
          'A legacy storage file could not be encrypted safely.',
          path: source.path,
          cause: error,
        ),
        stack,
      );
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  Future<void> _migrateLegacyCiphertext(File source, String context) async {
    final temporary = File('${source.path}.sgi-migration-tmp');
    try {
      await _cipher.reencryptFile(source, temporary, context: context);
      await _atomicReplace(temporary, source);
    } on FormatException catch (error, stack) {
      // A v2 trash document may still carry the legacy documents-path AAD
      // from before the context repair existed. Re-encrypting it with its
      // own path would fail authentication, so try the same repair the
      // reader performs and write the result straight as v3.
      final repaired = await _repairTrashContextDuringMigration(
        source,
        context,
      );
      if (!repaired) {
        Error.throwWithStackTrace(
          StorageRecoveryRequiredException(
            'Encrypted storage data could not be authenticated and migrated.',
            path: source.path,
            cause: error,
          ),
          stack,
        );
      }
    } catch (error, stack) {
      Error.throwWithStackTrace(
        StorageRecoveryRequiredException(
          'Encrypted storage data could not be authenticated and migrated.',
          path: source.path,
          cause: error,
        ),
        stack,
      );
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  /// Attempts the legacy trash-context repair while migrating to SGIENC03.
  /// Returns true when the file was repaired and rewritten in place.
  Future<bool> _repairTrashContextDuringMigration(
    File source,
    String context,
  ) async {
    final relativePath = context;
    if (!relativePath.startsWith('${StorageConfig.trashDir}/')) {
      return false;
    }
    if (!relativePath.endsWith('.json')) {
      return false;
    }
    final id = relativePath
        .substring('${StorageConfig.trashDir}/'.length)
        .replaceAll('.json', '');
    if (id.isEmpty || id.contains('/')) {
      return false;
    }
    final temporary = File('${source.path}.sgi-migration-tmp');
    try {
      final ciphertext = await source.readAsBytes();
      if (_cipher.encryptedFormatVersion(ciphertext) != 2) {
        return false;
      }
      final cleartext = await _cipher.decryptBytes(
        ciphertext,
        context: '${StorageConfig.documentsDir}/$id.json',
      );
      final decoded =
          jsonDecode(utf8.decode(cleartext)) as Map<String, dynamic>;
      final envelope = DocumentEnvelope.fromJson(decoded);
      if (envelope.id != id) {
        return false;
      }
      final encrypted = await _cipher.encryptBytes(
        utf8.encode(jsonEncode(envelope.toJson())),
        context: relativePath,
      );
      await temporary.writeAsBytes(encrypted, flush: true);
      await _atomicReplace(temporary, source);
      AppLogger().warning(
        'Repaired legacy trash encryption context for $id',
        category: LogCategory.storage,
      );
      return true;
    } on Object {
      return false;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  String _docPath(String id) =>
      _fullPath('${StorageConfig.documentsDir}/$id.json');

  String _trashPath(String id) =>
      _fullPath('${StorageConfig.trashDir}/$id.json');

  String _relativePathFor(File file) {
    final root = _root;
    if (root == null) {
      throw StateError('StorageEngine.init must complete before use.');
    }
    final rootPath = p.normalize(root.absolute.path);
    final filePath = p.normalize(file.absolute.path);
    if (!p.isWithin(rootPath, filePath)) {
      throw StorageRecoveryRequiredException(
        'A storage file is outside the private data root.',
        path: file.path,
      );
    }
    final relativePath = p
        .relative(filePath, from: rootPath)
        .split(p.separator)
        .join('/');
    _validateRelativePath(relativePath);
    return relativePath;
  }

  String _fullPath(String relativePath) {
    _validateRelativePath(relativePath);
    final root = _root;
    if (root == null) {
      throw StateError('StorageEngine.init must complete before use.');
    }
    final segments = relativePath.split('/');
    return p.joinAll(<String>[root.path, ...segments]);
  }

  void _validateRelativePath(String relativePath) {
    final segments = relativePath.split('/');
    if (relativePath.isEmpty ||
        relativePath.startsWith('/') ||
        relativePath.contains('\\') ||
        _windowsDrivePrefix.hasMatch(relativePath) ||
        segments.any(
          (segment) => segment.isEmpty || segment == '.' || segment == '..',
        )) {
      throw ArgumentError.value(
        relativePath,
        'relativePath',
        'Storage paths must be safe, non-empty relative paths.',
      );
    }

    for (final segment in segments) {
      final windowsName = segment.split('.').first.toUpperCase();
      if (segment.endsWith('.') ||
          segment.endsWith(' ') ||
          _invalidPathSegmentCharacters.hasMatch(segment) ||
          reservedWindowsNames.contains(windowsName)) {
        throw ArgumentError.value(
          relativePath,
          'relativePath',
          'Storage path contains a non-portable segment.',
        );
      }
    }
  }

  Future<String?> readString(String relativePath) async {
    final bytes = await readBytes(relativePath);
    if (bytes == null) return null;
    return utf8.decode(bytes);
  }

  Future<Uint8List?> readBytes(String relativePath) async {
    final file = File(_fullPath(relativePath));
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'A stored file is not a regular file.',
        path: file.path,
      );
    }
    return _readStoredBytes(file);
  }

  /// Decrypts an arbitrary encrypted file (for example an internal backup
  /// selected from its in-store path) into [destination], streaming one block
  /// at a time. The caller owns and must delete [destination].
  Future<void> decryptExternalFileTo(
    File source,
    File destination, {
    String? context,
  }) => _cipher.decryptFileTo(source, destination, context: context);

  /// Decrypts a stored file to [destination] without holding it all in memory.
  Future<void> decryptToFile(String relativePath, File destination) async {
    final file = File(_fullPath(relativePath));
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'A stored file is not a regular file.',
        path: file.path,
      );
    }
    try {
      await _cipher.decryptFileTo(
        file,
        destination,
        context: _relativePathFor(file),
      );
    } catch (error, stack) {
      Error.throwWithStackTrace(
        StorageRecoveryRequiredException(
          'Encrypted storage data failed authentication or validation.',
          path: file.path,
          cause: error,
        ),
        stack,
      );
    }
  }

  /// Reads the authenticated clear-text length from a stored file's header
  /// without decrypting its content. Returns null when the file is absent or
  /// does not carry an SGI header.
  Future<int?> clearTextLength(String relativePath) async {
    final file = File(_fullPath(relativePath));
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    try {
      return await _cipher.clearTextLength(file);
    } on FormatException {
      // A truncated or malformed header has no usable length. Let the caller
      // fall back to the normal read path, which maps it to recovery.
      return null;
    }
  }

  Future<Uint8List> _readStoredBytes(File file) async {
    final raw = await file.readAsBytes();
    if (_cipher.looksLikeEncryptedBytes(raw)) {
      try {
        return await _cipher.decryptBytes(raw, context: _relativePathFor(file));
      } on Object catch (error, stack) {
        Error.throwWithStackTrace(
          StorageRecoveryRequiredException(
            'Encrypted storage data failed authentication or validation.',
            path: file.path,
            cause: error,
          ),
          stack,
        );
      }
    }

    // Legacy plaintext is migrated during init, before any store reads. Once
    // initialized, an unrecognized file is never rewritten: it may be damaged
    // ciphertext, so preserve the bytes and offer the recovery flow.
    throw StorageRecoveryRequiredException(
      'Stored data is not recognized as SGI encrypted content.',
      path: file.path,
    );
  }

  Future<void> writeString(String relativePath, String content) =>
      writeBytes(relativePath, utf8.encode(content));

  Future<void> writeBytes(String relativePath, List<int> content) async {
    final finalFile = File(_fullPath(relativePath));
    await _writeProtectedFile(finalFile, content, context: relativePath);
  }

  /// Copies a potentially large external file into encrypted storage without
  /// buffering the full file in memory.
  Future<void> importFile(File source, String relativePath) async {
    if (!await source.exists()) {
      throw FileSystemException(
        'Attachment source does not exist.',
        source.path,
      );
    }
    final destination = File(_fullPath(relativePath));
    await _requireRegularFileOrAbsent(destination);
    await destination.parent.create(recursive: true);
    final temporary = File(
      '${_root!.path}/${StorageConfig.tempDir}/'
      'import_${DateTime.now().microsecondsSinceEpoch}_${_temporaryFileSequence++}.tmp',
    );
    try {
      await _cipher.encryptFile(source, temporary, context: relativePath);
      await _atomicReplace(temporary, destination);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  Future<void> _writeProtectedFile(
    File finalFile,
    List<int> cleartext, {
    required String context,
  }) async {
    await _requireRegularFileOrAbsent(finalFile);
    final encrypted = await _cipher.encryptBytes(cleartext, context: context);
    await finalFile.parent.create(recursive: true);
    final temporary = File(
      '${_root!.path}/${StorageConfig.tempDir}/'
      'f_${DateTime.now().microsecondsSinceEpoch}_${_temporaryFileSequence++}.tmp',
    );
    await temporary.parent.create(recursive: true);
    await temporary.writeAsBytes(encrypted, flush: true);
    await _atomicReplace(temporary, finalFile);
  }

  Future<void> _requireRegularFileOrAbsent(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'A storage destination is not a regular file.',
        path: file.path,
      );
    }
  }

  Future<void> _atomicReplace(File src, File dst) async {
    try {
      await src.rename(dst.path);
      return;
    } on FileSystemException catch (renameError, renameStack) {
      // Windows may reject rename-over-existing. Move the old file aside first,
      // but never delete it until the replacement has succeeded. Startup
      // recovery resolves the two-file state if the process is interrupted.
      if (!await dst.exists()) {
        Error.throwWithStackTrace(renameError, renameStack);
      }
      final previous = File('${dst.path}$_replaceBackupSuffix');
      if (await previous.exists()) {
        throw FileSystemException(
          'A previous replacement backup needs recovery.',
          previous.path,
        );
      }
      await dst.rename(previous.path);

      try {
        await src.rename(dst.path);
      } catch (replaceError, replaceStack) {
        try {
          await previous.rename(dst.path);
        } catch (rollbackError) {
          throw FileSystemException(
            'Replacement failed; original data remain at ${previous.path}. '
            '$replaceError; rollback failed: $rollbackError',
            dst.path,
          );
        }
        Error.throwWithStackTrace(replaceError, replaceStack);
      }

      try {
        await previous.delete();
      } catch (cleanupError, cleanupStack) {
        try {
          await dst.delete();
          await previous.rename(dst.path);
        } catch (rollbackError) {
          throw FileSystemException(
            'Replacement cleanup failed; old data remain at ${previous.path}. '
            '$cleanupError; rollback failed: $rollbackError',
            dst.path,
          );
        }
        Error.throwWithStackTrace(cleanupError, cleanupStack);
      }
    }
  }

  Future<bool> exists(String relativePath) async {
    try {
      return await File(_fullPath(relativePath)).exists();
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteFile(String relativePath) async {
    try {
      final file = File(_fullPath(relativePath));
      if (!await file.exists()) return false;
      await file.delete();
      return true;
    } catch (error, stack) {
      AppLogger().warning(
        'Could not delete encrypted storage file',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      return false;
    }
  }

  /// Returns true when the document was actually written to disk.
  Future<bool> saveDocument(DocumentEnvelope envelope) async {
    final payload = utf8.encode(jsonEncode(envelope.toJson()));
    final digest = await _fingerprintHash.hash(payload);
    final fingerprint = base64UrlEncode(digest.bytes);
    final previous = _written[envelope.id];
    if (previous == fingerprint) return false;

    await _writeProtectedFile(
      File(_docPath(envelope.id)),
      payload,
      context: '${StorageConfig.documentsDir}/${envelope.id}.json',
    );
    _written[envelope.id] = fingerprint;
    AppLogger().info(
      'Document saved: ${envelope.type}/${envelope.id}',
      category: LogCategory.storage,
    );
    return true;
  }

  Future<DocumentEnvelope?> loadDocument(String id) async {
    final file = File(_docPath(id));
    if (!await file.exists()) return null;
    return _readEnvelope(file);
  }

  Future<DocumentEnvelope?> _readEnvelope(
    File file, {
    bool cacheWriteFingerprint = true,
  }) async {
    // Do not follow links discovered in storage: a symlink must never redirect
    // a document read outside the private store.
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'A stored document is not a regular file.',
        path: file.path,
      );
    }
    // Do not turn an authentication/read failure into a missing document: a
    // caller must preserve the store and offer recovery instead.
    final cleartext = await _readStoredBytes(file);
    try {
      final json = jsonDecode(utf8.decode(cleartext)) as Map<String, dynamic>;
      final version = json['schemaVersion'] as int? ?? 1;
      if (version > StorageConfig.currentSchemaVersion) {
        // Parsing a newer document with the current model would silently drop
        // unknown fields on the next save. Fail closed and let the UI ask for
        // an app update instead of rewriting data it does not understand.
        throw StorageRecoveryRequiredException(
          'Document ${file.uri.pathSegments.last} was created by a newer SGI '
          'version (schemaVersion $version, current '
          '${StorageConfig.currentSchemaVersion}).',
          path: file.path,
        );
      }
      final envelope = DocumentEnvelope.fromJson(json);
      final fileName = file.uri.pathSegments.last;
      if (!fileName.endsWith('.json') ||
          envelope.id !=
              fileName.substring(0, fileName.length - '.json'.length)) {
        throw const FormatException(
          'Stored document id does not match its storage filename.',
        );
      }
      if (cacheWriteFingerprint) {
        // The bytes on disk are what a later save would rewrite when the
        // payload is unchanged, so cache their fingerprint now. Bulk saves
        // then touch only the documents that actually changed instead of the
        // whole list on the first save after a restart.
        final digest = await _fingerprintHash.hash(cleartext);
        _written[envelope.id] = base64UrlEncode(digest.bytes);
      }
      return envelope;
    } catch (error, stack) {
      if (error is StorageRecoveryRequiredException) rethrow;
      AppLogger().warning(
        'Failed to read document ${file.uri.pathSegments.last}',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      Error.throwWithStackTrace(
        StorageRecoveryRequiredException(
          'A stored document could not be decoded.',
          path: file.path,
          cause: error,
        ),
        stack,
      );
    }
  }

  Future<bool> deleteDocument(String id) async {
    final file = File(_docPath(id));
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'A stored document is not a regular file.',
        path: file.path,
      );
    }

    await file.delete();
    _written.remove(id);
    onDocumentDeleted?.call(id);
    AppLogger().info('Document deleted: $id', category: LogCategory.storage);
    return true;
  }

  Future<List<DocumentEnvelope>> loadAllDocuments({
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    final dir = Directory('${_root!.path}/${StorageConfig.documentsDir}');
    if (!await dir.exists()) return [];
    final files = await dir
        .list(followLinks: false)
        .where((entity) => entity is File && entity.path.endsWith('.json'))
        .cast<File>()
        .toList();
    return _readEnvelopes(files, onUnreadable: onUnreadable);
  }

  /// Reads only the given document ids. Used by type-scoped loads so that
  /// each list load costs one read per document of that type instead of a
  /// full scan and parse of the whole store.
  Future<List<DocumentEnvelope>> loadDocumentsByIds(
    Iterable<String> ids, {
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    if (_root == null) return [];
    final files = ids.map((id) => File(_docPath(id))).toList();
    return _readEnvelopes(files, onUnreadable: onUnreadable);
  }

  Future<List<DocumentEnvelope>> _readEnvelopes(
    List<File> files, {
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    if (files.isEmpty) return [];
    const batchSize = 32;
    final results = <DocumentEnvelope>[];
    for (var start = 0; start < files.length; start += batchSize) {
      final end = start + batchSize < files.length
          ? start + batchSize
          : files.length;
      final batch = await Future.wait(
        files
            .sublist(start, end)
            .map(
              (file) => _readExistingEnvelope(file, onUnreadable: onUnreadable),
            ),
      );
      results.addAll(batch.whereType<DocumentEnvelope>());
    }
    return results;
  }

  Future<DocumentEnvelope?> _readExistingEnvelope(
    File file, {
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    if (!await file.exists()) return null;
    try {
      return await _readEnvelope(file);
    } on StorageRecoveryRequiredException catch (error) {
      final name = file.uri.pathSegments.last;
      final id = name.endsWith('.json')
          ? name.substring(0, name.length - '.json'.length)
          : name;
      onUnreadable?.call(id, error);
      AppLogger().warning(
        'Skipped unreadable document $id',
        category: LogCategory.storage,
        error: error,
      );
      return null;
    }
  }

  Future<Set<String>> listDocumentIds() async =>
      _listIdsIn(StorageConfig.documentsDir);

  /// True when any managed data directory already holds a file. The onboarding
  /// uses it to offer keeping or deleting a previous installation's store
  /// instead of silently starting a new setup over it.
  Future<bool> hasStoredData() async {
    final root = _root;
    if (root == null) return false;
    const dataDirectories = [
      StorageConfig.documentsDir,
      StorageConfig.attachmentsDir,
      StorageConfig.metadataDir,
      StorageConfig.backupsDir,
      StorageConfig.trashDir,
    ];
    for (final name in dataDirectories) {
      final directory = Directory('${root.path}/$name');
      if (!await directory.exists()) continue;
      await for (final entity in directory.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) return true;
      }
    }
    return false;
  }

  Future<Set<String>> listTrashIds() async =>
      _listIdsIn(StorageConfig.trashDir);

  Future<Set<String>> _listIdsIn(String directoryName) async {
    final dir = Directory('${_root!.path}/$directoryName');
    if (!await dir.exists()) return {};
    final ids = <String>{};
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.json')) {
        final name = entity.uri.pathSegments.last;
        ids.add(name.substring(0, name.length - '.json'.length));
      }
    }
    return ids;
  }

  Future<List<DocumentEnvelope>> loadDocumentsByType(
    String type, {
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    final all = await loadAllDocuments(onUnreadable: onUnreadable);
    return all.where((document) => document.type == type).toList();
  }

  /// Writes the trash copy without touching the active document. Callers that
  /// move a live record must delete the active path afterwards; writing the
  /// trash path directly keeps a concurrent full-list save from recreating the
  /// record while it is being moved.
  Future<void> saveTrashDocument(DocumentEnvelope envelope) => writeString(
    '${StorageConfig.trashDir}/${envelope.id}.json',
    jsonEncode(envelope.toJson()),
  );

  Future<DocumentEnvelope?> loadFromTrash(String id) async {
    final file = File(_trashPath(id));
    if (!await file.exists()) return null;
    return _readTrashEnvelope(file);
  }

  Future<List<DocumentEnvelope>> loadAllTrash({
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    final dir = Directory('${_root!.path}/${StorageConfig.trashDir}');
    if (!await dir.exists()) return [];
    final files = await dir
        .list(followLinks: false)
        .where((entity) => entity is File && entity.path.endsWith('.json'))
        .cast<File>()
        .toList();
    // Read in bounded batches like the active store. Waiting for every trash
    // document at once could hold the whole decrypted trash in memory.
    const batchSize = 32;
    final results = <DocumentEnvelope>[];
    for (var start = 0; start < files.length; start += batchSize) {
      final end = start + batchSize < files.length
          ? start + batchSize
          : files.length;
      final batch = await Future.wait(
        files
            .sublist(start, end)
            .map(
              (file) =>
                  _readExistingTrashEnvelope(file, onUnreadable: onUnreadable),
            ),
      );
      results.addAll(batch.whereType<DocumentEnvelope>());
    }
    return results;
  }

  Future<DocumentEnvelope?> _readExistingTrashEnvelope(
    File file, {
    UnreadableDocumentCallback? onUnreadable,
  }) async {
    if (!await file.exists()) return null;
    try {
      return await _readTrashEnvelope(file);
    } on Object catch (error, stack) {
      final name = file.uri.pathSegments.last;
      final id = name.endsWith('.json')
          ? name.substring(0, name.length - '.json'.length)
          : name;
      onUnreadable?.call(id, error);
      AppLogger().warning(
        'Skipped unreadable trash document $id',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
      return null;
    }
  }

  /// Repairs trash ciphertext created by earlier SGI builds, which encrypted a
  /// document for `documents/<id>.json` and then renamed it into `trash/`.
  /// The fallback is accepted only when the old AAD authenticates and the
  /// decrypted envelope id matches its filename; damaged files remain intact.
  Future<DocumentEnvelope?> _readTrashEnvelope(File file) async {
    try {
      // Trash bytes must not seed the live write cache: the live document may
      // not exist anymore, and a matching fingerprint would then skip the
      // rewrite that recreates it.
      return await _readEnvelope(file, cacheWriteFingerprint: false);
    } on Object catch (originalError, originalStack) {
      try {
        final fileName = file.uri.pathSegments.last;
        if (!fileName.endsWith('.json')) {
          throw const FormatException('Invalid trash document filename.');
        }
        final id = fileName.substring(0, fileName.length - '.json'.length);
        final ciphertext = await file.readAsBytes();
        if (_cipher.encryptedFormatVersion(ciphertext) != 2) {
          throw const FormatException(
            'Not a legacy path-bound trash document.',
          );
        }
        final cleartext = await _cipher.decryptBytes(
          ciphertext,
          context: '${StorageConfig.documentsDir}/$id.json',
        );
        final decoded =
            jsonDecode(utf8.decode(cleartext)) as Map<String, dynamic>;
        final envelope = DocumentEnvelope.fromJson(decoded);
        if (envelope.id != id) {
          throw const FormatException(
            'Stored trash document id does not match its filename.',
          );
        }

        await _writeProtectedFile(
          file,
          utf8.encode(jsonEncode(envelope.toJson())),
          context: '${StorageConfig.trashDir}/$id.json',
        );
        AppLogger().warning(
          'Repaired legacy trash encryption context for $id',
          category: LogCategory.storage,
        );
        return envelope;
      } on Object {
        Error.throwWithStackTrace(originalError, originalStack);
      }
    }
  }

  Future<void> permanentlyDelete(String id) async {
    final file = File(_trashPath(id));
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return;
    if (type != FileSystemEntityType.file) {
      throw StorageRecoveryRequiredException(
        'A trash document is not a regular file.',
        path: file.path,
      );
    }
    await file.delete();
    _written.remove(id);
    AppLogger().info(
      'Trash document permanently deleted: $id',
      category: LogCategory.storage,
    );
  }

  Future<void> emptyTrash() async {
    final dir = Directory('${_root!.path}/${StorageConfig.trashDir}');
    if (await dir.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        await entity.delete();
      }
    }
    AppLogger().info('Trash emptied', category: LogCategory.storage);
  }

  Future<void> _clearStorageDirectory(String name) async {
    if (!_storageDirectories.contains(name)) {
      throw ArgumentError.value(name, 'name', 'Unknown storage directory.');
    }
    final root = _root;
    if (root == null) {
      throw StateError('StorageEngine.init must complete before use.');
    }
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw StorageRecoveryRequiredException(
        'The storage root is not a regular directory.',
        path: root.path,
      );
    }

    final directory = Directory(_fullPath(name));
    var type = await FileSystemEntity.type(directory.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      await directory.create();
      type = await FileSystemEntity.type(directory.path, followLinks: false);
    }
    if (type != FileSystemEntityType.directory) {
      throw StorageRecoveryRequiredException(
        'A storage directory is not a regular directory.',
        path: directory.path,
      );
    }
    await _deleteDirectoryContents(directory);
  }

  Future<void> _deleteDirectoryContents(Directory directory) async {
    if (await FileSystemEntity.type(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw StorageRecoveryRequiredException(
        'A storage directory changed during deletion.',
        path: directory.path,
      );
    }
    await for (final entity in directory.list(followLinks: false)) {
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.directory) {
        final childDirectory = Directory(entity.path);
        await _deleteDirectoryContents(childDirectory);
        await childDirectory.delete();
      } else if (type != FileSystemEntityType.notFound) {
        // Symlinks are returned as Link entities with followLinks disabled;
        // deleting the link itself never traverses its target.
        await entity.delete();
      }
    }
  }

  /// Clears one known storage section without following symlinks. The document
  /// write cache is invalidated so unchanged in-memory models can be saved
  /// again if the caller later persists them.
  Future<void> clearDirectory(String name) async {
    await _clearStorageDirectory(name);
    if (name == StorageConfig.documentsDir) _written.clear();
  }

  Future<void> clearAll() async {
    if (_root == null) return;
    AppLogger().info(
      'Clearing all storage data',
      category: LogCategory.storage,
    );
    for (final directory in _storageDirectories) {
      await _clearStorageDirectory(directory);
    }
    _written.clear();
    AppLogger().info(
      'All storage directories cleared',
      category: LogCategory.storage,
    );
  }

  Future<int> getDirectorySize(String subpath, {bool strict = false}) async {
    try {
      final dir = Directory('${_root!.path}/$subpath');
      if (!await dir.exists()) return 0;
      var total = 0;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) total += await entity.length();
      }
      AppLogger().info(
        'Directory size for $subpath: $total bytes',
        category: LogCategory.storage,
      );
      return total;
    } catch (_) {
      if (strict) rethrow;
      return 0;
    }
  }

  /// Size of one stored file, or null when it does not exist. Used to keep the
  /// cached attachment budget exact after a write without a directory walk.
  Future<int?> storedFileSize(String relativePath) async {
    final file = File(_fullPath(relativePath));
    try {
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      return await file.length();
    } on FileSystemException {
      return null;
    }
  }

  Future<String> _getManagedDirectoryPath(String name) async {
    if (!_storageDirectories.contains(name)) {
      throw ArgumentError.value(name, 'name', 'Unknown storage directory.');
    }
    final path = _fullPath(name);
    var type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      await Directory(path).create();
      type = await FileSystemEntity.type(path, followLinks: false);
    }
    if (type != FileSystemEntityType.directory) {
      throw StorageRecoveryRequiredException(
        'A storage directory is not a regular directory.',
        path: path,
      );
    }
    return path;
  }

  Future<String> getBackupsPath() =>
      _getManagedDirectoryPath(StorageConfig.backupsDir);

  Future<String> getAttachmentsPath() =>
      _getManagedDirectoryPath(StorageConfig.attachmentsDir);

  /// Names of the encrypted attachment files, without paths.
  Future<List<String>> listAttachmentNames() async {
    final directory = Directory(_fullPath(StorageConfig.attachmentsDir));
    if (!await directory.exists()) return [];
    final names = <String>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is File) names.add(p.basename(entity.path));
    }
    return names;
  }

  Future<String> getRootPath() async => _root!.path;

  bool isEncryptedPayload(List<int> bytes) =>
      _cipher.looksLikeEncryptedBytes(bytes);

  bool isPathBoundPayload(List<int> bytes) {
    final version = _cipher.encryptedFormatVersion(bytes);
    return version == 2 || version == 3;
  }

  /// Returns the canonical storage-relative AAD context for a file within the
  /// managed root. External user-selected files intentionally return null.
  String? contextForFilePath(String path) {
    final root = _root;
    if (root == null) return null;
    final rootPath = p.normalize(root.absolute.path);
    final absolutePath = p.normalize(p.absolute(path));
    if (!p.isWithin(rootPath, absolutePath)) return null;
    final relativePath = p
        .relative(absolutePath, from: rootPath)
        .split(p.separator)
        .join('/');
    try {
      _validateRelativePath(relativePath);
    } on ArgumentError {
      return null;
    }
    return relativePath;
  }

  Future<Uint8List> encryptPayload(List<int> bytes, {String? context}) =>
      _cipher.encryptBytes(bytes, context: context);

  Future<Uint8List> backupManifestMac(List<int> payload) =>
      _cipher.backupManifestMac(payload);

  Future<Uint8List> backupManifestMacWithKey(
    List<int> key,
    List<int> payload,
  ) => _cipher.backupManifestMacWithKey(key, payload);

  Future<Uint8List> decryptPayload(List<int> bytes, {String? context}) =>
      _cipher.decryptBytes(bytes, context: context);

  Future<Uint8List> decryptPayloadWithKey(
    List<int> bytes,
    List<int> key, {
    String? context,
  }) => _cipher.decryptBytesWithKey(bytes, key, context: context);

  /// Installs a key authenticated from a passphrase-protected backup, for
  /// recovery when the device's previous secure-store key has been lost.
  Future<void> activateRecoveredEncryptionKey(List<int> key) =>
      _cipher.installKey(key);

  /// Wraps the current local key and selected secure values for an encrypted,
  /// portable backup.
  Future<Map<String, Object>> wrapKeyForBackup(
    String passphrase, {
    Map<String, String> secureValues = const {},
  }) => _cipher.wrapKeyForBackup(passphrase, secureValues: secureValues);

  /// Authenticates a portable backup's key without replacing the current key.
  Future<Uint8List> unwrapBackupKey(
    Map<String, dynamic> envelope,
    String passphrase,
  ) => _cipher.unwrapBackupKey(envelope, passphrase);

  Future<Map<String, String>> unwrapBackupSecureValues(
    Map<String, dynamic> envelope,
    String passphrase,
  ) => _cipher.unwrapBackupSecureValues(envelope, passphrase);
}
