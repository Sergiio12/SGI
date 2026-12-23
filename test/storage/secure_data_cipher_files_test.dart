// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';

import '../helpers/legacy_cipher_fixtures.dart';
import '../helpers/memory_secure_value_store.dart';

/// Covers the **file-level and key-lifecycle** half of [SecureDataCipher].
///
/// `test/storage/secure_data_cipher_test.dart` already exercises the byte-level
/// API (`encryptBytes` / `decryptBytes` / backup envelopes). What was missing is
/// everything that actually touches a file on disk: `encryptFile`,
/// `decryptFileTo`, `reencryptFile` (the legacy-format migration), the format
/// probes and `installKey`. Those are the paths a data-loss bug would live in,
/// so they get their own executable contract here.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sgi_cipher_files_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SecureDataCipher newCipher() =>
      SecureDataCipher(secureStore: MemorySecureValueStore());

  /// Test-side replacement for the removed convenience reader. The production
  /// path for large files is [SecureDataCipher.decryptFileTo].
  Future<List<int>> decryptFile(
    SecureDataCipher cipher,
    File file, {
    String? context,
  }) async => cipher.decryptBytes(await file.readAsBytes(), context: context);

  Future<bool> looksEncrypted(SecureDataCipher cipher, File file) async {
    if (!await file.exists()) return false;
    return cipher.encryptedFormatVersion(await file.readAsBytes()) != 0;
  }

  File fileIn(String name) => File('${tempDir.path}/$name');

  Future<File> writePlaintext(String name, List<int> bytes) async {
    final file = fileIn(name);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    return file;
  }

  test('streams byte encryption and transcoding to files', () async {
    final cipher = newCipher();
    await cipher.initialize(containsEncryptedFiles: false);
    final cleartext = List<int>.generate(150000, (index) => index % 251);

    final direct = fileIn('direct.bin');
    await cipher.encryptBytesToFile(
      cleartext,
      direct,
      context: 'attachments/direct.bin',
    );
    expect(
      await cipher.decryptBytes(
        await direct.readAsBytes(),
        context: 'attachments/direct.bin',
      ),
      cleartext,
    );

    final source = await cipher.encryptBytes(
      cleartext,
      context: 'documents/transcoded.json',
    );
    final destinationKey = List<int>.generate(32, (index) => index + 1);
    final transcoded = fileIn('transcoded.bin');
    await cipher.transcodeBytesToFile(
      source,
      transcoded,
      destinationKey: destinationKey,
      sourceContext: 'documents/transcoded.json',
      destinationContext: 'documents/transcoded.json',
    );
    final rewritten = await transcoded.readAsBytes();
    expect(cipher.encryptedFormatVersion(rewritten), 3);
    expect(
      await cipher.decryptBytesWithKey(
        rewritten,
        destinationKey,
        context: 'documents/transcoded.json',
      ),
      cleartext,
    );
  });

  test('a truncated encrypted header reports a FormatException', () async {
    final cipher = newCipher();
    await cipher.initialize(containsEncryptedFiles: false);
    final encrypted = await cipher.encryptBytes(
      utf8.encode('hello'),
      context: 'documents/truncated.json',
    );
    final file = await writePlaintext(
      'truncated.bin',
      encrypted.sublist(0, 20),
    );

    await expectLater(cipher.clearTextLength(file), throwsFormatException);
  });

  group('key lifecycle', () {
    test('isInitialized flips only after initialize', () async {
      final cipher = newCipher();

      expect(cipher.isInitialized, isFalse);

      await cipher.initialize(containsEncryptedFiles: false);

      expect(cipher.isInitialized, isTrue);
    });

    test(
      'installKey accepts a 32-byte key and rejects any other length',
      () async {
        final cipher = newCipher();
        await cipher.initialize(containsEncryptedFiles: false);

        final key = List<int>.generate(32, (index) => index % 256);
        await cipher.installKey(key);

        final encrypted = await cipher.encryptBytes(<int>[7, 8, 9]);
        expect(await cipher.decryptBytes(encrypted), <int>[7, 8, 9]);

        await expectLater(
          cipher.installKey(List<int>.filled(16, 1)),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'a key installed in one instance decrypts what another encrypted',
      () async {
        final source = newCipher();
        await source.initialize(containsEncryptedFiles: false);
        final key = List<int>.generate(32, (index) => 255 - index);
        await source.installKey(key);
        final encrypted = await source.encryptBytes(<int>[1, 2, 3]);

        final destination = newCipher();
        await destination.initialize(containsEncryptedFiles: false);

        expect(await destination.decryptBytesWithKey(encrypted, key), <int>[
          1,
          2,
          3,
        ]);
      },
    );
  });

  group('format probes', () {
    test(
      'looksLikeEncryptedBytes classifies plaintext, both versions and damage',
      () async {
        final cipher = newCipher();
        await cipher.initialize(containsEncryptedFiles: false);

        final legacy = await cipher.encryptBytes(<int>[1, 2, 3]);
        final bound = await cipher.encryptBytes(<int>[
          1,
          2,
          3,
        ], context: 'notes/a.json');
        // Corrupt the magic: the chunk-size field still marks it as an SGI
        // payload even when the magic bytes cannot be trusted.
        final damaged = Uint8List.fromList(bound)
          ..setRange(0, 4, <int>[0, 0, 0, 0]);

        expect(cipher.looksLikeEncryptedBytes(<int>[1, 2, 3]), isFalse);
        expect(cipher.looksLikeEncryptedBytes(legacy), isTrue);
        expect(cipher.looksLikeEncryptedBytes(bound), isTrue);
        expect(cipher.looksLikeEncryptedBytes(damaged), isTrue);

        expect(cipher.encryptedFormatVersion(legacy), 1);
        expect(cipher.encryptedFormatVersion(bound), 3);
        expect(cipher.encryptedFormatVersion(damaged), -1);
      },
    );

    test(
      'fileFormatVersion reads the header without loading the file',
      () async {
        final cipher = newCipher();
        await cipher.initialize(containsEncryptedFiles: false);

        final plaintext = await writePlaintext('plain.bin', <int>[1, 2, 3, 4]);
        final bound = await writePlaintext(
          'bound.bin',
          await cipher.encryptBytes(<int>[9], context: 'notes/b.json'),
        );
        final tiny = await writePlaintext('tiny.bin', <int>[83]);

        expect(await cipher.fileFormatVersion(plaintext), 0);
        expect(await looksEncrypted(cipher, plaintext), isFalse);
        expect(await cipher.fileFormatVersion(bound), 3);
        expect(await looksEncrypted(cipher, bound), isTrue);

        // A file shorter than the magic cannot be a payload, and a missing file
        // is not an error: migration asks before writing anything.
        expect(await cipher.fileFormatVersion(tiny), 0);
        expect(await cipher.fileFormatVersion(fileIn('missing.bin')), 0);
        expect(await looksEncrypted(cipher, fileIn('missing.bin')), isFalse);
      },
    );
  });

  group('file encryption', () {
    test('round-trips a file and binds it to its logical path', () async {
      final cipher = newCipher();
      await cipher.initialize(containsEncryptedFiles: false);
      final source = await writePlaintext(
        'doc.bin',
        List<int>.generate(500, (i) => i % 251),
      );
      final destination = fileIn('doc.bin.enc');

      await cipher.encryptFile(source, destination, context: 'notes/doc.bin');

      expect(await destination.exists(), isTrue);
      expect(await looksEncrypted(cipher, destination), isTrue);
      expect(
        await decryptFile(cipher, destination, context: 'notes/doc.bin'),
        await source.readAsBytes(),
      );

      // The ciphertext must not be the plaintext, and a different logical path
      // must not authenticate.
      expect(
        await destination.readAsBytes(),
        isNot(await source.readAsBytes()),
      );
      await expectLater(
        decryptFile(cipher, destination, context: 'notes/other.bin'),
        throwsA(anything),
      );
      await expectLater(decryptFile(cipher, destination), throwsA(anything));
    });

    test('decrypts a file to disk without buffering it in memory', () async {
      final cipher = newCipher();
      await cipher.initialize(containsEncryptedFiles: false);
      final bytes = List<int>.generate(150000, (index) => index % 251);
      final source = await writePlaintext('stream.bin', bytes);
      final encrypted = fileIn('stream.bin.enc');
      await cipher.encryptFile(source, encrypted, context: 'notes/stream.bin');

      final restored = File('${tempDir.path}/nested/stream.bin');
      await cipher.decryptFileTo(
        encrypted,
        restored,
        context: 'notes/stream.bin',
      );
      expect(await restored.readAsBytes(), bytes);

      await expectLater(
        cipher.decryptFileTo(
          encrypted,
          fileIn('wrong-context.bin'),
          context: 'notes/other.bin',
        ),
        throwsA(anything),
      );
    });

    test('round-trips an empty file and a multi-chunk file', () async {
      final cipher = newCipher();
      await cipher.initialize(containsEncryptedFiles: false);

      final empty = await writePlaintext('empty.bin', <int>[]);
      await cipher.encryptFile(empty, fileIn('empty.bin.enc'), context: 'e');
      expect(
        await decryptFile(cipher, fileIn('empty.bin.enc'), context: 'e'),
        isEmpty,
      );

      // 150_000 bytes spans three 64 KiB authenticated chunks.
      final big = List<int>.generate(150000, (index) => index % 251);
      final source = await writePlaintext('big.bin', big);
      await cipher.encryptFile(source, fileIn('big.bin.enc'), context: 'b');
      expect(
        await decryptFile(cipher, fileIn('big.bin.enc'), context: 'b'),
        big,
      );
    });

    test(
      'a tampered chunk is rejected instead of yielding partial data',
      () async {
        final cipher = newCipher();
        await cipher.initialize(containsEncryptedFiles: false);
        final source = await writePlaintext(
          'tamper.bin',
          List<int>.filled(2048, 7),
        );
        final destination = fileIn('tamper.bin.enc');
        await cipher.encryptFile(source, destination, context: 'tamper.bin');

        final bytes = await destination.readAsBytes();
        bytes[bytes.length - 20] ^= 0xFF;
        await destination.writeAsBytes(bytes);

        await expectLater(
          decryptFile(cipher, destination, context: 'tamper.bin'),
          throwsA(anything),
        );
      },
    );

    test('encryptFile creates the destination directory', () async {
      final cipher = newCipher();
      await cipher.initialize(containsEncryptedFiles: false);
      final source = await writePlaintext('nested-src.bin', <int>[1, 2, 3]);
      final destination = File('${tempDir.path}/a/b/c/nested.bin.enc');

      await cipher.encryptFile(source, destination, context: 'nested.bin');

      expect(await destination.exists(), isTrue);
    });
  });

  group('legacy migration', () {
    test(
      'reencryptFile converts a path-unbound file into an SGIENC03 one',
      () async {
        final cipher = newCipher();
        await cipher.initialize(containsEncryptedFiles: false);

        // No context on encryptBytes produces the legacy SGIENC01 format.
        final payload = List<int>.generate(70000, (index) => index % 241);
        final legacyFile = await writePlaintext(
          'legacy.bin',
          await cipher.encryptBytes(payload),
        );
        expect(await cipher.fileFormatVersion(legacyFile), 1);

        final migrated = fileIn('legacy.bin.v3');
        await cipher.reencryptFile(
          legacyFile,
          migrated,
          context: 'notes/doc.bin',
        );

        expect(await cipher.fileFormatVersion(migrated), 3);
        expect(
          await decryptFile(cipher, migrated, context: 'notes/doc.bin'),
          payload,
        );
        // The migrated file is bound: it no longer decrypts without its path.
        await expectLater(decryptFile(cipher, migrated), throwsA(anything));
        // The source is untouched, so an interrupted migration is recoverable.
        expect(await cipher.fileFormatVersion(legacyFile), 1);
        expect(
          await cipher.decryptBytes(await legacyFile.readAsBytes()),
          payload,
        );
      },
    );

    test('reencryptFile also converts SGIENC02 sources to SGIENC03', () async {
      final cipher = newCipher();
      await cipher.initialize(containsEncryptedFiles: false);

      final payload = List<int>.generate(70000, (index) => index % 199);
      final v2File = await writePlaintext(
        'v2.bin',
        await encryptWithLegacyLayout(
          cipher,
          version: LegacyCipherVersion.v2,
          context: 'notes/doc.bin',
          cleartext: payload,
        ),
      );
      expect(await cipher.fileFormatVersion(v2File), 2);

      final migrated = fileIn('v2.bin.v3');
      await cipher.reencryptFile(v2File, migrated, context: 'notes/doc.bin');

      expect(await cipher.fileFormatVersion(migrated), 3);
      expect(
        await decryptFile(cipher, migrated, context: 'notes/doc.bin'),
        payload,
      );
      await expectLater(
        decryptFile(cipher, migrated, context: 'notes/other.bin'),
        throwsA(anything),
      );
    });

    test('reencryptFile refuses a file that is not legacy SGIENC01', () async {
      final cipher = newCipher();
      await cipher.initialize(containsEncryptedFiles: false);

      final plaintext = await writePlaintext('not-encrypted.bin', <int>[1, 2]);
      final alreadyBound = await writePlaintext(
        'already.bin',
        await cipher.encryptBytes(<int>[1, 2], context: 'x'),
      );

      await expectLater(
        cipher.reencryptFile(plaintext, fileIn('out.bin'), context: 'x'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        cipher.reencryptFile(alreadyBound, fileIn('out2.bin'), context: 'x'),
        throwsA(isA<FormatException>()),
      );
      expect(await fileIn('out.bin').exists(), isFalse);
    });
  });
}
