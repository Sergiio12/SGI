#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Guard storage replacement against deleting the last recoverable copy."""

from __future__ import annotations

import sys
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    source = (root / "lib/services/storage/engine/storage_engine.dart").read_text()
    tests = (root / "test/storage/storage_engine_recovery_test.dart").read_text()

    requirements = {
        "replacement has a deterministic crash-recovery suffix":
            "_replaceBackupSuffix = '.sgi-replace-backup'" in source,
        "startup resolves interrupted replacements before migration":
            "await _prepareStorageFiles();" in source
            and source.index("await _prepareRoot(rootPath: rootPath);")
            < source.index("await _initializeEncryptionAndMigrate();"),
        "abandoned staging files are removed before encrypted-file detection":
            source.index("await _prepareStorageFiles();")
            < source.index("var containsEncryptedFiles = false")
            and "cleans abandoned staging files" in tests,
        "an existing destination is preserved until the new file is installed":
            "await dst.delete();\n      }\n      await src.rename(dst.path);" not in source,
        "failed replacement restores the original":
            "await previous.rename(dst.path);" in source
            and "Replacement failed; original data remain at" in source,
        "recovery tests cover both sides of an interrupted replacement":
            "interruption before replacement" in tests
            and "completed replacement" in tests,
        "recovery does not discard the old copy when the destination is a symlink":
            "FileSystemEntity.type(" in source
            and "followLinks: false" in source
            and "originalType == FileSystemEntityType.notFound" in source
            and "original is a symlink" in tests,
        "document write fingerprints use SHA-256 rather than String.hashCode":
            "_fingerprintHash.hash(payload)" in source
            and "payload.hashCode" not in source,
    }
    failed = [description for description, passed in requirements.items() if not passed]
    if failed:
        for description in failed:
            print(f"Atomic storage replacement check failed: {description}.", file=sys.stderr)
        return 1

    print(f"Atomic storage replacement checks passed ({len(requirements)} checks).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
