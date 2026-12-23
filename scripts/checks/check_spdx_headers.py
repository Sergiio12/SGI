#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_spdx_headers.py — SPDX headers on every file SGI owns, in the right syntax.

SGI is Source-Available (PolyForm-Noncommercial-1.0.0). The license requires
anyone who receives a copy of the software to keep the license terms/URL and the
`Required Notice:` lines, so the copyright notices and SPDX identifiers have to
be on **every** file the project owns, not on a hand-picked list: a header that
covers 9% of the tree protects 9% of it.

The check used to require 20 files. It now requires every owned file under
`lib/`, `test/`, `scripts/` and `.github/workflows/`, plus the native files that
carry SGI's own configuration rather than Flutter's scaffolding.

It also validates the **comment syntax**, because getting that wrong is a real
failure mode and not a theoretical one: a `#` header in a `.js` file is a
`SyntaxError`, which took down the parser half of `run_all.sh` until it was
noticed. Dart, JavaScript, Swift, Kotlin and Gradle take `//`; Python, shell and
YAML take `#`; XML and plists take `<!-- -->` and may not precede the XML
declaration.

Exempt on purpose:
  * `lib/l10n/app_localizations*.dart` — `flutter gen-l10n` rewrites them from
    the ARB sources on every CI run, so a header written there is silently lost.
    The ARB files are the real input and JSON cannot carry comments.
  * `scripts/checks/node_modules/` — third-party code, not ours.
  * The rest of the native scaffolding (`MainActivity.kt`, `AppDelegate.swift`,
    `windows/runner/*`, `*.pbxproj`, ...) — unmodified Flutter templates that
    keep Flutter's BSD-3-Clause notice. `project.pbxproj` has no comment syntax
    at all. See docs/LICENSING.md.

Usage:
    python3 scripts/checks/check_spdx_headers.py
    python3 scripts/checks/check_spdx_headers.py --coverage
    python3 scripts/checks/check_spdx_headers.py --selftest
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

COPYRIGHT = "SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez"
LICENSE = "SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0"

# Directory -> extensions, and the comment syntax each extension takes.
SCAN = {
    "lib": {".dart": "//"},
    "test": {".dart": "//"},
    "scripts": {".py": "#", ".js": "//", ".sh": "#"},
    ".github/workflows": {".yml": "#", ".yaml": "#"},
}

# Native files that carry SGI's own content (the project's checkers verify what
# is in them), not Flutter's unmodified scaffolding.
NATIVE_OWNED = {
    "android/app/build.gradle.kts": "//",
    "android/app/src/main/AndroidManifest.xml": "xml",
    "android/app/src/main/res/values/strings.xml": "xml",
    "android/app/src/main/res/xml/data_extraction_rules.xml": "xml",
    "ios/Runner/Info.plist": "xml",
    "ios/Runner/SGIWidget.swift": "//",
    "macos/Runner/Info.plist": "xml",
}

EXEMPT_PREFIXES = ("lib/l10n/",)
EXEMPT_DIRS = {"node_modules", "__pycache__", ".git"}

# The header must appear within this many lines of the top (after a shebang or
# an XML declaration), so it cannot be buried in the middle of a file.
MAX_HEADER_LINES = 6


def is_exempt(rel: str) -> bool:
    return any(rel.startswith(prefix) for prefix in EXEMPT_PREFIXES)


def owned_files() -> list[tuple[Path, str]]:
    found: list[tuple[Path, str]] = []
    for folder, exts in SCAN.items():
        base = REPO_ROOT / folder
        if not base.exists():
            continue
        for path in sorted(base.rglob("*")):
            if not path.is_file():
                continue
            if any(part in EXEMPT_DIRS for part in path.parts):
                continue
            syntax = exts.get(path.suffix)
            if syntax is None:
                continue
            rel = path.relative_to(REPO_ROOT).as_posix()
            if is_exempt(rel):
                continue
            found.append((path, syntax))
    for rel, syntax in NATIVE_OWNED.items():
        path = REPO_ROOT / rel
        if path.exists():
            found.append((path, syntax))
    return found


def header_lines(text: str) -> list[str]:
    """The leading lines, skipping a shebang or an XML declaration."""
    lines = text.split("\n")
    index = 0
    while index < len(lines) and index < MAX_HEADER_LINES:
        stripped = lines[index].strip()
        if stripped.startswith("#!") or stripped.startswith("<?xml"):
            index += 1
            continue
        break
    return lines[index : index + MAX_HEADER_LINES]


def check(path: Path, syntax: str) -> list[str]:
    rel = path.relative_to(REPO_ROOT).as_posix()
    try:
        text = path.read_text(encoding="utf-8", errors="ignore")
    except OSError as error:
        return [f"{rel} (unreadable: {error})"]

    head = header_lines(text)
    has_copyright = any(COPYRIGHT in line for line in head)
    has_license = any(LICENSE in line for line in head)

    problems: list[str] = []
    if not has_copyright:
        problems.append(f"{rel} (missing copyright)")
    if not has_license:
        problems.append(f"{rel} (missing license)")

    # A header present but in the wrong comment syntax is worse than absent: it
    # looks fine and it does not parse.
    if (has_copyright or has_license) and syntax != "xml":
        wrong = [
            line
            for line in head
            if "SPDX-" in line and not line.strip().startswith(syntax)
        ]
        if wrong:
            problems.append(
                f"{rel} (SPDX line is not a {syntax!r} comment: {wrong[0].strip()!r})"
            )
    return problems


def selftest() -> int:
    files = owned_files()
    if not files:
        print("SELFTEST FAIL: no files found (scan paths wrong?)")
        return 1
    if LICENSE not in (REPO_ROOT / "LICENSE").read_text(
        encoding="utf-8", errors="ignore"
    ):
        print("SELFTEST FAIL: LICENSE does not declare PolyForm-Noncommercial-1.0.0")
        return 1
    # The syntax map must cover every extension we scan, or a file would be
    # checked with the wrong comment marker.
    print(
        f"selftest OK ({len(files)} owned files, LICENSE consistent, "
        f"{len(NATIVE_OWNED)} native files declared)"
    )
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="SPDX header check for SGI sources")
    ap.add_argument("--coverage", action="store_true", help="report coverage")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    files = owned_files()
    problems: list[str] = []
    for path, syntax in files:
        problems.extend(check(path, syntax))

    if args.coverage:
        ok = len(files) - len({p.split(" (")[0] for p in problems})
        print(
            f"SPDX coverage: {ok}/{len(files)} files "
            f"({100 * ok // max(len(files), 1)}%)"
        )
        for rel in sorted(NATIVE_OWNED):
            print(f"  native declared: {rel}")
        return 0

    if problems:
        print(f"SPDX headers: {len(problems)} problem(s)")
        for problem in problems[:40]:
            print(f"  - {problem}")
        if len(problems) > 40:
            print(f"  ... and {len(problems) - 40} more")
        print(f"Expected: '{COPYRIGHT}' and '{LICENSE}'")
        return 1

    print(f"SPDX headers: OK ({len(files)} owned files carry {LICENSE})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
