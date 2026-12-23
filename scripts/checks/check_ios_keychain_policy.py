#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Guard the iOS device-only Keychain policy and existing-item migration."""

from __future__ import annotations

import sys
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    storage = (root / "lib/services/security/secure_value_store.dart").read_text()
    cipher = (root / "lib/services/security/secure_data_cipher.dart").read_text()
    settings = (root / "lib/providers/settings_provider.dart").read_text()
    pubspec = (root / "pubspec.yaml").read_text()

    requirements = {
        "iOS Keychain uses unlocked_this_device":
            "KeychainAccessibility.unlocked_this_device" in storage,
        "iOS Keychain sync is disabled": "synchronizable: false" in storage,
        "existing data key is re-saved for accessibility migration":
            "_secureStore.write(_keyStoreName, base64Encode(key))" in cipher,
        "existing PIN verifier is re-saved for accessibility migration":
            "_secureStore.write(_pinHashStoreKey, storedPinHash)" in settings,
        "flutter_secure_storage keeps the v9 migration path":
            "flutter_secure_storage: ^9.2.4" in pubspec
            or "flutter_secure_storage: ^10.3.1" in pubspec,
    }
    failed = [description for description, passed in requirements.items() if not passed]
    if failed:
        for description in failed:
            print(f"iOS Keychain policy check failed: {description}.", file=sys.stderr)
        return 1

    print("iOS Keychain device-only policy and migration checks passed (5 checks).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
