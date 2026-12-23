// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../storage/storage_recovery_exception.dart';

/// Small abstraction around the platform-backed secure store so tests can use
/// an in-memory implementation without depending on native plugins.
abstract interface class SecureValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Uses Keychain/Keystore (and the platform equivalent on supported desktop
/// targets) through flutter_secure_storage. On iOS, Keychain items are device-
/// only and do not sync or migrate through device backups. Never fall back to
/// plaintext when the platform store is unavailable.
class PlatformSecureValueStore implements SecureValueStore {
  PlatformSecureValueStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
              synchronizable: false,
            ),
          );

  final FlutterSecureStorage _storage;

  /// A corrupted Keystore/Keychain entry can leave the platform channel
  /// waiting forever. Failing after this limit lets startup show the recovery
  /// screen instead of a blank window.
  static const Duration _timeout = Duration(seconds: 5);

  @override
  Future<String?> read(String key) =>
      _guard(_storage.read(key: key), 'Could not read the secure store');

  @override
  Future<void> write(String key, String value) => _guard(
    _storage.write(key: key, value: value),
    'Could not write to the secure store',
  );

  @override
  Future<void> delete(String key) =>
      _guard(_storage.delete(key: key), 'Could not clear the secure store');

  Future<T> _guard<T>(Future<T> operation, String message) {
    return operation.timeout(
      _timeout,
      onTimeout: () => throw StorageRecoveryRequiredException(message),
    );
  }
}
