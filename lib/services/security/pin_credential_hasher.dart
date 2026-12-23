// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Derives a salted, deliberately expensive verifier for the optional app PIN.
/// Legacy unsalted SHA-256 hashes are accepted once and can be upgraded after
/// a successful unlock.
class PinCredentialHasher {
  PinCredentialHasher._();

  // 120k keeps unlock around a second in pure Dart. 600k (OWASP's number for
  // PBKDF2-SHA256) made it several seconds, and a 4-digit PIN cannot be saved
  // by iterations alone: the real protection is the persisted 3-attempt
  // lockout plus the OS secure store that holds this verifier.
  static const int _iterations = 120000;
  static const int _saltLength = 16;
  static const int _digestLength = 32;
  static const String _prefix = 'pbkdf2-sha256';

  static final Pbkdf2 _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: _digestLength * 8,
  );
  static final Random _random = Random.secure();

  static Future<String> hash(String pin) async {
    final salt = List<int>.generate(
      _saltLength,
      (_) => _random.nextInt(256),
      growable: false,
    );
    final digest = await Isolate.run(() => _derive(pin, salt));
    return <String>[
      _prefix,
      '$_iterations',
      base64Encode(salt),
      base64Encode(digest),
    ].join(r'$');
  }

  static Future<bool> verify(String pin, String? storedHash) async {
    if (storedHash == null || storedHash.isEmpty) return false;
    final parts = storedHash.split('\$');
    if (parts.length == 4 && parts[0] == _prefix) {
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 10000 || iterations > 500000) {
        return false;
      }
      try {
        final salt = base64Decode(parts[2]);
        final expected = base64Decode(parts[3]);
        if (salt.length != _saltLength || expected.length != _digestLength) {
          return false;
        }
        // PBKDF2 is deliberately expensive; keep it off the UI isolate so the
        // lock screen can keep blinking while the PIN is verified.
        final actual = await Isolate.run(
          () => _derive(pin, salt, iterations: iterations),
        );
        return _constantTimeEquals(actual, expected);
      } on FormatException {
        return false;
      }
    }

    // Existing installs stored lowercase SHA-256 hex. Keep them unlockable so
    // the successful attempt can immediately replace it with the salted format.
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(storedHash)) return false;
    final digest = await Sha256().hash(utf8.encode(pin));
    final legacy = <int>[
      for (var i = 0; i < storedHash.length; i += 2)
        int.parse(storedHash.substring(i, i + 2), radix: 16),
    ];
    return _constantTimeEquals(digest.bytes, legacy);
  }

  static bool isLegacy(String? storedHash) =>
      storedHash != null && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(storedHash);

  static bool isValidVerifier(String? storedHash) {
    if (isLegacy(storedHash)) return true;
    if (storedHash == null) return false;
    final parts = storedHash.split(r'$');
    if (parts.length != 4 || parts[0] != _prefix) return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 10000 || iterations > 500000) {
      return false;
    }
    try {
      return base64Decode(parts[2]).length == _saltLength &&
          base64Decode(parts[3]).length == _digestLength;
    } on FormatException {
      return false;
    }
  }

  static Future<List<int>> _derive(
    String pin,
    List<int> salt, {
    int iterations = _iterations,
  }) async {
    final kdf = iterations == _iterations
        ? _kdf
        : Pbkdf2(
            macAlgorithm: Hmac.sha256(),
            iterations: iterations,
            bits: _digestLength * 8,
          );
    final key = await kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  static bool _constantTimeEquals(List<int> first, List<int> second) {
    if (first.length != second.length) return false;
    var difference = 0;
    for (var index = 0; index < first.length; index++) {
      difference |= first[index] ^ second[index];
    }
    return difference == 0;
  }
}
