// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Test-only Ed25519 keypair. Never use this key outside tests.
class SignedFeedFixture {
  final SimpleKeyPair keyPair;
  final String keyId;
  final String publicKeyBase64;

  SignedFeedFixture._({
    required this.keyPair,
    required this.keyId,
    required this.publicKeyBase64,
  });

  static Future<SignedFeedFixture> create() async {
    final keyPair = await Ed25519().newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    return SignedFeedFixture._(
      keyPair: keyPair,
      keyId: 'test-key',
      publicKeyBase64: base64Encode(publicKey.bytes),
    );
  }

  Map<String, String> get trustedKeys => {keyId: publicKeyBase64};

  Future<Map<String, Object?>> envelope(
    String payload, {
    int serial = 1,
    int schema = 2,
    String? signatureOverride,
    String issuedAt = '2026-12-10T10:00:00Z',
  }) async {
    final signedBytes = utf8.encode(
      schema == 2
          ? 'sgi-envelope-v2\n$schema\n$keyId\n$issuedAt\n$serial\n$payload'
          : payload,
    );
    final signature =
        signatureOverride ??
        base64Encode(
          (await Ed25519().sign(signedBytes, keyPair: keyPair)).bytes,
        );
    return {
      'schema': schema,
      'keyId': keyId,
      'issuedAt': issuedAt,
      'serial': serial,
      'payload': payload,
      'signature': signature,
    };
  }
}
