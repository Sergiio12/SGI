// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../utils/logging.dart';
import 'backup_passphrase_policy.dart';
import 'secure_value_store.dart';

/// Authenticated at-rest encryption and password-wrapped backup keys.
///
/// Files use independent AES-256-GCM records of 64 KiB. Independent records
/// keep large attachments migratable without reading the whole file into RAM;
/// the authenticated header binds each record to its position and file size.
class SecureDataCipher {
  SecureDataCipher({required SecureValueStore secureStore})
    : _secureStore = secureStore;

  /// Worker-isolate instance: the key is passed in memory, never re-read from
  /// a platform channel that is unavailable off the root isolate.
  SecureDataCipher._withKey(List<int> key)
    : _secureStore = _NoopSecureValueStore(),
      _key = List<int>.unmodifiable(key);

  static const String _keyStoreName = 'sgi.local-data-key.v1';
  static const int _keyLength = 32;
  static const int _chunkSize = 64 * 1024;
  static const int _prefixLength = 8;
  static const int _prefixLengthV3 = 12;
  static const int _headerLength = 8 + _prefixLength + 8 + 4;
  static const int _headerLengthV3 = 8 + _prefixLengthV3 + 8 + 4;
  static const int _tagLength = 16;
  // OWASP's current PBKDF2-HMAC-SHA256 guidance is 600,000 iterations.
  // Existing envelopes record their own iteration count and remain readable.
  static const int _backupKdfIterations = 600000;
  static const int _minimumBackupKdfIterations = 100000;
  static const int _maximumBackupKdfIterations = 1000000;
  static const List<int> _magicV1 = <int>[
    83,
    71,
    73,
    69,
    78,
    67,
    48,
    49,
  ]; // SGIENC01
  static const List<int> _magicV2 = <int>[
    83,
    71,
    73,
    69,
    78,
    67,
    48,
    50,
  ]; // SGIENC02
  static const List<int> _magicV3 = <int>[
    83,
    71,
    73,
    69,
    78,
    67,
    48,
    51,
  ]; // SGIENC03
  static const String _backupKeyAad = 'SGI portable backup key v1';
  static const String _backupMetadataAad =
      'SGI portable backup secure metadata v1';

  final SecureValueStore _secureStore;
  final AesGcm _aead = AesGcm.with256bits();
  final Random _random = Random.secure();
  List<int>? _key;

  bool get isInitialized => _key != null;

  /// Test-only access to the secure store, so fixture builders can derive
  /// payloads under the cipher's own data key.
  SecureValueStore get debugSecureStore => _secureStore;

  /// Loads the device key or creates one on a fresh install.
  ///
  /// If encrypted files exist but the platform key has disappeared, fail
  /// closed. Generating a replacement key would make those files unrecoverable.
  Future<void> initialize({required bool containsEncryptedFiles}) async {
    String? stored;
    try {
      stored = await _secureStore.read(_keyStoreName);
    } catch (error, stack) {
      if (!containsEncryptedFiles) {
        Error.throwWithStackTrace(error, stack);
      }
      // A platform cipher change (for example an OS secure-store migration) can
      // make the old entry unreadable. Treat it as a missing key so the startup
      // screen offers portable recovery instead of a generic dead end.
      Error.throwWithStackTrace(
        const SecureDataKeyUnavailableException(
          'Encrypted SGI data exists but the platform secure store could not be read.',
        ),
        stack,
      );
    }
    if (stored == null) {
      if (containsEncryptedFiles) {
        throw const SecureDataKeyUnavailableException(
          'Encrypted SGI data exists but its platform encryption key is missing.',
        );
      }
      final key = _randomBytes(_keyLength);
      await _secureStore.write(_keyStoreName, base64Encode(key));
      _key = key;
      return;
    }

    late final List<int> key;
    try {
      key = _decodeBase64(stored, 'Stored data-encryption key');
    } on FormatException {
      throw const SecureDataKeyUnavailableException(
        'The stored SGI data-encryption key is corrupted.',
      );
    }
    if (key.length != _keyLength) {
      throw const SecureDataKeyUnavailableException(
        'The stored SGI data-encryption key has an invalid length.',
      );
    }
    // Re-save the existing value so flutter_secure_storage can migrate an
    // older Keychain accessibility class to the current device-only policy.
    // A failed migration write must not hide a key that was read correctly.
    try {
      await _secureStore.write(_keyStoreName, base64Encode(key));
    } catch (error, stack) {
      AppLogger().warning(
        'Could not re-save the data-encryption key; using the key already read',
        category: LogCategory.storage,
        error: error,
        stack: stack,
      );
    }
    _key = key;
  }

