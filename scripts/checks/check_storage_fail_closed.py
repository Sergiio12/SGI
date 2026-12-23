#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Ensure encrypted-data failures cannot become empty/default app state."""

from __future__ import annotations

import re
import sys
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    engine = (root / "lib/services/storage/engine/storage_engine.dart").read_text(encoding="utf-8")
    settings_storage = (root / "lib/services/storage/settings_storage.dart").read_text(encoding="utf-8")
    settings_provider = (root / "lib/providers/settings_provider.dart").read_text(encoding="utf-8")
    main_dart = (root / "lib/main.dart").read_text(encoding="utf-8")
    app_bootstrap = (root / "lib/app_bootstrap.dart").read_text(encoding="utf-8")
    app_dart = (root / "lib/app.dart").read_text(encoding="utf-8")
    app_flush = app_dart.find("await flushAllProviders(context);")
    if app_flush < 0:
        app_flush = app_dart.find("await Future.wait([")
    storage_service_tests = (
        root / "test/storage/file_storage_service_test.dart"
    ).read_text(encoding="utf-8")
    tests = (root / "test/storage/storage_engine_recovery_test.dart").read_text(encoding="utf-8")
    provider_tests = (root / "test/providers/settings_provider_test.dart").read_text(encoding="utf-8")
    cipher = (root / "lib/services/security/secure_data_cipher.dart").read_text(encoding="utf-8")
    cipher_tests = (root / "test/storage/secure_data_cipher_test.dart").read_text(encoding="utf-8")

    envelope_declaration = re.search(
        r"Future<DocumentEnvelope\?> _readEnvelope\(", engine
    )
    if envelope_declaration is None:
        print(
            "Storage fail-closed check failed: _readEnvelope declaration is missing.",
            file=sys.stderr,
        )
        return 1
    read_envelope_start = envelope_declaration.start()
    read_envelope = engine[read_envelope_start:]
    read_payload = "final cleartext = await _readStoredBytes(file);"
    read_payload_pos = read_envelope.find(read_payload)
    try_pos = read_envelope.find("try {")
    requirements = {
        "cipher authentication failures are wrapped as recovery-required":
            "Encrypted storage data failed authentication or validation" in engine
            and "StorageRecoveryRequiredException" in engine,
        "document read errors are not converted to missing documents":
            read_payload in read_envelope
            and read_payload_pos >= 0
            and read_payload_pos < try_pos,
        "malformed settings require recovery instead of an empty cache":
            "Stored settings are malformed." in settings_storage
            and "Settings load failed, using empty cache" not in settings_storage,
        "provider initialization does not clear settings after read errors":
            "await _settings.load();" in settings_provider
            and "_settings.clear();" not in settings_provider,
        "app-lock state cannot silently diverge from its secure verifier":
            "app lock is enabled but its secure PIN verifier is missing" in settings_provider
            and "A secure PIN verifier exists but its settings record is missing" in settings_provider
            and "PinCredentialHasher.isValidVerifier(storedPinHash)" in settings_provider
            and "requires backup recovery if enabled app lock loses its verifier" in provider_tests
            and "requires recovery if enabled app lock has a malformed verifier" in provider_tests,
        "startup exposes portable recovery when key or encrypted-data initialization fails":
            "error is StorageRecoveryRequiredException" in main_dart
            and "on SecureDataKeyUnavailableException" in main_dart
            and "on StorageRecoveryRequiredException" in main_dart
            and "await engine.prepareRecovery();" in main_dart,
        "daily backup starts only after the providers flush":
            "createDailyInternalBackup" not in app_bootstrap
            and app_flush >= 0
            and app_dart.find("createDailyInternalBackup") >= 0
            and app_flush < app_dart.find("createDailyInternalBackup")
            and "daily backup waits for the caller to finish settings migration"
            in storage_service_tests,
        "encrypted-file lengths are bounded before tag arithmetic":
            "final payloadLength = ciphertext.length - headerLength;" in cipher
            and "if (clearLength > payloadLength)" in cipher
            and "tagBytesLength ~/ _tagLength != chunkCount" in cipher
            and "length <= 0 ? 1 : ((length - 1) ~/ _chunkSize) + 1" in cipher
            and "rejects impossible encrypted lengths before size arithmetic" in cipher_tests,
        "storage paths and document ids cannot escape the storage root":
            "segment == '..'" in engine
            and "_windowsDrivePrefix.hasMatch(relativePath)" in engine
            and "_fullPath('${StorageConfig.documentsDir}/$id.json')" in engine
            and "rejects traversal and absolute storage paths before writing" in tests,
        "document envelope ids must agree with their storage filenames":
            re.search(r"envelope\.id\s*!=\s*fileName\.substring", engine)
            is not None
            and "rejects a stored envelope whose id differs from its filename" in tests,
        "storage enumeration and reads do not follow symbolic links":
            "FileSystemEntity.type(file.path, followLinks: false)" in engine
            and engine.count("list(followLinks: false)") >= 4
            and "type != FileSystemEntityType.file" in engine
            and "_requireRegularFileOrAbsent(finalFile)" in engine
            and "does not read a document through a symbolic link" in tests
            and "engine.readBytes('attachments/linked.bin')" in tests
            and "engine.writeBytes('attachments/linked.bin'" in tests
            and "refuses symlinked managed directories" in tests,
        "tests cover corrupt ciphertext and malformed persisted settings":
            "authenticated document corruption surfaces a recovery-required error" in tests
            and "damaged ciphertext magic is not migrated or overwritten" in tests
            and "does not clear settings when persisted JSON is malformed" in provider_tests,
        "SGIENC03 binds stored ciphertext to its canonical path and migrates v1/v2 safely":
            "SGIENC03" in cipher
            and "_prefixLengthV3" in cipher
            and "context: _relativePathFor(file)" in engine
            and "_migrateLegacyCiphertext(file, _relativePathFor(file))" in engine
            and "_migrateStoreToV3()" in engine
            and "migrates v1 files to SGIENC03" in tests
            and "SGIENC03 binds the context with a 96-bit record prefix" in cipher_tests
            and "decrypts SGIENC01 and SGIENC02 payloads produced by earlier versions" in cipher_tests
            and "swapped.bin" in tests,
        "startup recovery can select a same-device backup when its key is available":
            "listInternalBackups()" in main_dart
            and "backupManager.restoreFromZip(path)" in main_dart
            and "showBackupRestorePicker" in main_dart,
        "data settings can restore listed same-device backups or an external file":
            "listInternalBackups()" in (root / "lib/screen/data/data_screen.dart").read_text(encoding="utf-8")
            and "showBackupRestorePicker" in (root / "lib/screen/data/data_screen.dart").read_text(encoding="utf-8")
            and "backupManager.restoreFromZip(path)" in (root / "lib/screen/data/data_screen.dart").read_text(encoding="utf-8")
            and "backupManager.restoreFromFile" in (root / "lib/screen/data/data_screen.dart").read_text(encoding="utf-8"),
        "storage section deletion goes through the no-follow engine API":
            "engine.clearDirectory(subpath)" in (root / "lib/screen/data/data_screen.dart").read_text(encoding="utf-8")
            and "Future<void> clearDirectory(String name)" in engine
            and "await _deleteDirectoryContents(directory);" in engine,
    }
    failed = [description for description, passed in requirements.items() if not passed]
    if failed:
        for description in failed:
            print(f"Storage fail-closed check failed: {description}.", file=sys.stderr)
        return 1

    print(f"Storage fail-closed checks passed ({len(requirements)} checks).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
