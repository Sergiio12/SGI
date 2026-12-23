// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// A feed payload that has been extracted from its signed envelope.
class SignedFeedPayload {
  final String payload;
  final int? serial;

  const SignedFeedPayload({required this.payload, this.serial});
}

class SignedFeedException implements Exception {
  final String message;

  const SignedFeedException(this.message);

  @override
  String toString() => message;
}

/// Reads the signed envelope used by the official feeds.
///
/// The envelope keeps the feed JSON in a string so the Ed25519 signature is
/// calculated over the exact bytes the signer signed, without depending on a
/// JSON canonicalisation algorithm.
abstract final class SignedFeedVerifier {
  /// Current envelope schema: Ed25519 signs the canonical `sgi-envelope-v2`
  /// message binding schema, keyId, issuedAt, serial and payload.
  static const int schemaVersion = 2;

  /// Legacy schema 1 envelope (signature over payload bytes only) remains
  /// readable for already-published channel files.
  static const int legacySchemaVersion = 1;

  /// Maximum accepted clock skew for [issuedAt]. A date further in the future
  /// is treated as a corrupt or manipulated envelope.
  static const Duration maxIssuedAtFutureSkew = Duration(hours: 24);

  static final RegExp _issuedAtPattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$',
  );

  /// Verifies [decoded] and returns the signed payload.
  ///
  /// Fails closed when [trustedKeys] is empty unless [allowUnsignedMigration]
  /// is explicitly enabled (development/migration only; release callers keep
  /// it false). A signed envelope always requires schema 1, a valid [issuedAt],
  /// a positive integer [serial], a known key and a valid Ed25519 signature.
  static Future<SignedFeedPayload> verify(
    Object? decoded, {
    required Map<String, String> trustedKeys,
    bool allowUnsignedMigration = false,
    DateTime? now,
  }) async {
    final _Envelope? envelope;
    try {
      envelope = _envelope(decoded);
    } on FormatException catch (error) {
      throw SignedFeedException(error.message);
    }

    if (envelope == null) {
      if (trustedKeys.isNotEmpty) {
        throw const SignedFeedException(
          'El feed oficial no está firmado y la app exige una firma.',
        );
      }
      if (!allowUnsignedMigration) {
        throw const SignedFeedException(
          'No hay claves públicas de confianza configuradas para validar el feed oficial.',
        );
      }
      return SignedFeedPayload(payload: jsonEncode(decoded));
    }

    if (envelope.schema != schemaVersion &&
        envelope.schema != legacySchemaVersion) {
      throw SignedFeedException(
        'Versión de sobre no soportada: ${envelope.schema}.',
      );
    }
    _validateIssuedAt(envelope.issuedAt, now ?? DateTime.now().toUtc());

    if (trustedKeys.isEmpty) {
      if (!allowUnsignedMigration) {
        throw const SignedFeedException(
          'No hay claves públicas de confianza configuradas para validar el feed oficial.',
        );
      }
      // Migration mode: the maintainer can publish a signed feed before the app
      // has been rebuilt with the public key. Release builds never enable it.
      return SignedFeedPayload(
        payload: envelope.payload,
        serial: _authoritativeSerial(envelope),
      );
    }
    final publicKey = trustedKeys[envelope.keyId];
    if (publicKey == null) {
      throw SignedFeedException(
        'La clave "${envelope.keyId}" no está autorizada.',
      );
    }

    try {
      final signature = Signature(
        base64Decode(envelope.signature),
        publicKey: SimplePublicKey(
          base64Decode(publicKey),
          type: KeyPairType.ed25519,
        ),
      );
      final valid = await Ed25519().verify(
        _signedBytes(envelope),
        signature: signature,
      );
      if (!valid) {
        throw const SignedFeedException('La firma del feed no es válida.');
      }
    } on SignedFeedException {
      rethrow;
    } catch (_) {
      throw const SignedFeedException(
        'No se pudo validar la firma del feed oficial.',
      );
    }

    return SignedFeedPayload(
      payload: envelope.payload,
      serial: _authoritativeSerial(envelope),
    );
  }

  /// Extracts the payload from a cached feed, without doing crypto work.
  ///
  /// Never use this to decide whether a cached feed is trustworthy: callers
  /// displaying or merging cached data must call [verify] instead. It only
  /// rejects a malformed envelope and schema mismatch.
  static SignedFeedPayload inspect(String raw) {
    final decoded = jsonDecode(raw);
    final envelope = _envelope(decoded);
    if (envelope == null) {
      return SignedFeedPayload(payload: raw);
    }
    if (envelope.schema != schemaVersion &&
        envelope.schema != legacySchemaVersion) {
      throw FormatException(
        'Unsupported signed feed schema ${envelope.schema}.',
      );
    }
    return SignedFeedPayload(
      payload: envelope.payload,
      serial: _authoritativeSerial(envelope),
    );
  }

  /// Schema 1 signs only the payload, so its serial and issuedAt are not
  /// authenticated. Ignore its serial instead of letting tampered metadata
  /// poison rollback checks; schema 2 binds every envelope field.
  static int? _authoritativeSerial(_Envelope envelope) =>
      envelope.schema == schemaVersion ? envelope.serial : null;

  /// Bytes covered by the Ed25519 signature: schema 2 signs the canonical
  /// message, legacy schema 1 signs the raw payload.
  static List<int> _signedBytes(_Envelope envelope) {
    if (envelope.schema == schemaVersion) {
      return utf8.encode(
        'sgi-envelope-v2\n'
        '${envelope.schema}\n'
        '${envelope.keyId}\n'
        '${envelope.issuedAt}\n'
        '${envelope.serial}\n'
        '${envelope.payload}',
      );
    }
    return utf8.encode(envelope.payload);
  }

  static void _validateIssuedAt(String raw, DateTime now) {
    if (!_issuedAtPattern.hasMatch(raw)) {
      throw const SignedFeedException(
        'El sobre oficial no tiene una fecha issuedAt válida.',
      );
    }
    final issuedAt = DateTime.tryParse(raw);
    if (issuedAt == null) {
      throw const SignedFeedException(
        'El sobre oficial no tiene una fecha issuedAt válida.',
      );
    }
    if (issuedAt.toUtc().isAfter(now.toUtc().add(maxIssuedAtFutureSkew))) {
      throw const SignedFeedException(
        'El sobre oficial tiene una fecha issuedAt futura.',
      );
    }
  }

  static _Envelope? _envelope(Object? decoded) {
    if (decoded is! Map) return null;
    final hasAny =
        decoded.containsKey('schema') ||
        decoded.containsKey('keyId') ||
        decoded.containsKey('issuedAt') ||
        decoded.containsKey('serial') ||
        decoded.containsKey('payload') ||
        decoded.containsKey('signature');
    if (!hasAny) return null;

    final schema = decoded['schema'];
    final keyId = decoded['keyId'];
    final issuedAt = decoded['issuedAt'];
    final serial = decoded['serial'];
    final payload = decoded['payload'];
    final signature = decoded['signature'];
    if (schema is! int ||
        keyId is! String ||
        keyId.trim().isEmpty ||
        issuedAt is! String ||
        issuedAt.trim().isEmpty ||
        serial is! int ||
        serial < 1 ||
        payload is! String ||
        signature is! String ||
        signature.trim().isEmpty) {
      throw const FormatException('Invalid signed feed envelope.');
    }
    return _Envelope(
      schema: schema,
      keyId: keyId.trim(),
      issuedAt: issuedAt.trim(),
      serial: serial,
      payload: payload,
      signature: signature.trim(),
    );
  }
}

class _Envelope {
  final int schema;
  final String keyId;
  final String issuedAt;
  final int serial;
  final String payload;
  final String signature;

  const _Envelope({
    required this.schema,
    required this.keyId,
    required this.issuedAt,
    required this.serial,
    required this.payload,
    required this.signature,
  });
}