  /// Returns 1 for legacy path-unbound ciphertext, 2 for v2 path-bound
  /// ciphertext, 3 for v3 path-bound ciphertext, -1 for an SGI-looking but
  /// damaged header, and 0 for legacy plaintext.
  int encryptedFormatVersion(List<int> bytes) {
    if (_hasMagic(bytes, _magicV1)) return 1;
    if (_hasMagic(bytes, _magicV2)) return 2;
    if (_hasMagic(bytes, _magicV3)) return 3;
    // The chunk-size field at the end of the fixed header is a distinctive
    // format marker; a match deliberately fails closed even when the magic
    // bytes themselves are corrupt. v3 stores it at a different offset, so
    // both layouts are probed. A healthy v1/v2/v3 file never reaches here
    // because its magic already matched.
    if (bytes.length >= _headerLengthV3 &&
        _readUint32(bytes, _headerLengthV3 - 4) == _chunkSize) {
      return -1;
    }
    if (bytes.length >= _headerLength &&
        _readUint32(bytes, _headerLength - 4) == _chunkSize) {
      return -1;
    }
    return 0;
  }

  /// Recognizes a damaged SGI header as encrypted-looking data so migration
  /// never rewrites it as legacy plaintext. The chunk-size field at the end of
  /// the fixed header is a distinctive format marker; a match deliberately
  /// fails closed even when the magic bytes themselves are corrupt.
  bool looksLikeEncryptedBytes(List<int> bytes) =>
      encryptedFormatVersion(bytes) != 0;

  Future<int> fileFormatVersion(File file) async {
    if (!await file.exists() || await file.length() < _magicV1.length) {
      return 0;
    }
    final handle = await file.open();
    try {
      return encryptedFormatVersion(await handle.read(_headerLengthV3));
    } finally {
      await handle.close();
    }
  }

  /// Reads the clear-text length recorded in the authenticated header, so a
  /// caller can reject an oversized preview before decrypting the whole file.
  Future<int?> clearTextLength(File file) async {
    if (!await file.exists()) return null;
    final handle = await file.open();
    try {
      final header = await handle.read(_headerLengthV3);
      final version = encryptedFormatVersion(header);
      if (version != 1 && version != 2 && version != 3) return null;
      return _readUint64(header, _magicV1.length + _prefixLengthFor(version));
    } finally {
      await handle.close();
    }
  }

  int _prefixLengthFor(int version) =>
      version == 3 ? _prefixLengthV3 : _prefixLength;

  int _headerLengthFor(int version) =>
      _magicV1.length + _prefixLengthFor(version) + 12;

  /// With no [context], writes the legacy generic payload format. Storage
  /// files and backups pass a logical context, which selects SGIENC03 and
  /// authenticates that context as part of every record's associated data.
  /// The 96-bit random record prefix keeps the GCM nonce-collision margin
  /// far beyond the store's lifetime (SGIENC03).
  Future<Uint8List> encryptBytes(List<int> cleartext, {String? context}) =>
      _encryptBytesWithKey(cleartext, _requireKey(), context: context);

  /// Encrypts [cleartext] directly to [destination] one chunk at a time, so the
  /// full ciphertext is never held in memory alongside the clear text.
  Future<void> encryptBytesToFile(
    List<int> cleartext,
    File destination, {
    String? context,
    List<int>? key,
  }) async {
    final encryptionKey = key ?? _requireKey();
    if (encryptionKey.length != _keyLength) {
      throw const FormatException('Invalid SGI data-encryption key.');
    }
    final version = context == null ? 1 : 3;
    final magic = _magicFor(version);
    final prefixLength = _prefixLengthFor(version);
    final noncePrefix = _randomBytes(prefixLength);
    await destination.parent.create(recursive: true);
    final output = await destination.open(mode: FileMode.writeOnly);
    try {
      await output.writeFrom(<int>[
        ...magic,
        ...noncePrefix,
        ..._uint64(cleartext.length),
        ..._uint32(_chunkSize),
      ]);
      final chunkCount = _chunkCount(cleartext.length);
      var offset = 0;
      for (var index = 0; index < chunkCount; index++) {
        final size = _chunkLength(cleartext.length, index);
        final chunk = cleartext.sublist(offset, offset + size);
        final box = await _aead.encrypt(
          chunk,
          secretKey: SecretKey(encryptionKey),
          nonce: _nonce(noncePrefix, index),
          aad: _associatedData(
            version,
            noncePrefix,
            cleartext.length,
            index,
            context ?? '',
          ),
        );
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
        offset += size;
      }
      await output.flush();
    } finally {
      await output.close();
    }
  }

