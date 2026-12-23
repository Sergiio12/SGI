#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
generate_changelog.py — write the "what's new" entry of a release from the commits.

Why it exists
-------------
The changelog the user reads after an update must not be written twice: once
in the commit message and once in the app. This script takes the commits that
the release contains and turns their messages into the entry of the bundled
`assets/changelog.json`, which the app shows once per new build.

Usage:
    python3 scripts/generate_changelog.py                # preview the entry
    python3 scripts/generate_changelog.py --write        # write the file
    python3 scripts/generate_changelog.py --since v2.1.0  # explicit base ref

The entry is written for the version and build number of `pubspec.yaml`, so
the order is: bump the version first, then generate the changelog.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from datetime import date
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
PUBSPEC = REPO_ROOT / "pubspec.yaml"
CHANGELOG = REPO_ROOT / "assets" / "changelog.json"

MAX_NOTES = 20

# Commits that only touch the repository itself: the user does not see them.
INTERNAL_PREFIXES = ("docs", "chore", "ci", "test", "merge", "version")


def fail(message: str) -> None:
    print(f"ERROR: {message}")
    sys.exit(1)


def read_version() -> tuple[str, int]:
    content = PUBSPEC.read_text(encoding="utf-8")
    match = re.search(r"^version:\s*(.+)$", content, re.MULTILINE)
    if not match:
        fail("could not find the 'version:' field in pubspec.yaml")
    version = match.group(1).strip()
    build_match = re.search(r"\+(\d+)$", version)
    if not build_match:
        fail(f"the version '{version}' has no numeric build number")
    return version.split("+")[0], int(build_match.group(1))


def git(*args: str) -> str:
    try:
        result = subprocess.run(
            ["git", *args],
            check=True,
            capture_output=True,
            text=True,
            # The commit messages are UTF-8; the Windows console is not, and
            # reading them with its code page would mangle every accent.
            encoding="utf-8",
            errors="replace",
            cwd=REPO_ROOT,
        )
    except subprocess.CalledProcessError as error:
        fail(f"git {' '.join(args)} failed: {error.stderr.strip()}")
    except FileNotFoundError:
        fail("git is not available in this environment")
    return result.stdout


def read_entries() -> list[dict]:
    if not CHANGELOG.exists():
        return []
    try:
        data = json.loads(CHANGELOG.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        fail(f"assets/changelog.json is not valid JSON: {error}")
    entries = data.get("entries")
    if not isinstance(entries, list):
        fail("assets/changelog.json must hold an 'entries' list")
    return entries


def base_ref(entries: list[dict], since: str | None) -> str:
    if since:
        return since
    if entries:
        commit = entries[-1].get("commit")
        if commit:
            # The last entry already covers its own commit; start after it so
            # a release does not repeat the previous changelog note.
            return commit
    # Alphabetical order breaks past v9 (v10.0.0 sorts before v9.0.0), so sort by version.
    tags = git("tag", "--list", "v*", "--sort=-v:refname").split()
    if tags:
        return tags[0]
    fail(
        "there is no previous changelog entry and no tag to start from; "
        "pass --since <ref>"
    )


def unwrap(text: str) -> str:
    """The commit body without the hard wraps of the terminal.

    A paragraph of the commit message is written wrapped at 75 columns; the
    modal shows it as a paragraph, not as a terminal.
    """
    paragraphs = []
    for block in re.split(r"\n\s*\n", text.strip()):
        lines = [line.strip() for line in block.splitlines() if line.strip()]
        if lines:
            paragraphs.append(" ".join(lines))
    return "\n\n".join(paragraphs)


def category_for(subject: str, body: str) -> str:
    """Group a release note for the changelog modal."""
    text = f"{subject} {body}".lower()
    if any(
        word in text
        for word in ("seguridad", "security", "privacidad", "privacy", "http", "cifrado", "firmad")
    ):
        return "security"
    if subject.lower().startswith(("feat", "feature", "nuevo", "nueva", "añad", "anad", "incorpora")):
        return "features"
    return "improvements"


def commits_since(ref: str) -> list[dict]:
    log = git(
        "log",
        f"{ref}..HEAD",
        "--reverse",
        "--pretty=format:%H%x1f%s%x1f%b%x1e",
    )
    notes = []
    for chunk in log.split("\x1e"):
        chunk = chunk.strip("\n")
        if not chunk.strip():
            continue
        parts = chunk.split("\x1f")
        if len(parts) < 2:
            continue
        sha, subject = parts[0].strip(), parts[1].strip()
        body = unwrap(parts[2]) if len(parts) > 2 else ""
        if subject.lower().startswith(INTERNAL_PREFIXES):
            continue
        notes.append(
            {
                "title": subject,
                "details": body,
                "category": category_for(subject, body),
                "commit": sha,
            }
        )
    return notes


def build_entry(entries: list[dict], version: str, build: int, notes: list[dict]) -> list[dict]:
    entry = {
        "version": version,
        "build": build,
        "date": date.today().isoformat(),
        "notes": [
            {
                "title": note["title"],
                "details": note["details"],
                "category": note.get("category", "improvements"),
            }
            for note in notes
        ],
        "commit": git("rev-parse", "HEAD").strip(),
    }
    # The same version is replaced instead of duplicated.
    updated = [item for item in entries if item.get("version") != version]
    updated.append(entry)
    updated.sort(key=lambda item: int(item.get("build", 0)))
    return updated


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument(
        "--write",
        action="store_true",
        help="write assets/changelog.json instead of only printing the entry",
    )
    parser.add_argument(
        "--since",
        help="commit or tag to start from (default: the previous entry)",
    )
    args = parser.parse_args()

    version, build = read_version()
    entries = read_entries()
    ref = base_ref(entries, args.since)
    notes = commits_since(ref)

    print(f">> Version: {version}+{build}")
    print(f">> Commits since {ref}: {len(notes)}")
    if not notes:
        print("   Nothing new since the last entry; the app will show no changelog.")
        return 0
    if len(notes) > MAX_NOTES:
        print(
            f"   NOTE: {len(notes)} commits is a long changelog; the modal "
            f"scrolls and shows all of them, but consider a shorter release range."
        )

    updated = build_entry(entries, version, build, notes)
    payload = {"entries": updated}

    for note in notes:
        print(f"   - {note['title']}")

    if not args.write:
        print("\nDRY-RUN: nothing written. Use --write to update the file.")
        return 0

    CHANGELOG.parent.mkdir(parents=True, exist_ok=True)
    CHANGELOG.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"\n  + {CHANGELOG.relative_to(REPO_ROOT)} updated")
    return 0


if __name__ == "__main__":
    sys.exit(main())
