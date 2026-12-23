#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
Professional version bumper for Flutter projects.

Usage:
  python scripts/bump_version.py [auto|patch|minor|major|beta] [--dry-run]

  auto    - Detects bump type from latest commit message:
            #MAJOR -> major bump, #MINOR -> minor bump,
            otherwise -> beta bump (patch+1, pre-release=beta)
  patch   - Increment patch version
  minor   - Increment minor version, reset patch to 0
  major   - Increment major version, reset minor and patch to 0
  beta    - Beta/development bump: patch+1, pre-release=beta, build number increments by one

Examples:
  python scripts/bump_version.py beta
  python scripts/bump_version.py patch
  python scripts/bump_version.py minor --dry-run
  python scripts/bump_version.py major

Conventions:
  - Semantic versioning: MAJOR.MINOR.PATCH-PRERELEASE+BUILD
  - Pre-release versions sort before release (1.0.0-beta < 1.0.0)
  - Build number increments monotonically from the current pubspec.yaml value
  - For Android versionCode compatibility, build is always numeric
"""

import argparse
import re
import subprocess
import sys
import time
from pathlib import Path

PLAY_VERSION_CODE_LIMIT = 2_100_000_000


def get_pubspec_path() -> Path:
    script_dir = Path(__file__).resolve().parent
    project_root = script_dir.parent
    pubspec = project_root / "pubspec.yaml"
    if not pubspec.exists():
        print(f"ERROR: pubspec.yaml not found at {pubspec}")
        sys.exit(1)
    return pubspec


def read_version(pubspec: Path) -> str:
    content = pubspec.read_text(encoding="utf-8")
    match = re.search(r'^version:\s*(.+)$', content, re.MULTILINE)
    if not match:
        print("ERROR: Could not find 'version:' field in pubspec.yaml")
        sys.exit(1)
    return match.group(1).strip()


def write_version(pubspec: Path, new_version: str) -> None:
    content = pubspec.read_text(encoding="utf-8")
    updated = re.sub(
        r'^version:\s*.+$',
        f'version: {new_version}',
        content,
        count=1,
        flags=re.MULTILINE,
    )
    pubspec.write_text(updated, encoding="utf-8")


def write_readme_version(pubspec: Path, new_version: str) -> bool:
    """Keeps the version literals in README.md and README.es.md in sync."""
    targets = (
        ("README.md", r"(current declaration is `)[^`]+(`)"),
        ("README.es.md", r"(la declaración actual es `)[^`]+(`)"),
    )
    updated_any = False
    for name, pattern in targets:
        readme = pubspec.parent / name
        if not readme.exists():
            continue
        content = readme.read_text(encoding="utf-8")
        updated = re.sub(pattern, rf"\g<1>{new_version}\g<2>", content, count=1)
        if updated != content:
            readme.write_text(updated, encoding="utf-8")
            updated_any = True
    return updated_any


def parse_version(version_str: str) -> dict:
    """
    Parse a version string into components.
    Supports: 1.2.3, 1.2.3-beta, 1.2.3-beta+4, 1.2.3-beta+23a
    Build metadata is stored as string but should be numeric for Flutter.
    """
    pattern = r'^(\d+)\.(\d+)\.(\d+)(?:-([a-zA-Z0-9.]+))?(?:\+(.+))?$'
    match = re.match(pattern, version_str)
    if not match:
        print(f"ERROR: Cannot parse version string: {version_str}")
        print("   Expected format: MAJOR.MINOR.PATCH[-PRERELEASE][+BUILD]")
        sys.exit(1)

    build_str = match.group(5) or "0"
    # Extract numeric portion from build (e.g., "23a" -> 23)
    build_match = re.match(r'(\d+)', build_str)
    build_num = int(build_match.group(1)) if build_match else 0

    return {
        "major": int(match.group(1)),
        "minor": int(match.group(2)),
        "patch": int(match.group(3)),
        "pre": match.group(4) or "",
        "build": build_num,
    }


def format_version(parts: dict) -> str:
    version = f"{parts['major']}.{parts['minor']}.{parts['patch']}"
    if parts["pre"]:
        version += f"-{parts['pre']}"
    if parts["build"] > 0:
        version += f"+{parts['build']}"
    return version


def bump_version(current: str, bump_type: str, dry_run: bool) -> str:
    parts = parse_version(current)
    build = parts["build"]
    is_pre = bool(parts["pre"])

    if bump_type == "auto":
        bump_type = _detect_bump_from_commit()
        branch = _get_current_branch()
        if bump_type == "beta" and branch in ("master", "main"):
            bump_type = "patch"

    if bump_type == "beta":
        parts["patch"] += 1
        parts["pre"] = "beta"

    elif bump_type == "patch":
        if not is_pre:
            parts["patch"] += 1
        parts["pre"] = ""

    elif bump_type == "minor":
        parts["minor"] += 1
        parts["patch"] = 0
        parts["pre"] = ""

    elif bump_type == "major":
        parts["major"] += 1
        parts["minor"] = 0
        parts["patch"] = 0
        parts["pre"] = ""

    else:
        print(f"ERROR: Unknown bump type: {bump_type}")
        print("   Valid options: auto, patch, minor, major, beta")
        sys.exit(1)

    # Two bumps within the same second must still produce distinct,
    # monotonic build numbers (the seed is a Unix timestamp).
    parts["build"] = max(parts["build"] + 1, int(time.time()))

    if parts["build"] <= 0 or parts["build"] >= PLAY_VERSION_CODE_LIMIT:
        print(
            "ERROR: Build number must be positive and below the "
            f"versionCode limit ({PLAY_VERSION_CODE_LIMIT:,})."
        )
        print("   Select a new build-number scheme before creating another release.")
        sys.exit(1)

    new_version = format_version(parts)

    if not dry_run:
        print(f"  {current}  ->  {new_version}")
    else:
        print(f"  {current}  ->  {new_version}  [DRY-RUN - no changes written]")

    return new_version


def _get_current_branch() -> str:
    try:
        result = subprocess.run(
            ["git", "branch", "--show-current"],
            check=True, capture_output=True, text=True,
        )
        return result.stdout.strip()
    except (subprocess.CalledProcessError, FileNotFoundError):
        return ""


def _detect_bump_from_commit() -> str:
    try:
        result = subprocess.run(
            ["git", "log", "-1", "--pretty=%B"],
            check=True,
            capture_output=True,
            text=True,
        )
        msg = result.stdout.strip()
        if "#MAJOR" in msg:
            return "major"
        if "#MINOR" in msg:
            return "minor"
    except (subprocess.CalledProcessError, FileNotFoundError):
        pass
    return "beta"


def main():
    parser = argparse.ArgumentParser(
        description="Bump project version following semantic versioning.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  python scripts/bump_version.py beta
  python scripts/bump_version.py patch
  python scripts/bump_version.py minor --dry-run
  python scripts/bump_version.py major
        """,
    )
    parser.add_argument(
        "bump",
        nargs="?",
        default="auto",
        choices=["auto", "patch", "minor", "major", "beta"],
        help="Version component to bump (default: auto)",
    )
    parser.add_argument(
        "--dry-run",
        "-n",
        action="store_true",
        help="Show what would change without modifying files",
    )

    args = parser.parse_args()

    pubspec = get_pubspec_path()
    current = read_version(pubspec)
    print(f"\n>> Current version: {current}")
    print(f">> Bump: {args.bump}")

    new_version = bump_version(current, args.bump, args.dry_run)

    if new_version == current:
        print("   Same version — nothing to do.")
        return

    if not args.dry_run:
        write_version(pubspec, new_version)
        print("  + pubspec.yaml updated")
        if write_readme_version(pubspec, new_version):
            print("  + README.md / README.es.md updated")
        print(f"\nDone! New version: {new_version}")
    else:
        print(f"\nDRY-RUN completed. No files modified.")


if __name__ == "__main__":
    main()