  /// Domain-separated MAC for backup manifest metadata. The backup entries are
  /// already authenticated by the encrypted inventory; this binds the
  /// plaintext manifest fields (and the secure-values ciphertext) to the key.
  Future<Uint8List> backupManifestMac(
    List<int> payload, {
    String context = 'sgi/backup/manifest/v3',
  }) => backupManifestMacWithKey(_requireKey(), payload, context: context);

  Future<Uint8List> backupManifestMacWithKey(
    List<int> key,
    List<int> payload, {
    String context = 'sgi/backup/manifest/v3',
  }) async {
    final mac = await Hmac.sha256().calculateMac(<int>[
      ...utf8.encode(context),
      0,
      ...payload,
    ], secretKey: SecretKey(key));
    return Uint8List.fromList(mac.bytes);
  }

  /// Encrypts a staged restore entry with a backup's key before that key is
  /// installed. A failed restore must not replace the current local key.
  Future<Uint8List> encryptBytesWithKey(
    List<int> cleartext,
    List<int> key, {
    String? context,
  }) {
    if (key.length != _keyLength) {
      throw const FormatException('Invalid SGI data-encryption key.');
    }
    return _encryptBytesWithKey(cleartext, key, context: context);
  }

  Future<Uint8List> _encryptBytesWithKey(
    List<int> cleartext,
    List<int> key, {
    String? context,
  }) async {
    final version = context == null ? 1 : 3;
    final magic = _magicFor(version);
    final prefixLength = _prefixLengthFor(version);
    final noncePrefix = _randomBytes(prefixLength);
    final output = BytesBuilder(copy: false)
      ..add(magic)
      ..add(noncePrefix)
      ..add(_uint64(cleartext.length))
      ..add(_uint32(_chunkSize));

    final chunkCount = _chunkCount(cleartext.length);
    var offset = 0;
    for (var index = 0; index < chunkCount; index++) {
      final size = _chunkLength(cleartext.length, index);
      final chunk = cleartext.sublist(offset, offset + size);
      final box = await _aead.encrypt(
        chunk,
        secretKey: SecretKey(key),
        nonce: _nonce(noncePrefix, index),
        aad: _associatedData(
          version,
          noncePrefix,
          cleartext.length,
          index,
          context ?? '',
        ),
      );
      output
        ..add(box.cipherText)
        ..add(box.mac.bytes);
      offset += size;
    }
    return output.takeBytes();
  }

  Future<Uint8List> decryptBytes(List<int> ciphertext, {String? context}) =>
      decryptBytesWithKey(ciphertext, _requireKey(), context: context);

  /// Decrypts [ciphertext] and re-encrypts it directly to [destination] one
  /// chunk at a time, without materializing the clear text or the new
  /// ciphertext in memory. Used by backup restore to stage large entries.
  Future<void> transcodeBytesToFile(
    List<int> ciphertext,
    File destination, {
    List<int>? sourceKey,
    List<int>? destinationKey,
    String? sourceContext,
    required String destinationContext,
  }) async {
    final sourceEncryptionKey = sourceKey ?? _requireKey();
    final destEncryptionKey = destinationKey ?? _requireKey();
    if (sourceEncryptionKey.length != _keyLength ||
        destEncryptionKey.length != _keyLength) {
      throw const FormatException('Invalid SGI data-encryption key.');
    }
    final header = _parseEnvelope(ciphertext);
    final version = header.version;
    final noncePrefix = header.noncePrefix;
    final clearLength = header.clearLength;
    final chunkCount = header.chunkCount;
    final headerLength = header.headerLength;
    final newPrefix = _randomBytes(_prefixLengthV3);
    await destination.parent.create(recursive: true);
    final output = await destination.open(mode: FileMode.writeOnly);
    try {
      await output.writeFrom(<int>[
        ..._magicV3,
        ...newPrefix,
        ..._uint64(clearLength),
        ..._uint32(_chunkSize),
      ]);
      var offset = headerLength;
      for (var index = 0; index < chunkCount; index++) {
        final size = _chunkLength(clearLength, index);
        final chunk = ciphertext.sublist(offset, offset + size);
        offset += size;
        final tag = ciphertext.sublist(offset, offset + _tagLength);
        offset += _tagLength;
        final clear = await _aead.decrypt(
          SecretBox(chunk, nonce: _nonce(noncePrefix, index), mac: Mac(tag)),
          secretKey: SecretKey(sourceEncryptionKey),
          aad: _associatedData(
            version,
            noncePrefix,
            clearLength,
            index,
            sourceContext ?? '',
          ),
        );
        final box = await _aead.encrypt(
          clear,
          secretKey: SecretKey(destEncryptionKey),
          nonce: _nonce(newPrefix, index),
          aad: _associatedData(
            3,
            newPrefix,
            clearLength,
            index,
            destinationContext,
          ),
        );
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
      }
      await output.flush();
    } finally {
      await output.close();
    }
  }

