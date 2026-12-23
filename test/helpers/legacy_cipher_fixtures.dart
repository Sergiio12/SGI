// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:second_brain/services/security/secure_data_cipher.dart';

/// Which historic layout a fixture should be written in.
enum LegacyCipherVersion { v1, v2 }

/// Deterministic cleartext for legacy-layout fixtures.
List<int> legacyFixtureCleartext([int length = 1024]) =>
    List<int>.generate(length, (index) => (index * 31 + 7) % 251);

/// Builds a genuine SGIENC01/SGIENC02 payload with the historic layouts, so
/// back-compatibility and migration tests exercise real old bytes instead of
/// re-asking the cipher (which now writes SGIENC03). The payload is encrypted
/// with the cipher's own data key, read back from its secure store.
Future<Uint8List> encryptWithLegacyLayout(
  SecureDataCipher cipher, {
  required LegacyCipherVersion version,
  required String context,
  required List<int> cleartext,
}) async {
  final stored = await cipher.debugSecureStore.read('sgi.local-data-key.v1');
  if (stored == null) {
    throw StateError('The cipher did not persist its key to the secure store.');
  }
  final key = base64Decode(stored);
  final aead = AesGcm.with256bits();

  const prefixLength = 8;
  const chunkSize = 64 * 1024;
  final prefix =
      List<int>.generate(prefixLength, (index) => (index * 11 + 3) % 256);
  final magic = version == LegacyCipherVersion.v1
      ? [83, 71, 73, 69, 78, 67, 48, 49] // SGIENC01
      : [83, 71, 73, 69, 78, 67, 48, 50]; // SGIENC02

  List<int> aad(int index) {
    if (version == LegacyCipherVersion.v1) {
      return <int>[
        ...magic,
        ...prefix,
        ..._uint64(cleartext.length),
        ..._uint32(chunkSize),
        ..._uint32(index),
      ];
    }
    final contextBytes = utf8.encode(context);
    return <int>[
      ...magic,
      ..._uint32(contextBytes.length),
      ...contextBytes,
      ...prefix,
      ..._uint64(cleartext.length),
      ..._uint32(chunkSize),
      ..._uint32(index),
    ];
  }

  final output = BytesBuilder();
  output.add(magic);
  output.add(prefix);
  output.add(_uint64(cleartext.length));
  output.add(_uint32(chunkSize));

  final chunkCount = cleartext.isEmpty ? 1 : ((cleartext.length - 1) ~/ chunkSize) + 1;
  var offset = 0;
  for (var index = 0; index < chunkCount; index++) {
    final size = cleartext.isEmpty
        ? 0
        : (chunkSize < cleartext.length - offset * 1
            ? chunkSize
            : cleartext.length - offset);
    final end = (offset + size).clamp(0, cleartext.length);
    final chunk = cleartext.sublist(offset, end);
    final box = await aead.encrypt(
      chunk,
      secretKey: SecretKey(key),
      nonce: <int>[...prefix, ..._uint32(index)],
      aad: aad(index),
    );
    output.add(box.cipherText);
    output.add(box.mac.bytes);
    offset = end;
  }
  return output.takeBytes();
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
