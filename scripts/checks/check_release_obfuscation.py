#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Guard release build paths against accidentally dropping Dart obfuscation."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]


def require(text: str, snippet: str, label: str, errors: list[str]) -> None:
    if snippet not in text:
        errors.append(f"{label}: missing {snippet!r}")


def main() -> int:
    errors: list[str] = []
    android_script = (ROOT / "scripts/build_release_apk.sh").read_text(
        encoding="utf-8"
    )
    workflow = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
    gitignore = (ROOT / ".gitignore").read_text(encoding="utf-8")

    require(android_script, "--obfuscate", "Android release script", errors)
    require(
        android_script,
        "--split-debug-info=\"$symbols_dir\"",
        "Android APK release script",
        errors,
    )

    for target, symbol_path in (
        ("apk", "build/symbols/android"),
        ("windows", "build/symbols/windows"),
        ("ios", "build/symbols/ios"),
    ):
        command_prefix = f"flutter build {target}"
        matching_lines = [
            line.strip()
            for line in workflow.splitlines()
            if command_prefix in line and "--release" in line
        ]
        if not matching_lines:
            errors.append(f"CI: no release build command found for {target}")
            continue
        for line in matching_lines:
            if "--obfuscate" not in line or "--split-debug-info=" not in line:
                errors.append(f"CI: {target} release is not obfuscated: {line}")
            if symbol_path not in line:
                errors.append(f"CI: {target} symbols do not use {symbol_path!r}")

    require(gitignore, "/build/", ".gitignore", errors)
    require(
        workflow,
        "if: github.event.repository.private == true",
        "CI symbol artifact privacy guard",
        errors,
    )
    require(workflow, "retention-days: 90", "CI symbol retention", errors)

    if errors:
        print("Release obfuscation policy failed:")
        for error in errors:
            print(f"- {error}")
        return 1

    print(
        "Release obfuscation policy passed: Android script and Android/Windows/iOS "
        "CI builds obfuscate Dart; symbol artifacts are private-only and ignored by Git."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