  Future<Uint8List> decryptBytesWithKey(
    List<int> ciphertext,
    List<int> key, {
    String? context,
  }) async {
    if (key.length != _keyLength) {
      throw const FormatException('Invalid SGI data-encryption key.');
    }
    final header = _parseEnvelope(ciphertext);
    final version = header.version;
    final noncePrefix = header.noncePrefix;
    final clearLength = header.clearLength;
    final chunkCount = header.chunkCount;

    final output = BytesBuilder(copy: false);
    var offset = header.headerLength;
    for (var index = 0; index < chunkCount; index++) {
      final size = _chunkLength(clearLength, index);
      final chunk = ciphertext.sublist(offset, offset + size);
      offset += size;
      final tag = ciphertext.sublist(offset, offset + _tagLength);
      offset += _tagLength;
      final clear = await _aead.decrypt(
        SecretBox(chunk, nonce: _nonce(noncePrefix, index), mac: Mac(tag)),
        secretKey: SecretKey(key),
        aad: _associatedData(
          version,
          noncePrefix,
          clearLength,
          index,
          context ?? '',
        ),
      );
      output.add(clear);
    }
    return output.takeBytes();
  }

  /// Encrypts a plaintext file to [destination] using bounded memory and
  /// authenticates its logical storage [context].
  static const int _isolateThresholdBytes = 8 * 1024 * 1024;

  Future<void> encryptFile(
    File source,
    File destination, {
    required String context,
  }) async {
    final key = _requireKey();
    if (await source.length() >= _isolateThresholdBytes) {
      final sourcePath = source.path;
      final destinationPath = destination.path;
      await Isolate.run(
        () => _encryptFileOnIsolate(sourcePath, destinationPath, context, key),
      );
      return;
    }
    await _encryptFileWithKey(source, destination, context, key);
  }

  static Future<void> _encryptFileOnIsolate(
    String sourcePath,
    String destinationPath,
    String context,
    List<int> key,
  ) {
    final cipher = SecureDataCipher._withKey(key);
    return cipher._encryptFileWithKey(
      File(sourcePath),
      File(destinationPath),
      context,
      key,
    );
  }

  Future<void> _encryptFileWithKey(
    File source,
    File destination,
    String context,
    List<int> key,
  ) async {
    final input = await source.open();
    RandomAccessFile? output;
    try {
      final clearLength = await input.length();
      final noncePrefix = _randomBytes(_prefixLengthV3);
      await destination.parent.create(recursive: true);
      output = await destination.open(mode: FileMode.writeOnly);
      await output.writeFrom(<int>[
        ..._magicV3,
        ...noncePrefix,
        ..._uint64(clearLength),
        ..._uint32(_chunkSize),
      ]);

      final chunkCount = _chunkCount(clearLength);
      var remaining = clearLength;
      for (var index = 0; index < chunkCount; index++) {
        final size = remaining == 0 ? 0 : min(_chunkSize, remaining);
        final clear = await input.read(size);
        if (clear.length != size) {
          throw const FileSystemException(
            'Could not read the full source file for encryption.',
          );
        }
        final box = await _aead.encrypt(
          clear,
          secretKey: SecretKey(key),
          nonce: _nonce(noncePrefix, index),
          aad: _associatedData(3, noncePrefix, clearLength, index, context),
        );
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
        remaining -= size;
      }
      await output.flush();
    } finally {
      await input.close();
      await output?.close();
    }
  }

