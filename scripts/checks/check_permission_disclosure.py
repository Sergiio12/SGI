#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_permission_disclosure.py — every declared permission is disclosed.

Why it exists
-------------
Application distribution channels and platform policies require declaring what
the app does with each platform capability, and reject or remove apps whose
manifest contradicts the published description or the privacy policy. The
disclosure lives in `docs/PRIVACY_DATA_INVENTORY.md`, so the check is simple: a permission
that appears in `AndroidManifest.xml` or as a `NS*UsageDescription` in
`ios/Runner/Info.plist` must be named in that document.

Adding a permission without documenting it is the failure this catches — the
manifest is edited far more often than the inventory.

Usage:
    python3 scripts/checks/check_permission_disclosure.py
    python3 scripts/checks/check_permission_disclosure.py --list
    python3 scripts/checks/check_permission_disclosure.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

ANDROID_MANIFEST = REPO_ROOT / "android/app/src/main/AndroidManifest.xml"
IOS_INFO_PLIST = REPO_ROOT / "ios/Runner/Info.plist"
INVENTORY = REPO_ROOT / "docs/PRIVACY_DATA_INVENTORY.md"

# How each capability is spelled in the inventory. The inventory is written for
# humans, so some permissions are named by their Spanish description instead of
# by their identifier; this map is the bridge, and it doubles as the record of
# what each permission is for.
ANDROID_ALIASES = {
    "android.permission.INTERNET": ["INTERNET", "red"],
    "android.permission.ACCESS_FINE_LOCATION": ["ACCESS_FINE_LOCATION", "ubicación precisa", "ubicacion precisa"],
    "android.permission.ACCESS_COARSE_LOCATION": ["ACCESS_COARSE_LOCATION", "ubicación aproximada", "ubicacion aproximada"],
    "android.permission.POST_NOTIFICATIONS": ["POST_NOTIFICATIONS", "notificaciones"],
    "android.permission.RECEIVE_BOOT_COMPLETED": ["RECEIVE_BOOT_COMPLETED", "reinicio"],
    "android.permission.REQUEST_INSTALL_PACKAGES": ["REQUEST_INSTALL_PACKAGES", "instalar apps desconocidas", "instalación de actualizaciones"],
    "android.permission.SCHEDULE_EXACT_ALARM": ["SCHEDULE_EXACT_ALARM", "alarmas exactas"],
    "android.permission.USE_BIOMETRIC": ["USE_BIOMETRIC", "biometría", "biometria", "Face ID"],
    "android.permission.VIBRATE": ["VIBRATE", "vibración", "vibracion"],
}

IOS_ALIASES = {
    "NSCameraUsageDescription": ["Cámara", "camara", "camera"],
    "NSPhotoLibraryUsageDescription": ["Fotos", "fotos", "photo"],
    "NSFaceIDUsageDescription": ["Face ID", "biometría", "biometria"],
    "NSLocationWhenInUseUsageDescription": [
        "mientras se usa la aplicación",
        "mientras se usa la app",
        "LocationWhenInUse",
        "ubicación",
        "ubicacion",
    ],
}

# The exact set the manifests are expected to declare. This is a ratchet, not a
# wish list: if a permission or a usage description appears or disappears, the
# check fails until this set is updated *and* the privacy inventory is edited.
#
# Why pin it in both directions: a missing iOS usage description is a hard crash
# on the first request, and an extra one in the docs that the plist does not
# declare is exactly the contradiction a store reviewer looks for. The audit
# document once claimed a Calendar purpose that `Info.plist` never had.
EXPECTED_ANDROID = {
    "android.permission.INTERNET",
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.REQUEST_INSTALL_PACKAGES",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.USE_BIOMETRIC",
    "android.permission.VIBRATE",
}

EXPECTED_IOS = {
    "NSCameraUsageDescription",
    "NSFaceIDUsageDescription",
    "NSLocationWhenInUseUsageDescription",
    "NSPhotoLibraryUsageDescription",
}

# Permissions added by plugins at merge time. They are not in the source
# manifest, so they cannot be checked here; the inventory already says so.
PLUGIN_ADDED = {
    "android.permission.CAMERA",
    "android.permission.READ_EXTERNAL_STORAGE",
    "android.permission.WRITE_EXTERNAL_STORAGE",
    "android.permission.READ_MEDIA_IMAGES",
    "android.permission.READ_MEDIA_VIDEO",
    "android.permission.READ_MEDIA_VISUAL_USER_SELECTED",
    "android.permission.USE_FINGERPRINT",
}


