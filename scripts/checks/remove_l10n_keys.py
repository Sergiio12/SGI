#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
remove_l10n_keys.py — delete localization keys from the ARBs and the generated API.

Companion to `add_l10n.py`. Adding a key is safe because nothing referenced it
yet; deleting one is not, so this tool only accepts keys that are **provably
unused**: run `check_unused_arb_keys.py` first and pass its output here.

Why it exists
-------------
Dead localization keys are not free. Every new language pays for them, they ship
inside the binary, and — worse — a key like `syncCloud` ("Sync to cloud") in a
repository whose README says the app has no cross-device sync invites exactly the
suspicion a public review should not have to spend time on.

What it edits
-------------
  lib/l10n/app_en.arb / app_es.arb          the key and its `@key` metadata block
  lib/l10n/app_localizations.dart           the doc comment and the declaration
  lib/l10n/app_localizations_en.dart / _es  the implementation

The edit is line-based and preserves the existing formatting, so the diff shows
only the removed keys. CI runs `flutter gen-l10n`, which regenerates the Dart
files from the ARBs: if this tool ever leaves them inconsistent, `analyze` and
`check_l10n_keys.js` will say so.

Usage:
    python3 scripts/checks/check_unused_arb_keys.py --list > /tmp/dead.txt
    python3 scripts/checks/remove_l10n_keys.py $(cat /tmp/dead.txt)

    python3 scripts/checks/remove_l10n_keys.py --dry-run key1 key2
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
L10N = REPO_ROOT / "lib/l10n"

ARBS = [L10N / "app_en.arb", L10N / "app_es.arb"]
ABSTRACT = L10N / "app_localizations.dart"
IMPLS = [L10N / "app_localizations_en.dart", L10N / "app_localizations_es.dart"]


def _remove_arb_block(lines: list[str], key: str) -> list[str]:
    """Drop `"key": ...` and its `"@key": { ... }` metadata block."""
    out: list[str] = []
    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()
        if stripped.startswith(f'"@{key}"') and stripped.endswith("{"):
            depth = line.count("{") - line.count("}")
            i += 1
            while i < len(lines) and depth > 0:
                depth += lines[i].count("{") - lines[i].count("}")
                i += 1
            continue
        if re.match(rf'^"{re.escape(key)}"\s*:', stripped):
            i += 1
            continue
        out.append(line)
        i += 1
    return out


def _remove_abstract(lines: list[str], key: str) -> list[str]:
    """Drop the doc comment and the declaration in the abstract class."""
    out: list[str] = []
    i = 0
    pattern = re.compile(rf"^\s*String (?:get )?{re.escape(key)}\b")
    while i < len(lines):
        line = lines[i]
        if pattern.match(line) and line.rstrip().endswith(";"):
            while out and out[-1].strip().startswith("///"):
                out.pop()
            if out and out[-1].strip() == "":
                out.pop()
            i += 1
            continue
        out.append(line)
        i += 1
    return out


def _remove_impl(lines: list[str], key: str) -> list[str]:
    """Drop `@override` plus the getter or method that follows it."""
    out: list[str] = []
    i = 0
    pattern = re.compile(rf"^\s*String (?:get )?{re.escape(key)}\b")
    while i < len(lines):
        line = lines[i]
        if (
            line.strip() == "@override"
            and i + 1 < len(lines)
            and pattern.match(lines[i + 1])
        ):
            if out and out[-1].strip() == "":
                out.pop()
            i += 2
            decl = lines[i - 1]
            if decl.rstrip().endswith(";"):
                continue
            if "{" in decl:
                while i < len(lines) and lines[i].strip() != "}":
                    i += 1
                if i < len(lines):
                    i += 1
                continue
            while i < len(lines) and not lines[i].rstrip().endswith(";"):
                i += 1
            if i < len(lines):
                i += 1
            continue
        out.append(line)
        i += 1
    return out


def process(path: Path, transform, key: str) -> bool:
    text = path.read_text(encoding="utf-8")
    lines = text.split("\n")
    new_lines = transform(lines, key)
    if len(new_lines) == len(lines):
        return False
    path.write_text("\n".join(new_lines), encoding="utf-8")
    return True


def main() -> int:
    ap = argparse.ArgumentParser(description="Remove unused localization keys")
    ap.add_argument("keys", nargs="*", help="keys to remove")
    ap.add_argument("--dry-run", action="store_true", help="only report what would change")
    args = ap.parse_args()

    if not args.keys:
        print("remove_l10n_keys: nothing to do (no keys given)")
        return 0

    missing: list[str] = []
    for key in args.keys:
        found = any(
            re.search(rf'"{re.escape(key)}"\s*:', p.read_text(encoding="utf-8"))
            for p in ARBS
        )
        if not found:
            missing.append(key)
    if missing:
        print(f"remove_l10n_keys: {len(missing)} key(s) not present in the ARBs:")
        for key in missing:
            print(f"  - {key}")
        return 1

    if args.dry_run:
        print(f"dry run: {len(args.keys)} key(s) would be removed")
        return 0

    removed = 0
    for key in args.keys:
        changed = False
        for path in ARBS:
            changed |= process(path, _remove_arb_block, key)
        changed |= process(ABSTRACT, _remove_abstract, key)
        for path in IMPLS:
            changed |= process(path, _remove_impl, key)
        if changed:
            removed += 1
        else:
            print(f"  ! {key}: no edit applied")

    print(f"remove_l10n_keys: {removed} of {len(args.keys)} key(s) removed")
    print("Next: bash scripts/checks/run_all.sh")
    return 0


if __name__ == "__main__":
    sys.exit(main())
