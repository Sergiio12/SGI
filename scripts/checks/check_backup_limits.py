#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Guard backup ZIP size limits and bounded decompression against regressions."""

from __future__ import annotations

import re
import sys
from pathlib import Path


def calls(source: str, name: str, argument: str) -> bool:
    return (
        re.search(
            rf"{re.escape(name)}\(\s*{re.escape(argument)}\s*,?\s*\)", source
        )
        is not None
    )


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    source = (root / "lib/services/storage/backup/backup_manager.dart").read_text()
    passphrase_policy = (
        root / "lib/services/security/backup_passphrase_policy.dart"
    ).read_text()
    passphrase_tests = (root / "test/storage/secure_data_cipher_test.dart").read_text()
    data_screen = (root / "lib/screen/data/data_screen.dart").read_text()
    main_source = (root / "lib/main.dart").read_text()
    tests = (root / "test/storage/backup_manager_test.dart").read_text()
    finance_parser = (
        root / "lib/features/finance/data/finance_import_parser.dart"
    ).read_text()
    finance_tests = (
        root / "test/features/finance/data/finance_import_parser_test.dart"
    ).read_text()

    requirements = {
        "compressed archive limit is 128 MiB":
            "_maxArchiveBytes = 128 * 1024 * 1024" in source,
        "expanded payload limit is 128 MiB":
            "_maxArchiveExpandedBytes = 128 * 1024 * 1024" in source,
        "per-entry limit covers the largest encrypted attachment":
            "_maxArchiveEntryBytes = 65 * 1024 * 1024" in source,
        "entry count limit is 10000":
            "_maxArchiveEntryCount = 10000" in source,
        "ZIP central directory is checked before decoding":
            "_validateArchiveFile(archiveFile)" in source
            and "ZipDecoder().decodeBuffer(input)" in source
            and source.find("_validateArchiveFile(archiveFile)")
            < source.find("ZipDecoder().decodeBuffer(input)"),
        "ZIP data uses a capped decompression sink":
            "file.decompress(output);" in source,
        "local file headers and file data are validated before decoding":
            "_zipLocalFileSignature" in source
            and "ZIP file data overlaps its directory" in source,
        "ZIP64 locator and encrypted-entry flags are rejected":
            "_zipZip64LocatorSignature" in source and "flags & 0x0041" in source,
        "portable paths reject cross-platform aliases and internal recovery suffixes":
            "relativePath.toLowerCase()" in source
            and "reservedWindowsNames.contains(windowsName)" in source
            and "_reservedStorageSuffixes" in source
            and "reserved storage recovery paths" in tests,
        "portable exports count Unicode code points against the 12-character minimum":
            "passphrase.runes.length" in passphrase_policy
            and calls(
                source,
                "BackupPassphrasePolicy.characterCount",
                "passphrase",
            )
            and calls(
                data_screen,
                "BackupPassphrasePolicy.meetsMinimum",
                "value ?? ''",
            )
            and "passphrase minimum counts Unicode code points" in passphrase_tests
            and "portable backup creation enforces the Unicode character minimum" in tests,
        "restoration accepts non-empty legacy passphrases below the current minimum":
            calls(
                source,
                "BackupPassphrasePolicy.isProvidedForRestore",
                "passphrase",
            )
            and calls(
                data_screen,
                "BackupPassphrasePolicy.isProvidedForRestore",
                "value",
            )
            and calls(
                main_source,
                "BackupPassphrasePolicy.isProvidedForRestore",
                "value",
            )
            and "backupPassphraseRestoreHelp" in data_screen
            and "backupPassphraseRestoreHelp" in main_source
            and "isProvidedForRestore(sixEmoji), isTrue" in passphrase_tests,
        "the unbounded ArchiveFile.content path is not used":
            "final content = file.content" not in source,
        "backup export refuses unresolved recovery artifacts":
            "An unresolved storage recovery file prevents backup creation." in source
            and "unresolved storage recovery artifact" in tests,
        "tests cover entry-count and declared-size tampering":
            "excessive entry counts" in tests
            and "output exceeds its declared size" in tests,
        "new portable and internal backups authenticate their full path/hash inventory":
            "_writeEncryptedIntegrityManifest" in source
            and "_readIntegrityManifest" in source
            and "_integrityFileName" in source
            and "removed entries before replacing storage" in tests
            and "inventory rejects altered entry bytes before replacing storage" in tests,
        "internal-backup listing and creation reject linked managed directories":
            "Directory(await _engine.getBackupsPath())" in source
            and "FileSystemEntity.type(backupsDir.path, followLinks: false)" in source
            and "sourceType != FileSystemEntityType.directory" in source
            and "A managed storage directory is not a regular directory." in source,
        "inventory generation rejects case-insensitive duplicate paths":
            "!seenPaths.add(relativePath.toLowerCase())" in source,
        "Finance XLSX validates real inflated size with a capped sink":
            "_BoundedArchiveOutputStream(entry.size)" in finance_parser
            and "entry.decompress(output);" in finance_parser
            and "output.length != entry.size" in finance_parser,
        "Finance XLSX tests cover forged ZIP header sizes":
            "lies about its expanded size" in finance_tests,
        "legacy v1/v2 backups remain readable while path-bound data cannot downgrade":
            "version < 1" in source
            and "version > _backupFormatVersion" in source
            and "Path-bound backup data requires its authenticated v2 manifest." in source
            and "legacy encrypted v1 portable backups restore without an inventory" in tests
            and "legacy v2 portable backups restore" in tests
            and "downgrading its manifest" in tests,
    }
    failed = [description for description, passed in requirements.items() if not passed]
    if failed:
        for description in failed:
            print(f"Backup ZIP limit check failed: {description}.", file=sys.stderr)
        return 1

    print(
        f"Backup and import ZIP caps and bounded decompression checks passed "
        f"({len(requirements)} checks)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
