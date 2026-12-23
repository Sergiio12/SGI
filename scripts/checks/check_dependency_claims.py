#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_dependency_claims.py — keeps the README's privacy claims true.

Why it exists
-------------
The README and `docs/PRIVACY_DATA_INVENTORY.md` make claims a reviewer can check
in seconds: "no analytics", "no video player", "no first-party backend". The
fastest way to lose credibility on a public source-available project is for one
of those claims to silently become false when a dependency is added.

This check reads `pubspec.yaml` and fails if a dependency contradicts a declared
claim. Adding analytics or a video player is a legitimate product decision; it
just has to come with a documentation change, and this check forces that change
to be explicit.

Usage:
    python3 scripts/checks/check_dependency_claims.py
    python3 scripts/checks/check_dependency_claims.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

# Claim -> dependency name fragments that would contradict it.
# Keep this list small and provable: each entry must map to a sentence that is
# actually written in README.md or the privacy inventory.
FORBIDDEN_DEPENDENCIES = {
    "no analytics or crash reporting": (
        "firebase_analytics",
        "firebase_crashlytics",
        "sentry_flutter",
        "mixpanel",
        "amplitude_flutter",
        "posthog_flutter",
        "appsflyer_sdk",
        "adjust_sdk",
    ),
    "no video player": (
        "video_player",
        "chewie",
        "better_player",
        "flick_video_player",
    ),
    "no first-party sync or backend SDK": (
        "supabase_flutter",
        "appwrite",
        "parse_server_sdk_flutter",
        "aws_amplify_flutter",
        "graphql_flutter",
    ),
}

# Dependencies whose mere presence is fine, listed so the check can explain what
# it inspected.
EXPECTED_SENSITIVE = {
    "flutter_secure_storage": "platform secure storage for the data key",
    "cryptography": "AES-256-GCM for data at rest",
    "local_auth": "biometrics mediated by the OS",
    "geolocator": "optional current position for maps/parking",
    "http": "third-party catalogue and place lookups",
    "image_picker": "attachments chosen by the user",
}


def read_pubspec() -> str:
    path = REPO_ROOT / "pubspec.yaml"
    if not path.exists():
        raise SystemExit("pubspec.yaml not found")
    return path.read_text(encoding="utf-8", errors="ignore")


def declared_dependencies(text: str) -> set[str]:
    """Names declared under `dependencies:` and `dev_dependencies:`."""
    names: set[str] = set()
    section = None
    for raw in text.splitlines():
        line = raw.rstrip()
        if not line or line.lstrip().startswith("#"):
            continue
        if not line.startswith(" "):
            key = line.partition(":")[0].strip()
            section = key if key in ("dependencies", "dev_dependencies") else None
            continue
        if section is None:
            continue
        stripped = line.strip()
        if stripped.startswith("sdk:") or stripped.startswith("git:") or stripped.startswith("path:"):
            continue
        name = stripped.partition(":")[0].strip()
        if name:
            names.add(name)
    return names


def selftest() -> int:
    problems = 0
    readme = REPO_ROOT / "README.md"
    inventory = REPO_ROOT / "docs" / "PRIVACY_DATA_INVENTORY.md"
    for path in (readme, inventory):
        if not path.exists():
            print(f"SELFTEST FAIL: {path.name} not found")
            problems += 1
    text = readme.read_text(encoding="utf-8", errors="ignore") if readme.exists() else ""
    for claim in FORBIDDEN_DEPENDENCIES:
        # Each claim must be backed by a sentence in the README.
        keywords = {
            "no analytics or crash reporting": "analytics",
            "no video player": "video player",
            "no first-party sync or backend SDK": "backend",
        }[claim]
        if keywords not in text.lower():
            print(f"SELFTEST FAIL: claim '{claim}' has no matching sentence in README.md")
            problems += 1
    if problems:
        return 1
    print(f"selftest OK ({len(FORBIDDEN_DEPENDENCIES)} claims backed by the README)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify dependency claims in the docs")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    text = read_pubspec()
    deps = declared_dependencies(text)
    problems: list[str] = []
    for claim, fragments in FORBIDDEN_DEPENDENCIES.items():
        for dep in sorted(deps):
            if any(fragment in dep for fragment in fragments):
                problems.append(f"dependency '{dep}' contradicts the claim '{claim}'")

    if problems:
        print(f"Dependency claims: {len(problems)} contradiction(s)")
        for line in problems:
            print(f"  - {line}")
        print("\nEither remove the dependency or update README.md and")
        print("docs/PRIVACY_DATA_INVENTORY.md so the claim matches reality.")
        return 1

    sensitive = sorted(d for d in deps if d in EXPECTED_SENSITIVE)
    print(f"Dependency claims: OK — {len(deps)} dependencies, none contradicts a documented claim")
    if sensitive:
        print("Sensitive-but-declared dependencies:")
        for dep in sensitive:
            print(f"  - {dep}: {EXPECTED_SENSITIVE[dep]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