  /// Re-encrypts a legacy v1 (path-unbound) or v2 (path-bound) file as
  /// SGIENC03 without ever writing cleartext to disk. Memory use remains
  /// bounded to one authenticated block. The [context] authenticates the
  /// destination and, for v2 sources, must be the context the source was
  /// written with (its canonical storage-relative path).
  Future<void> reencryptFile(
    File source,
    File destination, {
    required String context,
  }) async {
    final key = _requireKey();
    final input = await source.open();
    RandomAccessFile? output;
    try {
      final storedLength = await input.length();
      final header = await input.read(_headerLengthV3);
      final sourceVersion = encryptedFormatVersion(header);
      if (sourceVersion != 1 && sourceVersion != 2) {
        throw const FormatException(
          'Invalid legacy SGI encrypted-data header.',
        );
      }
      final sourcePrefixLength = _prefixLengthFor(sourceVersion);
      final oldPrefix = header.sublist(
        _magicV1.length,
        _magicV1.length + sourcePrefixLength,
      );
      final clearLength = _readUint64(
        header,
        _magicV1.length + sourcePrefixLength,
      );
      final chunkSize = _readUint32(
        header,
        _magicV1.length + sourcePrefixLength + 8,
      );
      final sourceHeaderLength = _headerLengthFor(sourceVersion);
      if (chunkSize != _chunkSize || storedLength < sourceHeaderLength) {
        throw const FormatException(
          'Invalid legacy SGI encrypted-data header.',
        );
      }
      final payloadLength = storedLength - sourceHeaderLength;
      if (clearLength > payloadLength) {
        throw const FormatException('Truncated legacy SGI encrypted data.');
      }
      final tagBytesLength = payloadLength - clearLength;
      final chunkCount = _chunkCount(clearLength);
      if (tagBytesLength % _tagLength != 0 ||
          tagBytesLength ~/ _tagLength != chunkCount) {
        throw const FormatException('Truncated legacy SGI encrypted data.');
      }

      final newPrefix = _randomBytes(_prefixLengthV3);
      await destination.parent.create(recursive: true);
      output = await destination.open(mode: FileMode.writeOnly);
      await output.writeFrom(<int>[
        ..._magicV3,
        ...newPrefix,
        ..._uint64(clearLength),
        ..._uint32(_chunkSize),
      ]);

      // The header probe read up to the v3 header length; v1/v2 sources have
      // a shorter header, so rewind to the source's real payload offset.
      if (sourceHeaderLength != _headerLengthV3) {
        await input.setPosition(sourceHeaderLength);
      }

      for (var index = 0; index < chunkCount; index++) {
        final size = _chunkLength(clearLength, index);
        final cipherText = await input.read(size);
        final tag = await input.read(_tagLength);
        if (cipherText.length != size || tag.length != _tagLength) {
          throw const FormatException('Truncated legacy SGI encrypted data.');
        }
        final clear = await _aead.decrypt(
          SecretBox(cipherText, nonce: _nonce(oldPrefix, index), mac: Mac(tag)),
          secretKey: SecretKey(key),
          aad: _associatedData(
            sourceVersion,
            oldPrefix,
            clearLength,
            index,
            sourceVersion == 2 ? context : '',
          ),
        );
        final box = await _aead.encrypt(
          clear,
          secretKey: SecretKey(key),
          nonce: _nonce(newPrefix, index),
          aad: _associatedData(3, newPrefix, clearLength, index, context),
        );
        await output.writeFrom(box.cipherText);
        await output.writeFrom(box.mac.bytes);
      }
      await output.flush();
    } finally {
      await input.close();
      await output?.close();
    }
  }

