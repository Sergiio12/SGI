#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_provenance_injection.py — the provenance defines must actually be injected.

Why it exists
-------------
`lib/core/provenance.dart` reads `SGI_BUILD_COMMIT` and `SGI_BUILD_VERSION` from
`--dart-define`. Without them the About screen shows "development build" and the
authorship fingerprint is computed from placeholder values: the feature exists
but is silently inert. That is exactly what happened on the first pass — the
constants and the verifier were in place, but no build script passed them.

This check fails when:
  * `provenance.dart` no longer reads the expected define names, or
  * a release build command does not pass both defines, or
  * `scripts/verify_provenance.py` disagrees with the constant names.

Usage:
    python3 scripts/checks/check_provenance_injection.py
    python3 scripts/checks/check_provenance_injection.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

COMMIT_DEFINE = "SGI_BUILD_COMMIT"
VERSION_DEFINE = "SGI_BUILD_VERSION"

# (path, human label) for every place that produces a distributable build.
BUILD_SURFACES = [
    (".github/workflows/ci.yml", "CI release builds (Android/Windows/iOS)"),
    ("scripts/build_release_apk.sh", "Direct APK release script"),
]

REQUIRED_FILES = [
    "lib/core/provenance.dart",
    "scripts/verify_provenance.py",
] + [path for path, _ in BUILD_SURFACES]


def selftest() -> int:
    problems = 0
    for rel in REQUIRED_FILES:
        if not (REPO_ROOT / rel).exists():
            print(f"SELFTEST FAIL: missing {rel}")
            problems += 1
    if problems:
        return 1
    print(f"selftest OK ({len(REQUIRED_FILES)} files inspected)")
    return 0


def check_constants() -> list[str]:
    problems: list[str] = []
    provenance = (REPO_ROOT / "lib/core/provenance.dart").read_text(encoding="utf-8", errors="ignore")
    for define in (COMMIT_DEFINE, VERSION_DEFINE):
        if define not in provenance:
            problems.append(f"lib/core/provenance.dart no longer reads '{define}'")

    verifier = (REPO_ROOT / "scripts/verify_provenance.py").read_text(encoding="utf-8", errors="ignore")
    # The Python verifier documents the same payload keys as the Dart code.
    for key in ("author", "repository", "license", "commit", "version"):
        if f'"{key}"' not in verifier:
            problems.append(f"scripts/verify_provenance.py does not declare payload key '{key}'")
    return problems


def check_build_surfaces() -> list[str]:
    problems: list[str] = []
    for rel, label in BUILD_SURFACES:
        text = (REPO_ROOT / rel).read_text(encoding="utf-8", errors="ignore")
        for define in (COMMIT_DEFINE, VERSION_DEFINE):
            if define not in text:
                problems.append(f"{label} ({rel}) does not pass --dart-define={define}")
        # Every release build command must pass both defines. Multi-line
        # commands are joined first (LF and CRLF continuations) so a define
        # on the next physical line counts as part of the same command.
        joined = text.replace("\\\r\n", " ").replace("\\\n", " ")
        builds = re.findall(r"flutter build [^\n]+", joined)
        for build in builds:
            if "--release" not in build and "--split-debug-info" not in build:
                continue
            for define in (COMMIT_DEFINE, VERSION_DEFINE):
                # Accept --dart-define=NAME=… and the quoted --dart-define="NAME=…".
                if (
                    f'--dart-define="{define}=' not in build
                    and f"--dart-define={define}=" not in build
                ):
                    problems.append(
                        f"{rel}: a release 'flutter build' does not pass "
                        f"--dart-define={define}: {build.strip()[:80]}"
                    )
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify provenance defines are injected")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    problems = check_constants() + check_build_surfaces()
    if problems:
        print(f"Provenance injection: {len(problems)} problem(s)")
        for line in problems:
            print(f"  - {line}")
        print(f"\nEvery distributable build must pass --dart-define={COMMIT_DEFINE}")
        print(f"and --dart-define={VERSION_DEFINE}, or the About screen shows a")
        print("placeholder fingerprint that nobody can verify.")
        return 1

    print(
        f"Provenance injection: OK — {len(BUILD_SURFACES)} build surfaces pass "
        f"{COMMIT_DEFINE} and {VERSION_DEFINE}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
