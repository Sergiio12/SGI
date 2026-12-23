#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_safe_area.py — no screen may draw its content under the system insets.

Why it exists
-------------
Android 15 (API 35) and later draw every app edge to edge, so a screen
whose body is not inside a `SafeArea` puts its last row under the gesture
bar and its first row under the status bar or the notch. The bug is
invisible in the emulator without a cutout and it is easy to reintroduce
in a new screen, so the rule is checked instead of remembered.

What it decides
---------------
* Every `Scaffold` must have a `SafeArea` in its body, either directly or
  through the `SafeAreaScaffold` helper.
* A body that is only a `Center(...)` is left alone: centred content is
  never under an inset.
* Every `showModalBottomSheet` must wrap its content in a `SafeArea`;
  `showDialog` already does it (`useSafeArea` is true by default).

Usage:
    python3 scripts/checks/check_safe_area.py
    python3 scripts/checks/check_safe_area.py --list
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LIB = REPO_ROOT / "lib"

# Screens whose body is safe by construction. The reason travels with the
# entry: a screen that changes must change this list too.
ALLOWED = {
    "lib/screen/calendar/calendar_screen.dart":
        "tab screen: rendered inside the home screen SafeArea",
    "lib/screen/diary/diary_screen.dart":
        "tab screen: rendered inside the home screen SafeArea",
    "lib/screen/inbox/inbox_screen.dart":
        "tab screen: rendered inside the home screen SafeArea",
    "lib/screen/loading/loading_screen.dart":
        "splash screen: the whole surface is the background",
    "lib/screen/today/weekly_review_screen.dart":
        "error state of a screen whose real body is inset",
}

SCAFFOLD = re.compile(r"\bScaffold\(")
BOTTOM_SHEET = re.compile(r"showModalBottomSheet")


def _balanced(text: str, start: int) -> str:
    """The expression that starts at `start`, brackets balanced."""
    depth = 0
    index = start
    while index < len(text):
        char = text[index]
        if char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
            if depth == 0:
                return text[start : index + 1]
        index += 1
    return text[start:]


def _body_of(text: str, scaffold_at: int) -> str | None:
    """The body expression of the Scaffold that starts at `scaffold_at`."""
    window = text[scaffold_at : scaffold_at + 6000]
    found = re.search(r"\bbody\s*:", window)
    if not found:
        return None
    start = scaffold_at + found.end()
    return _balanced(text, start).lstrip()


def check() -> list[str]:
    problems: list[str] = []
    for path in sorted(LIB.rglob("*.dart")):
        rel = path.relative_to(REPO_ROOT).as_posix()
        text = path.read_text(encoding="utf-8", errors="ignore")
        for match in SCAFFOLD.finditer(text):
            line = text[: match.start()].count("\n") + 1
            body = _body_of(text, match.start())
            if body is None:
                continue
            if "SafeArea" in body:
                continue
            if body.startswith("Center(") or body.startswith("const Center("):
                continue
            if rel in ALLOWED:
                continue
            problems.append(f"{rel}:{line}: Scaffold body is not inside a SafeArea")
        for match in BOTTOM_SHEET.finditer(text):
            line = text[: match.start()].count("\n") + 1
            window = text[match.start() : match.start() + 2500]
            if "SafeArea" not in window:
                problems.append(f"{rel}:{line}: bottom sheet content is not inside a SafeArea")
    return problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        return _selftest()

    problems = check()
    if args.list:
        for problem in problems:
            print(f"  {problem}")
    if problems:
        print(f"Unsafe screens: {len(problems)} problem(s)")
        for problem in problems:
            print(f"  - {problem}")
        print("\nWrap the body in SafeArea (top: false when the screen has an")
        print("AppBar) or add the file to ALLOWED with the reason it is safe.")
        return 1
    print("Unsafe screens: OK — every screen and sheet respects the insets")
    return 0


def _selftest() -> int:
    """The checker must flag an unsafe body and spare the safe ones."""
    unsafe = "return Scaffold(body: ListView(children: []),"
    safe = "return Scaffold(body: SafeArea(child: ListView(children: [])),"
    centered = "return Scaffold(body: const Center(child: Text('x')),"
    failures = []
    if "SafeArea" in _body_of(unsafe, unsafe.index("Scaffold(")) or "SafeArea" not in _body_of(
        safe, safe.index("Scaffold(")
    ):
        failures.append("the body reader did not find the SafeArea wrapper")
    centered_body = _body_of(centered, centered.index("Scaffold("))
    if not centered_body.startswith("const Center("):
        failures.append("a centered body was not recognised")
    if failures:
        print("SELFTEST FAILED")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("selftest OK (unsafe body detected, safe and centered bodies spared)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