  /// Decrypts to a file while keeping memory bounded to one 64 KiB block.
  /// Used for large attachments that are opened by an external application.
  Future<void> decryptFileTo(
    File source,
    File destination, {
    String? context,
  }) async {
    final key = _requireKey();
    final input = await source.open();
    RandomAccessFile? output;
    try {
      final storedLength = await input.length();
      if (storedLength < _headerLength) {
        throw const FormatException('Invalid SGI encrypted-data header.');
      }
      final header = await input.read(_headerLengthV3);
      final version = encryptedFormatVersion(header);
      if (version != 1 && version != 2 && version != 3) {
        throw const FormatException('Invalid SGI encrypted-data header.');
      }
      final prefixLength = _prefixLengthFor(version);
      final prefix = header.sublist(
        _magicV1.length,
        _magicV1.length + prefixLength,
      );
      final clearLength = _readUint64(header, _magicV1.length + prefixLength);
      final chunkSize = _readUint32(header, _magicV1.length + prefixLength + 8);
      if (chunkSize != _chunkSize) {
        throw const FormatException(
          'Unsupported SGI encrypted-data chunk size.',
        );
      }
      final headerLength = _headerLengthFor(version);
      final payloadLength = storedLength - headerLength;
      if (clearLength > payloadLength) {
        throw const FormatException(
          'Truncated or malformed SGI encrypted data.',
        );
      }
      final tagBytesLength = payloadLength - clearLength;
      final chunkCount = _chunkCount(clearLength);
      if (tagBytesLength % _tagLength != 0 ||
          tagBytesLength ~/ _tagLength != chunkCount) {
        throw const FormatException(
          'Truncated or malformed SGI encrypted data.',
        );
      }

      await destination.parent.create(recursive: true);
      output = await destination.open(mode: FileMode.writeOnly);
      // The header probe may have over-read for v1/v2 sources.
      if (headerLength != _headerLengthV3) {
        await input.setPosition(headerLength);
      }
      for (var index = 0; index < chunkCount; index++) {
        final size = _chunkLength(clearLength, index);
        final cipherText = await input.read(size);
        final tag = await input.read(_tagLength);
        if (cipherText.length != size || tag.length != _tagLength) {
          throw const FormatException(
            'Truncated or malformed SGI encrypted data.',
          );
        }
        final clear = await _aead.decrypt(
          SecretBox(cipherText, nonce: _nonce(prefix, index), mac: Mac(tag)),
          secretKey: SecretKey(key),
          aad: _associatedData(
            version,
            prefix,
            clearLength,
            index,
            context ?? '',
          ),
        );
        await output.writeFrom(clear);
      }
      await output.flush();
    } finally {
      await input.close();
      await output?.close();
    }
  }

  /// Creates a passphrase-protected envelope for portable backups. The master
  /// data key is never written to the backup in plaintext.
  Future<Map<String, Object>> wrapKeyForBackup(
    String passphrase, {
    Map<String, String> secureValues = const {},
  }) async {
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
    final salt = _randomBytes(16);
    final wrappingKey = SecretKey(
      await _deriveBackupKey(passphrase, salt, _backupKdfIterations),
    );
    final wrappedKey = await _aead.encrypt(
      _requireKey(),
      secretKey: wrappingKey,
      aad: utf8.encode(_backupKeyAad),
    );
    final wrappedValues = await _aead.encrypt(
      utf8.encode(jsonEncode(secureValues)),
      secretKey: wrappingKey,
      aad: utf8.encode(_backupMetadataAad),
    );
    return <String, Object>{
      'version': 1,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': _backupKdfIterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(wrappedKey.nonce),
      'cipherText': base64Encode(wrappedKey.cipherText),
      'mac': base64Encode(wrappedKey.mac.bytes),
      'secureValues': <String, String>{
        'nonce': base64Encode(wrappedValues.nonce),
        'cipherText': base64Encode(wrappedValues.cipherText),
        'mac': base64Encode(wrappedValues.mac.bytes),
      },
    };
  }

