// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/backup_passphrase_policy.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';

import '../helpers/legacy_cipher_fixtures.dart';
import '../helpers/memory_secure_value_store.dart';

void main() {
  group('SecureDataCipher', () {
    test('round-trips empty and multi-chunk payloads', () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);

      for (final cleartext in <List<int>>[
        <int>[],
        List<int>.generate(150000, (index) => index % 251),
      ]) {
        final encrypted = await cipher.encryptBytes(cleartext);
        expect(cipher.encryptedFormatVersion(encrypted), isNot(0));
        expect(await cipher.decryptBytes(encrypted), cleartext);
      }
    });

    test('path-bound ciphertext authenticates its logical storage name',
        () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      final cleartext = List<int>.generate(150000, (index) => index % 239);
      final encrypted = await cipher.encryptBytes(
        cleartext,
        context: 'attachments/one.bin',
      );

      expect(cipher.encryptedFormatVersion(encrypted), 3);
      expect(
        await cipher.decryptBytes(
          encrypted,
          context: 'attachments/one.bin',
        ),
        cleartext,
      );
      await expectLater(
        cipher.decryptBytes(encrypted, context: 'attachments/two.bin'),
        throwsA(anything),
      );
      await expectLater(
        cipher.decryptBytes(encrypted),
        throwsA(anything),
      );
    });

    test('authenticates ciphertext and rejects tampering', () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      final encrypted = await cipher.encryptBytes(List<int>.filled(1024, 42));
      encrypted[28] ^= 1;

      await expectLater(cipher.decryptBytes(encrypted), throwsA(anything));
    });

    test('rejects impossible encrypted lengths before size arithmetic',
        () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      final malformed = await cipher.encryptBytes(<int>[]);
      // SGIENC01 header length is stored as an unsigned 64-bit integer. Use
      // the largest positive signed value while leaving the body tiny.
      malformed.setRange(16, 24, const [
        0x7f,
        0xff,
        0xff,
        0xff,
        0xff,
        0xff,
        0xff,
        0xff,
      ]);

      await expectLater(
        cipher.decryptBytes(malformed),
        throwsA(isA<FormatException>()),
      );
    });

    test('fails closed if ciphertext exists without the local key', () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());

      await expectLater(
        cipher.initialize(containsEncryptedFiles: true),
        throwsA(isA<SecureDataKeyUnavailableException>()),
      );
    });

    test('SGIENC03 binds the context with a 96-bit record prefix', () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      final cleartext = List<int>.generate(200000, (index) => index % 241);
      final encrypted = await cipher.encryptBytes(
        cleartext,
        context: 'documents/a.json',
      );

      // Header: magic 8 + prefix 12 + length 8 + chunk size 4.
      expect(encrypted.length, greaterThanOrEqualTo(32));
      expect(cipher.encryptedFormatVersion(encrypted), 3);
      final magic = encrypted.sublist(0, 8);
      expect(String.fromCharCodes(magic), 'SGIENC03');
      expect(
        await cipher.decryptBytes(
          encrypted,
          context: 'documents/a.json',
        ),
        cleartext,
      );
      await expectLater(
        cipher.decryptBytes(encrypted, context: 'documents/b.json'),
        throwsA(anything),
      );
    });

    test('decrypts SGIENC01 and SGIENC02 payloads produced by earlier versions',
        () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);

      // v1: no context. v2: path-bound. Both legacy shapes stay readable.
      final v1 = await encryptWithLegacyLayout(
        cipher,
        version: LegacyCipherVersion.v1,
        context: '',
        cleartext: legacyFixtureCleartext(),
      );
      final v2 = await encryptWithLegacyLayout(
        cipher,
        version: LegacyCipherVersion.v2,
        context: 'attachments/legacy.bin',
        cleartext: legacyFixtureCleartext(),
      );

      expect(cipher.encryptedFormatVersion(v1), 1);
      expect(cipher.encryptedFormatVersion(v2), 2);
      expect(await cipher.decryptBytes(v1), legacyFixtureCleartext());
      expect(
        await cipher.decryptBytes(v2, context: 'attachments/legacy.bin'),
        legacyFixtureCleartext(),
      );
      await expectLater(
        cipher.decryptBytes(v2, context: 'attachments/other.bin'),
        throwsA(anything),
      );
    });

    test('flags a damaged v3-shaped header as encrypted-looking', () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      final damaged = List<int>.filled(64, 0);
      // Corrupt magic, but keep the chunk-size field where SGIENC03 stores it.
      damaged.setRange(28, 32, [0x00, 0x01, 0x00, 0x00]); // 65536
      expect(cipher.encryptedFormatVersion(damaged), -1);
      expect(cipher.looksLikeEncryptedBytes(damaged), isTrue);
    });

    test('record prefixes do not repeat across writes (96-bit space)',
        () async {
      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      final prefixes = <String>{};
      for (var i = 0; i < 512; i++) {
        final encrypted = await cipher.encryptBytes(
          List<int>.filled(i, 7),
          context: 'documents/n-$i.json',
        );
        prefixes.add(base64Encode(encrypted.sublist(8, 20)));
      }
      // 512 draws from a 96-bit space must not collide; the point is the
      // prefix length itself, not birthday-bound mathematics.
      expect(prefixes.length, 512);
    });

    test('passphrase minimum counts Unicode code points', () async {
      final sixEmoji = List.filled(6, '😀').join();
      final twelveEmoji = List.filled(12, '😀').join();

      expect(BackupPassphrasePolicy.characterCount(sixEmoji), 6);
      expect(BackupPassphrasePolicy.meetsMinimum(sixEmoji), isFalse);
      expect(BackupPassphrasePolicy.meetsMinimum(twelveEmoji), isTrue);
      expect(BackupPassphrasePolicy.isProvidedForRestore(sixEmoji), isTrue);
      expect(BackupPassphrasePolicy.isProvidedForRestore(''), isFalse);

      final cipher = SecureDataCipher(secureStore: MemorySecureValueStore());
      await cipher.initialize(containsEncryptedFiles: false);
      await expectLater(
        cipher.wrapKeyForBackup(sixEmoji),
        throwsArgumentError,
      );
    });

    test('wraps the local key and secure metadata with a passphrase',
        () async {
      final source = SecureDataCipher(
        secureStore: MemorySecureValueStore(),
      );
      await source.initialize(containsEncryptedFiles: false);
      final payload = Uint8List.fromList([1, 2, 3, 4, 5]);
      final encryptedPayload = await source.encryptBytes(payload);
      final envelope = await source.wrapKeyForBackup(
        'a long recovery phrase',
        secureValues: const {'sgi.app-lock.pin-hash.v1': 'test-verifier'},
      );

      expect(envelope['iterations'], 600000);

      final destination = SecureDataCipher(
        secureStore: MemorySecureValueStore(),
      );
      await destination.initialize(containsEncryptedFiles: false);
      final recoveredKey = await destination.unwrapBackupKey(
        envelope,
        'a long recovery phrase',
      );

      expect(
        await destination.decryptBytesWithKey(encryptedPayload, recoveredKey),
        payload,
      );
      expect(
        await destination.unwrapBackupSecureValues(
          envelope,
          'a long recovery phrase',
        ),
        {'sgi.app-lock.pin-hash.v1': 'test-verifier'},
      );
      await expectLater(
        destination.unwrapBackupKey(envelope, 'the wrong recovery phrase'),
        throwsA(anything),
      );
    });
    test('rejects malformed backup envelopes before deriving keys', () async {
      final source = SecureDataCipher(secureStore: MemorySecureValueStore());
      await source.initialize(containsEncryptedFiles: false);
      final envelope = await source.wrapKeyForBackup('a long recovery phrase');
      final destination = SecureDataCipher(
        secureStore: MemorySecureValueStore(),
      );
      await destination.initialize(containsEncryptedFiles: false);

      final invalidEnvelopes = <Map<String, dynamic>>[
        <String, dynamic>{...envelope, 'version': 2},
        <String, dynamic>{...envelope, 'kdf': 'scrypt'},
        <String, dynamic>{...envelope, 'iterations': 99999},
        <String, dynamic>{...envelope, 'iterations': 1000001},
        <String, dynamic>{...envelope, 'salt': 'AAAA'},
        <String, dynamic>{...envelope, 'nonce': 'AAAA'},
        <String, dynamic>{...envelope, 'mac': 'AAAA'},
      ];
      for (final candidate in invalidEnvelopes) {
        await expectLater(
          destination.unwrapBackupKey(candidate, 'a long recovery phrase'),
          throwsA(isA<FormatException>()),
          reason: candidate.toString(),
        );
      }

      final withoutSecureValues = <String, dynamic>{...envelope}
        ..remove('secureValues');
      expect(
        await destination.unwrapBackupSecureValues(
          withoutSecureValues,
          'a long recovery phrase',
        ),
        isEmpty,
      );
      final secureValues = Map<String, dynamic>.from(
        envelope['secureValues'] as Map,
      );
      await expectLater(
        destination.unwrapBackupSecureValues(
          <String, dynamic>{...envelope, 'secureValues': 'bad'},
          'a long recovery phrase',
        ),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        destination.unwrapBackupSecureValues(
          <String, dynamic>{
            ...envelope,
            'secureValues': <String, dynamic>{
              ...secureValues,
              'nonce': 'AAAA',
            },
          },
          'a long recovery phrase',
        ),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        destination.unwrapBackupSecureValues(
          <String, dynamic>{...envelope, 'iterations': 1},
          'a long recovery phrase',
        ),
        throwsA(isA<FormatException>()),
      );
    });

  });
}