def android_permissions() -> list[str]:
    if not ANDROID_MANIFEST.exists():
        return []
    text = ANDROID_MANIFEST.read_text(encoding="utf-8", errors="ignore")
    found = re.findall(r'android:name="(android\.permission\.[A-Z_]+)"', text)
    return sorted(set(found))


def ios_usage_keys() -> list[str]:
    if not IOS_INFO_PLIST.exists():
        return []
    text = IOS_INFO_PLIST.read_text(encoding="utf-8", errors="ignore")
    return sorted(set(re.findall(r"<key>(NS[A-Za-z]+UsageDescription)</key>", text)))


def selftest() -> int:
    inventory = INVENTORY.read_text(encoding="utf-8", errors="ignore") if INVENTORY.exists() else ""
    android = android_permissions()
    ios = ios_usage_keys()

    if not android:
        print("SELFTEST FAIL: no Android permissions found (manifest path wrong?)")
        return 1
    if not ios:
        print("SELFTEST FAIL: no iOS usage descriptions found (Info.plist path wrong?)")
        return 1
    if set(android) != EXPECTED_ANDROID:
        print(
            "SELFTEST FAIL: the declared Android permissions changed.\n"
            f"  expected: {sorted(EXPECTED_ANDROID)}\n"
            f"  found:    {android}\n"
            "  Update EXPECTED_ANDROID and docs/PRIVACY_DATA_INVENTORY.md together."
        )
        return 1
    if set(ios) != EXPECTED_IOS:
        print(
            "SELFTEST FAIL: the declared iOS usage descriptions changed.\n"
            f"  expected: {sorted(EXPECTED_IOS)}\n"
            f"  found:    {ios}\n"
            "  Update EXPECTED_IOS and docs/PRIVACY_DATA_INVENTORY.md together."
        )
        return 1

    problems = 0
    for perm in android:
        aliases = ANDROID_ALIASES.get(perm, [perm])
        if not any(alias.lower() in inventory.lower() for alias in aliases):
            print(f"SELFTEST FAIL: {perm} not disclosed in the inventory")
            problems += 1
    for key in ios:
        aliases = IOS_ALIASES.get(key, [key])
        if not any(alias.lower() in inventory.lower() for alias in aliases):
            print(f"SELFTEST FAIL: {key} not disclosed in the inventory")
            problems += 1

    if problems:
        return 1
    print(
        f"selftest OK ({len(android)} Android permissions and {len(ios)} iOS "
        "usage descriptions, all disclosed)"
    )
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Check permission disclosure")
    ap.add_argument("--list", action="store_true", help="list what was found")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    if not INVENTORY.exists():
        print("Permission disclosure: FAIL — docs/PRIVACY_DATA_INVENTORY.md is missing")
        return 1
    inventory = INVENTORY.read_text(encoding="utf-8", errors="ignore").lower()

    undeclared: list[tuple[str, str]] = []
    for perm in android_permissions():
        aliases = ANDROID_ALIASES.get(perm, [perm])
        if not any(alias.lower() in inventory for alias in aliases):
            undeclared.append(("AndroidManifest.xml", perm))
    for key in ios_usage_keys():
        aliases = IOS_ALIASES.get(key, [key])
        if not any(alias.lower() in inventory for alias in aliases):
            undeclared.append(("Info.plist", key))

    drift: list[tuple[str, str]] = []
    for perm in sorted(EXPECTED_ANDROID - set(android_permissions())):
        drift.append(("AndroidManifest.xml", f"{perm} is no longer declared"))
    for key in sorted(EXPECTED_IOS - set(ios_usage_keys())):
        drift.append(("Info.plist", f"{key} is no longer declared"))

    if drift:
        print(f"Permission disclosure: {len(drift)} expected capability(ies) disappeared")
        for source, name in drift:
            print(f"  - {source}: {name}")
        print(
            "\nRemoving a permission is a product decision: update EXPECTED_* in this "
            "script and the privacy inventory in the same change."
        )
        return 1

    if args.list:
        print("Android permissions:")
        for perm in android_permissions():
            print(f"  {perm}")
        print("iOS usage descriptions:")
        for key in ios_usage_keys():
            print(f"  {key}")

    if undeclared:
        print(f"Permission disclosure: {len(undeclared)} capability(ies) not disclosed")
        for source, name in undeclared:
            print(f"  - {source}: {name}")
        print(
            "\nDeclare each one in docs/PRIVACY_DATA_INVENTORY.md before submitting "
            "to a store.\nPlugin-merged permissions (camera, media library) must be "
            "verified on the signed artifact, not here."
        )
        return 1

    print(
        "Permission disclosure: OK — every declared permission and usage "
        "description is documented in the privacy inventory"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
