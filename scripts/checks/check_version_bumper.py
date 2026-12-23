#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Regression checks for monotonic Flutter build numbers."""
import re
import time
from contextlib import redirect_stdout
from importlib.util import module_from_spec, spec_from_file_location
from io import StringIO
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MODULE_SPEC = spec_from_file_location("sgi_bump_version", ROOT / "scripts/bump_version.py")
if MODULE_SPEC is None or MODULE_SPEC.loader is None:
    raise SystemExit("could not load scripts/bump_version.py")
MODULE = module_from_spec(MODULE_SPEC)
MODULE_SPEC.loader.exec_module(MODULE)


def bump(version: str, kind: str) -> str:
    with redirect_stdout(StringIO()):
        return MODULE.bump_version(version, kind, dry_run=True)


def build_of(version: str) -> int:
    match = re.search(r"\+(\d+)$", version)
    if match is None:
        raise SystemExit(f"bumped version lost its numeric build: {version}")
    return int(match.group(1))


def main() -> int:
    cases = {
        ("2.1.14-beta+1790509174", "patch"): "2.1.14",
        ("2.1.14+1790509175", "patch"): "2.1.15",
        ("2.1.14+1790509175", "beta"): "2.1.15-beta",
        ("2.1.14+1790509175", "minor"): "2.2.0",
        ("2.1.14+1790509175", "major"): "3.0.0",
    }
    for (version, kind), expected_prefix in cases.items():
        before_build = build_of(version)
        before = int(time.time())
        actual = bump(version, kind)
        if not actual.startswith(expected_prefix + "+"):
            raise SystemExit(
                f"{kind} bump from {version}: expected {expected_prefix}+…, got {actual}"
            )
        after_build = build_of(actual)
        if after_build <= before_build:
            raise SystemExit(
                f"{kind} bump from {version}: build {after_build} is not strictly "
                f"greater than {before_build}"
            )
        if after_build < before - 1:
            raise SystemExit(
                f"{kind} bump from {version}: build {after_build} fell behind the "
                f"wall clock seed ({before})"
            )

    with redirect_stdout(StringIO()):
        try:
            MODULE.bump_version("2.1.14+2099999999", "patch", dry_run=True)
        except SystemExit:
            pass
        else:
            raise SystemExit("bump past the versionCode limit was not rejected")

    print(
        f"Monotonic version bumper passed ({len(cases)} cases plus versionCode limit guard)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
