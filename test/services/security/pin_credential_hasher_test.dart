// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/services/security/pin_credential_hasher.dart';

/// The PIN verifier is what stands between a person holding the device and the
/// encrypted store, and it had no test at all. The properties that matter are
/// not "does it hash" but the rejection paths: a malformed or tampered stored
/// hash must fail closed, never throw, and never accept a wrong PIN.
void main() {
  const pin = '246810';
  const otherPin = '135791';

  String base64Of(int length, [int fill = 7]) =>
      base64Encode(List<int>.filled(length, fill));

  /// Builds a verifier string without deriving anything, so the rejection paths
  /// can be tested without paying for a real key derivation.
  String verifier(String iterations, String salt, String digest) =>
      ['pbkdf2-sha256', iterations, salt, digest].join(r'$');

  Future<String> legacyHexFor(String value) async {
    final digest = await Sha256().hash(utf8.encode(value));
    return digest.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  group('hash', () {
    test('produces the documented four-part verifier', () async {
      final stored = await PinCredentialHasher.hash(pin);
      final parts = stored.split(r'$');

      expect(parts, hasLength(4));
      expect(parts[0], 'pbkdf2-sha256');
      expect(int.parse(parts[1]), greaterThanOrEqualTo(10000));
      expect(base64Decode(parts[2]), hasLength(16));
      expect(base64Decode(parts[3]), hasLength(32));
      expect(PinCredentialHasher.isValidVerifier(stored), isTrue);
      expect(PinCredentialHasher.isLegacy(stored), isFalse);
    });

    test('salts every call, so equal PINs get different verifiers', () async {
      final first = await PinCredentialHasher.hash(pin);
      final second = await PinCredentialHasher.hash(pin);

      expect(first, isNot(second));
      // Both must still verify the same PIN.
      expect(await PinCredentialHasher.verify(pin, first), isTrue);
      expect(await PinCredentialHasher.verify(pin, second), isTrue);
    });
  });

  group('verify', () {
    test('accepts the right PIN and rejects a wrong one', () async {
      final stored = await PinCredentialHasher.hash(pin);

      expect(await PinCredentialHasher.verify(pin, stored), isTrue);
      expect(await PinCredentialHasher.verify(otherPin, stored), isFalse);
      expect(await PinCredentialHasher.verify('', stored), isFalse);
    });

    test('rejects a missing or empty stored hash', () async {
      expect(await PinCredentialHasher.verify(pin, null), isFalse);
      expect(await PinCredentialHasher.verify(pin, ''), isFalse);
    });

    test('rejects malformed verifiers instead of throwing', () async {
      final salt = base64Of(16);
      final digest = base64Of(32);

      // Raw strings on purpose: these must stay literal text, not interpolation.
      final cases = <String?>[
        'not-a-verifier',
        'pbkdf2-sha256',
        r'pbkdf2-sha256$120000$onlysalt',
        'pbkdf2-sha256\$120000\$\$$digest',
        r'pbkdf2-sha256$notanumber$' + salt + r'$' + digest,
        r'pbkdf2-sha256$120000$!!!not-base64!!!$' + digest,
        r'pbkdf2-sha256$120000$' + salt + r'$!!!not-base64!!!',
        r'sha256$120000$' + salt + r'$' + digest,
      ];

      for (final stored in cases) {
        expect(
          await PinCredentialHasher.verify(pin, stored),
          isFalse,
          reason: 'stored hash: $stored',
        );
      }
    });

    test('rejects iteration counts outside the accepted band', () async {
      // The band exists so a tampered file cannot ask for a trivially cheap
      // derivation (or for an unbounded one that hangs unlock).
      for (final iterations in <String>['0', '9999', '500001', '99999999']) {
        final stored = verifier(iterations, base64Of(16), base64Of(32));
        expect(
          await PinCredentialHasher.verify(pin, stored),
          isFalse,
          reason: 'iterations: $iterations',
        );
      }
    });

    test('rejects a verifier with the wrong salt or digest length', () async {
      final stored = verifier('120000', base64Of(8), base64Of(32));
      final shortDigest = verifier('120000', base64Of(16), base64Of(16));

      expect(await PinCredentialHasher.verify(pin, stored), isFalse);
      expect(await PinCredentialHasher.verify(pin, shortDigest), isFalse);
    });

    test('rejects a verifier whose digest was altered', () async {
      final stored = await PinCredentialHasher.hash(pin);
      final parts = stored.split(r'$');
      final tamperedDigest = base64Encode(<int>[
        for (var index = 0; index < 32; index++) index,
      ]);
      final tampered = [
        parts[0],
        parts[1],
        parts[2],
        tamperedDigest,
      ].join(r'$');

      expect(await PinCredentialHasher.verify(pin, tampered), isFalse);
    });

    test('accepts a legacy unsalted SHA-256 hash once', () async {
      final legacy = await legacyHexFor(pin);

      expect(PinCredentialHasher.isLegacy(legacy), isTrue);
      expect(PinCredentialHasher.isValidVerifier(legacy), isTrue);
      expect(await PinCredentialHasher.verify(pin, legacy), isTrue);
      expect(await PinCredentialHasher.verify(otherPin, legacy), isFalse);
    });

    test('rejects a legacy hash that is not 64 hex characters', () async {
      for (final stored in <String?>[
        'abc123',
        'z' * 64,
        'g' * 64,
        'A' * 63,
      ]) {
        expect(
          await PinCredentialHasher.verify(pin, stored),
          isFalse,
          reason: 'stored hash: $stored',
        );
      }
    });
  });

  group('isValidVerifier', () {
    test('accepts both the salted and the legacy shape', () async {
      expect(PinCredentialHasher.isValidVerifier(null), isFalse);
      expect(PinCredentialHasher.isValidVerifier(''), isFalse);
      expect(PinCredentialHasher.isValidVerifier('nope'), isFalse);
      expect(
        PinCredentialHasher.isValidVerifier(
          verifier('120000', base64Of(16), base64Of(32)),
        ),
        isTrue,
      );
      expect(
        PinCredentialHasher.isValidVerifier(
          verifier('120000', base64Of(4), base64Of(32)),
        ),
        isFalse,
      );
    });
  });
}
