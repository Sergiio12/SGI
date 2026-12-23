#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Validate a stable vMAJOR.MINOR.PATCH tag against pubspec.yaml for release CI."""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TAG_RE = re.compile(r"^v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
VERSION_RE = re.compile(
    r"^(?P<marketing>(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*))\+(?P<build>0|[1-9]\d*)$"
)
PLAY_VERSION_CODE_LIMIT = 2_100_000_000


def parse_tag(tag: str) -> tuple[int, int, int] | None:
    match = TAG_RE.fullmatch(tag)
    if not match:
        return None
    return tuple(int(part) for part in match.groups())


def parse_stable_version(version: str) -> tuple[str, int] | None:
    match = VERSION_RE.fullmatch(version.strip())
    if not match:
        return None
    return match.group("marketing"), int(match.group("build"))


def extract_pubspec_version(text: str) -> str | None:
    match = re.search(r"^version:\s*([^\s#]+)\s*$", text, re.MULTILINE)
    return match.group(1) if match else None


def validate_values(
    tag: str,
    pubspec_version: str,
    previous_releases: list[tuple[tuple[int, int, int], int]],
) -> tuple[str, int]:
    tag_tuple = parse_tag(tag)
    if tag_tuple is None:
        raise ValueError("release tag must be stable vMAJOR.MINOR.PATCH (for example v2.1.15)")

    parsed = parse_stable_version(pubspec_version)
    if parsed is None:
        raise ValueError("pubspec version must be stable MAJOR.MINOR.PATCH+NUMERIC_BUILD; prereleases cannot be published")
    marketing_version, build_number = parsed

    if marketing_version != ".".join(str(part) for part in tag_tuple):
        raise ValueError(
            f"tag {tag!r} does not match pubspec marketing version {marketing_version!r}"
        )
    if build_number <= 0 or build_number >= PLAY_VERSION_CODE_LIMIT:
        raise ValueError(
            f"build number must be positive and below versionCode limit {PLAY_VERSION_CODE_LIMIT:,}"
        )

    for previous_version, previous_build in previous_releases:
        if previous_version > tag_tuple:
            raise ValueError(
                f"tag {tag!r} is older than an already tagged stable release "
                f"v{'.'.join(str(part) for part in previous_version)}"
            )
        if previous_version == tag_tuple:
            raise ValueError(
                f"stable version {tag!r} already exists as another release tag"
            )
        if build_number <= previous_build:
            raise ValueError(
                f"build number {build_number} must exceed previous release build {previous_build}"
            )

    return marketing_version, build_number


def read_current_version() -> str:
    version = extract_pubspec_version((ROOT / "pubspec.yaml").read_text(encoding="utf-8"))
    if version is None:
        raise ValueError("could not find version in pubspec.yaml")
    return version


def previous_tag_builds(current_tag: str) -> list[tuple[tuple[int, int, int], int]]:
    result = subprocess.run(
        ["git", "tag", "--list", "v*"],
        cwd=ROOT,
        check=True,
        capture_output=True,
        text=True,
    )
    previous: list[tuple[tuple[int, int, int], int]] = []
    for tag in result.stdout.splitlines():
        version_tuple = parse_tag(tag)
        if version_tuple is None or tag == current_tag:
            continue
        show = subprocess.run(
            ["git", "show", f"{tag}:pubspec.yaml"],
            cwd=ROOT,
            check=True,
            capture_output=True,
            text=True,
        )
        tag_version = extract_pubspec_version(show.stdout)
        parsed = parse_stable_version(tag_version or "")
        if parsed is None:
            raise ValueError(f"previous stable tag {tag} has no stable numeric pubspec version")
        tagged_marketing_version = ".".join(str(part) for part in version_tuple)
        if parsed[0] != tagged_marketing_version:
            raise ValueError(
                f"previous stable tag {tag} does not match its pubspec version {parsed[0]!r}"
            )
        previous.append((version_tuple, parsed[1]))
    return previous


def self_test() -> None:
    assert parse_tag("v2.1.15") == (2, 1, 15)
    assert parse_tag("v2.1.15-beta") is None
    assert parse_tag("2.1.15") is None
    assert parse_stable_version("2.1.15+1790509175") == ("2.1.15", 1_790_509_175)
    assert parse_stable_version("2.1.15-beta+1790509175") is None
    assert validate_values("v2.1.15", "2.1.15+1790509175", [((2, 1, 14), 1_790_509_174)]) == (
        "2.1.15",
        1_790_509_175,
    )
    for tag, version, previous in (
        ("v2.1.15", "2.1.14+1790509175", []),
        ("v2.1.15-beta", "2.1.15+1790509175", []),
        ("v2.1.15", "2.1.15+1790509174", [((2, 1, 14), 1_790_509_174)]),
        ("v2.1.15", "2.1.15+1790509175", [((2, 1, 16), 1_790_509_176)]),
        ("v2.1.15", "2.1.15+1790509175", [((2, 1, 15), 1_790_509_175)]),
    ):
        try:
            validate_values(tag, version, previous)
        except ValueError:
            pass
        else:
            raise AssertionError(f"expected release version check to reject {tag} / {version}")


def main() -> int:
    if len(sys.argv) == 2 and sys.argv[1] == "--selftest":
        self_test()
        print("Release tag validation self-test passed.")
        return 0

    try:
        tag = os.environ.get("GITHUB_REF_NAME", "")
        tag_tuple = parse_tag(tag)
        if tag_tuple is None:
            raise ValueError("GITHUB_REF_NAME must be a stable vMAJOR.MINOR.PATCH tag")
        version, build_number = validate_values(
            tag,
            read_current_version(),
            previous_tag_builds(tag),
        )
        output_path = os.environ.get("GITHUB_OUTPUT")
        if output_path:
            with open(output_path, "a", encoding="utf-8") as output:
                output.write(f"version={version}\n")
                output.write(f"build_number={build_number}\n")
    except (OSError, subprocess.CalledProcessError, ValueError) as error:
        print(f"Release tag validation failed: {error}", file=sys.stderr)
        return 1

    print(f"Validated release tag v{version} with monotonic build number {build_number}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
