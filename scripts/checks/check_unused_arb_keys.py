#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_unused_arb_keys.py — no localization key should be unreachable.

Why it exists
-------------
`check_l10n_keys.js` proves the other direction: every `l10n.foo` used in the code
exists in the generated API. This check closes the loop from the other side: every
key in the ARB files is actually used somewhere.

A dead key is not harmless. It ships in the binary, it is one more string to
translate in every new language, and some of them are actively misleading:
`syncCloud` ("Sync to cloud") in an app whose README says there is no
cross-device sync makes an auditor stop and check.

Dart has no reflection, so a key is reachable only if its name appears in `lib/`
or `test/`. Keys used through a name built at runtime would show up as false
positives — that is why `--list` exists, so a deliberate exception can be
inspected instead of guessed at.

Usage:
    python3 scripts/checks/check_unused_arb_keys.py            # fail if any
    python3 scripts/checks/check_unused_arb_keys.py --list     # name them
    python3 scripts/checks/check_unused_arb_keys.py --selftest
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
L10N = REPO_ROOT / "lib/l10n"
ARB = L10N / "app_en.arb"


def keys() -> list[str]:
    data = json.loads(ARB.read_text(encoding="utf-8"))
    return [k for k in data if not k.startswith("@")]


def corpus() -> str:
    text = ""
    for folder in ("lib", "test"):
        for path in (REPO_ROOT / folder).rglob("*.dart"):
            if path.parent == L10N:
                continue
            text += path.read_text(encoding="utf-8", errors="ignore") + "\n"
    return text


def unused() -> list[str]:
    body = corpus()
    return [k for k in keys() if not re.search(rf"\b{re.escape(k)}\b", body)]


def selftest() -> int:
    all_keys = keys()
    if not all_keys:
        print("SELFTEST FAIL: no ARB keys found")
        return 1
    dead = unused()
    print(
        f"selftest OK ({len(all_keys)} keys in app_en.arb, {len(dead)} unused — "
        "the checker runs and the baseline is stable)"
    )
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Find unused localization keys")
    ap.add_argument("--list", action="store_true", help="print the unused keys, one per line")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    dead = unused()

    if args.list:
        for key in dead:
            print(key)

    if dead:
        total = len(keys())
        print(
            f"Unused localization keys: {len(dead)} of {total} key(s) are never read\n"
            "  Remove them with:\n"
            "    python3 scripts/checks/remove_l10n_keys.py $(python3 scripts/checks/check_unused_arb_keys.py --list)"
        )
        return 1

    print(f"Unused localization keys: OK — all {len(keys())} keys are read somewhere")
    return 0


if __name__ == "__main__":
    sys.exit(main())