  /// Unwraps a backup key after authenticating its passphrase.
  Future<Uint8List> unwrapBackupKey(
    Map<String, dynamic> envelope,
    String passphrase,
  ) async {
    if (envelope['version'] != 1 || envelope['kdf'] != 'PBKDF2-HMAC-SHA256') {
      throw const FormatException('Unsupported encrypted backup key format.');
    }
    final iterations = envelope['iterations'];
    if (iterations is! int ||
        iterations < _minimumBackupKdfIterations ||
        iterations > _maximumBackupKdfIterations) {
      throw const FormatException('Invalid backup key-derivation parameters.');
    }
    final salt = _decodeBase64(envelope['salt'], 'Backup salt');
    final nonce = _decodeBase64(envelope['nonce'], 'Backup nonce');
    final cipherText = _decodeBase64(
      envelope['cipherText'],
      'Wrapped backup key',
    );
    final mac = _decodeBase64(envelope['mac'], 'Backup authentication tag');
    if (salt.length != 16 || nonce.length != 12 || mac.length != _tagLength) {
      throw const FormatException('Invalid encrypted backup key envelope.');
    }

    final wrappingKey = SecretKey(
      await _deriveBackupKey(passphrase, salt, iterations),
    );
    final clearKey = await _aead.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
      secretKey: wrappingKey,
      aad: utf8.encode(_backupKeyAad),
    );
    if (clearKey.length != _keyLength) {
      throw const FormatException('Invalid data-encryption key in backup.');
    }
    return Uint8List.fromList(clearKey);
  }

  /// Unwraps sensitive platform-backed values (such as the PIN verifier)
  /// protected by the same portable-backup passphrase.
  Future<Map<String, String>> unwrapBackupSecureValues(
    Map<String, dynamic> envelope,
    String passphrase,
  ) async {
    final rawSecureValues = envelope['secureValues'];
    if (rawSecureValues == null) return <String, String>{};
    if (rawSecureValues is! Map) {
      throw const FormatException('Invalid encrypted backup metadata.');
    }
    final iterations = envelope['iterations'];
    if (iterations is! int ||
        iterations < _minimumBackupKdfIterations ||
        iterations > _maximumBackupKdfIterations) {
      throw const FormatException('Invalid backup key-derivation parameters.');
    }
    final salt = _decodeBase64(envelope['salt'], 'Backup salt');
    if (salt.length != 16) {
      throw const FormatException('Invalid encrypted backup salt.');
    }
    final metadata = Map<String, dynamic>.from(rawSecureValues);
    final nonce = _decodeBase64(metadata['nonce'], 'Backup metadata nonce');
    final cipherText = _decodeBase64(
      metadata['cipherText'],
      'Encrypted backup metadata',
    );
    final mac = _decodeBase64(metadata['mac'], 'Backup metadata tag');
    if (nonce.length != 12 || mac.length != _tagLength) {
      throw const FormatException('Invalid encrypted backup metadata.');
    }

    final wrappingKey = SecretKey(
      await _deriveBackupKey(passphrase, salt, iterations),
    );
    final clear = await _aead.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
      secretKey: wrappingKey,
      aad: utf8.encode(_backupMetadataAad),
    );
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map) {
      throw const FormatException('Invalid decrypted backup metadata.');
    }
    final values = <String, String>{};
    for (final entry in decoded.entries) {
      if (entry.key is! String || entry.value is! String) {
        throw const FormatException('Invalid decrypted backup metadata value.');
      }
      values[entry.key as String] = entry.value as String;
    }
    return values;
  }

  /// Derives the backup wrapping key on a worker isolate so the UI keeps
  /// painting while PBKDF2 runs. The PIN verifier uses the same approach.
  static Future<List<int>> _deriveBackupKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) => Isolate.run(() async {
    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: _keyLength * 8,
    );
    final key = await kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
    return key.extractBytes();
  });

  /// Persists a key recovered from a password-protected portable backup.
  Future<void> installKey(List<int> key) async {
    if (key.length != _keyLength) {
      throw const FormatException('Invalid data-encryption key length.');
    }
    await _secureStore.write(_keyStoreName, base64Encode(key));
    _key = List<int>.unmodifiable(key);
  }

  /// Stable, non-secret digest used to check that a restored journal belongs
  /// to the key currently installed in the platform secure store.
  Future<String> keyFingerprint(List<int> key) async {
    if (key.length != _keyLength) {
      throw const FormatException('Invalid data-encryption key length.');
    }
    final digest = await Sha256().hash(key);
    return base64UrlEncode(digest.bytes);
  }

  /// Fingerprint of the key currently stored by the platform, or null when
  /// the store is missing or unreadable.
  Future<String?> storedKeyFingerprint() async {
    try {
      final stored = await _secureStore.read(_keyStoreName);
      if (stored == null) return null;
      final key = _decodeBase64(stored, 'Stored data-encryption key');
      if (key.length != _keyLength) return null;
      return await keyFingerprint(key);
    } on Object {
      return null;
    }
  }

  /// Parses and bounds an SGIENC header before any length arithmetic. Apart
  /// from rejecting impossible files early, this prevents integer overflow in
  /// chunk/tag size calculations on native platforms.
  ({
    int version,
    List<int> noncePrefix,
    int clearLength,
    int chunkCount,
    int headerLength,
  })
  _parseEnvelope(List<int> ciphertext) {
    final version = encryptedFormatVersion(ciphertext);
    if (version != 1 && version != 2 && version != 3) {
      throw const FormatException('Invalid SGI encrypted-data header.');
    }
    final magic = _magicFor(version);
    final prefixLength = _prefixLengthFor(version);
    final headerLength = _headerLengthFor(version);
    if (ciphertext.length < headerLength) {
      throw const FormatException('Truncated or malformed SGI encrypted data.');
    }
    final noncePrefix = ciphertext.sublist(
      magic.length,
      magic.length + prefixLength,
    );
    final clearLength = _readUint64(ciphertext, magic.length + prefixLength);
    final chunkSize = _readUint32(ciphertext, magic.length + prefixLength + 8);
    if (chunkSize != _chunkSize) {
      throw const FormatException('Unsupported SGI encrypted-data chunk size.');
    }
    final payloadLength = ciphertext.length - headerLength;
    if (clearLength > payloadLength) {
      throw const FormatException('Truncated or malformed SGI encrypted data.');
    }
    final tagBytesLength = payloadLength - clearLength;
    final chunkCount = _chunkCount(clearLength);
    if (tagBytesLength % _tagLength != 0 ||
        tagBytesLength ~/ _tagLength != chunkCount) {
      throw const FormatException('Truncated or malformed SGI encrypted data.');
    }
    return (
      version: version,
      noncePrefix: noncePrefix,
      clearLength: clearLength,
      chunkCount: chunkCount,
      headerLength: headerLength,
    );
  }

  List<int> _requireKey() {
    final key = _key;
    if (key == null) {
      throw StateError('SecureDataCipher.initialize must complete before use.');
    }
    return key;
  }

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256), growable: false);

  bool _hasMagic(List<int> bytes, List<int> magic) {
    if (bytes.length < magic.length) return false;
    for (var index = 0; index < magic.length; index++) {
      if (bytes[index] != magic[index]) return false;
    }
    return true;
  }

  int _chunkCount(int length) =>
      length <= 0 ? 1 : ((length - 1) ~/ _chunkSize) + 1;

  int _chunkLength(int totalLength, int index) {
    if (totalLength == 0) return 0;
    return min(_chunkSize, totalLength - index * _chunkSize);
  }

  List<int> _nonce(List<int> prefix, int index) => <int>[
    ...prefix,
    ..._uint32(index),
  ];

  List<int> _associatedData(
    int version,
    List<int> prefix,
    int totalLength,
    int index,
    String context,
  ) {
    if (version == 1) {
      // Preserve the exact v1 AAD layout for existing on-device files and
      // exported backups until their migration completes.
      return <int>[
        ..._magicV1,
        ...prefix,
        ..._uint64(totalLength),
        ..._uint32(_chunkSize),
        ..._uint32(index),
      ];
    }
    final contextBytes = utf8.encode(context);
    return <int>[
      ..._magicFor(version),
      ..._uint32(contextBytes.length),
      ...contextBytes,
      ...prefix,
      ..._uint64(totalLength),
      ..._uint32(_chunkSize),
      ..._uint32(index),
    ];
  }

  List<int> _magicFor(int version) {
    switch (version) {
      case 1:
        return _magicV1;
      case 2:
        return _magicV2;
      case 3:
        return _magicV3;
      default:
        throw ArgumentError.value(
          version,
          'version',
          'Unknown SGI cipher format',
        );
    }
  }

  List<int> _uint32(int value) => <int>[
    (value >> 24) & 0xff,
    (value >> 16) & 0xff,
    (value >> 8) & 0xff,
    value & 0xff,
  ];

  List<int> _uint64(int value) => <int>[
    for (var shift = 56; shift >= 0; shift -= 8) (value >> shift) & 0xff,
  ];

  int _readUint32(List<int> bytes, int offset) {
    if (offset < 0 || offset + 4 > bytes.length) {
      throw const FormatException('Truncated SGI encrypted-data header.');
    }
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }

  int _readUint64(List<int> bytes, int offset) {
    if (offset < 0 || offset + 8 > bytes.length) {
      throw const FormatException('Truncated SGI encrypted-data header.');
    }
    var value = 0;
    for (var index = 0; index < 8; index++) {
      value = (value << 8) | bytes[offset + index];
    }
    if (value < 0) {
      throw const FormatException('Unsupported encrypted file size.');
    }
    return value;
  }

  List<int> _decodeBase64(Object? value, String label) {
    if (value is! String) throw FormatException('$label is missing.');
    try {
      return base64Decode(value);
    } on FormatException {
      throw FormatException('$label is not valid base64.');
    }
  }
}

class _NoopSecureValueStore implements SecureValueStore {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}

class SecureDataKeyUnavailableException implements Exception {
  const SecureDataKeyUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}
