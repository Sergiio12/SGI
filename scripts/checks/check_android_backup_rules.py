#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Ensure Android OS backup and transfer never copy SGI app data."""

from __future__ import annotations

import sys
from pathlib import Path
from xml.etree import ElementTree as ET

ANDROID_NS = "http://schemas.android.com/apk/res/android"
ANDROID = f"{{{ANDROID_NS}}}"
EXPECTED_DOMAINS = {
    "root",
    "file",
    "database",
    "sharedpref",
    "external",
    "device_root",
    "device_file",
    "device_database",
    "device_sharedpref",
}
EXPECTED_SECTIONS = {"cloud-backup", "device-transfer", "cross-platform-transfer"}


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    manifest_path = root / "android/app/src/main/AndroidManifest.xml"
    rules_path = root / "android/app/src/main/res/xml/data_extraction_rules.xml"

    try:
        manifest = ET.parse(manifest_path).getroot()
        app = manifest.find("application")
        if app is None:
            raise ValueError("AndroidManifest.xml has no <application> element.")
        if app.get(f"{ANDROID}allowBackup") != "false":
            raise ValueError('android:allowBackup must remain "false".')
        if app.get(f"{ANDROID}dataExtractionRules") != "@xml/data_extraction_rules":
            raise ValueError("Manifest must reference @xml/data_extraction_rules.")

        rules = ET.parse(rules_path).getroot()
        if rules.tag != "data-extraction-rules":
            raise ValueError("Backup rules root must be <data-extraction-rules>.")
        sections = {child.tag: child for child in rules}
        if set(sections) != EXPECTED_SECTIONS:
            raise ValueError(
                f"Expected backup sections {sorted(EXPECTED_SECTIONS)}, "
                f"found {sorted(sections)}."
            )

        checked = 0
        for section_name, section in sections.items():
            if section_name == "cross-platform-transfer" and section.get("platform") != "ios":
                raise ValueError("Cross-platform transfer section must target iOS.")
            if any(child.tag == "include" for child in section):
                raise ValueError(f"{section_name} must not include app data.")
            excluded = {
                (child.get("domain"), child.get("path"))
                for child in section
                if child.tag == "exclude"
            }
            missing = {
                (domain, ".") for domain in EXPECTED_DOMAINS
            } - excluded
            if missing:
                raise ValueError(
                    f"{section_name} does not exclude: "
                    + ", ".join(f"{domain}:{path}" for domain, path in sorted(missing))
                )
            checked += len(EXPECTED_DOMAINS)
    except (ET.ParseError, OSError, ValueError) as error:
        print(f"Android backup rule check failed: {error}", file=sys.stderr)
        return 1

    print(
        f"Android backup/transfer policy verified: {checked} exclusion rules "
        "across cloud, device-to-device and cross-platform transfer."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
