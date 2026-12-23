#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_duplicate_blocks.py — copy-paste inside a single Dart file must not grow.

Why it exists
-------------
A reviewer reading `lib/` on a public repository has to trust that the code is
one thing, not the same thing written three times. The classic case in this
project is a form screen with a "create directly" branch and a "create from
template" branch that both ended up with their own copy of the save body, and a
metrics screen where the same eight lines of summary card appear at three
different scroll offsets.

This checker measures that, deterministically, from the text of the files. It
does not try to be a clone detector for the whole repository on purpose: blocks
that repeat across *different* files (a picker sheet, a detail screen, an empty
state) are usually idiomatic Flutter structure, and reporting them as debt
would be noise. Duplication **inside one file** is the kind that survives review
and then diverges: someone fixes the bug in one copy and not in the other three.

Method (kept deliberately simple so the number is reproducible)
---------------------------------------------------------------
1. Take every Dart file under `lib/` except `lib/l10n/` (generated).
2. Drop blank lines, comments and lines that are only a bracket or a closing
   token, then collapse runs of whitespace.
3. Slide a window of WINDOW significant lines over what is left. A window
   counts only if the normalized text is at least MIN_CHARS characters, so that
   two `children: [` + two `Text(` lines do not register.
4. Merge overlapping window hits per file into regions. A region is the number
   of source lines it spans.
5. Report regions that appear more than once in the same file.

The thresholds are ratchets: MAX_PER_FILE and MAX_TOTAL are set just above the
values measured on 2026-10-17 so the gate is green today and goes red the moment
the duplication grows. Lowering them is the point of the backlog entry.

Usage:
    python3 scripts/checks/check_duplicate_blocks.py
    python3 scripts/checks/check_duplicate_blocks.py --list
    python3 scripts/checks/check_duplicate_blocks.py --selftest
"""
from __future__ import annotations

import argparse
import hashlib
import re
import sys
from collections import defaultdict
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LIB = REPO_ROOT / "lib"

WINDOW = 8
MIN_CHARS = 180

# Ratchets. Measured 2026-12-09 after sharing the medication form fields:
# worst file 230 lines (finance_screen), total 1694. The budget may grow only
# with a feature that adds unique UI; extract shared pieces first.
MAX_PER_FILE = 230
MAX_TOTAL = 1700

GENERATED_PARTS = ("l10n",)

# Lines that carry no information for clone detection.
BRACKET_ONLY = {"{", "}", "[", "]", "(", ")", "})", "),", "});", "],", "],", "}"}


def _significant(path: Path) -> list[tuple[int, str]]:
    """Return (source line number, normalized text) for meaningful lines."""
    out: list[tuple[int, str]] = []
    for number, raw in enumerate(
        path.read_text(encoding="utf-8", errors="ignore").splitlines(), start=1
    ):
        text = raw.strip()
        if not text or text.startswith("//") or text.startswith("*"):
            continue
        if text in BRACKET_ONLY:
            continue
        out.append((number, re.sub(r"\s+", " ", text)))
    return out


def _is_generated(path: Path) -> bool:
    try:
        rel = path.relative_to(LIB).as_posix()
    except ValueError:
        return False
    return any(part in GENERATED_PARTS for part in rel.split("/")[:-1])


def duplicate_regions() -> dict[Path, list[tuple[int, int]]]:
    """Map file -> merged (start, end) source-line ranges repeated in that file."""
    hashes: dict[str, list[tuple[Path, int]]] = defaultdict(list)
    for path in sorted(LIB.rglob("*.dart")):
        if _is_generated(path):
            continue
        lines = _significant(path)
        for index in range(len(lines) - WINDOW + 1):
            window = lines[index : index + WINDOW]
            body = "\n".join(text for _, text in window)
            if len(body) < MIN_CHARS:
                continue
            digest = hashlib.sha1(body.encode("utf-8")).hexdigest()
            hashes[digest].append((path, window[0][0]))

    per_file: dict[Path, set[int]] = defaultdict(set)
    for locations in hashes.values():
        by_file: dict[Path, list[int]] = defaultdict(list)
        for path, start in locations:
            by_file[path].append(start)
        for path, starts in by_file.items():
            if len(starts) > 1:  # repeated inside the same file
                per_file[path].update(starts)

    regions: dict[Path, list[tuple[int, int]]] = {}
    for path, starts in per_file.items():
        merged: list[tuple[int, int]] = []
        for start in sorted(starts):
            if merged and start <= merged[-1][1]:
                merged[-1] = (merged[-1][0], max(merged[-1][1], start + WINDOW))
            else:
                merged.append((start, start + WINDOW))
        regions[path] = merged
    return regions


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument("--list", action="store_true", help="list every region")
    parser.add_argument(
        "--selftest",
        action="store_true",
        help="run the checker against synthetic snippets in a temp directory",
    )
    args = parser.parse_args()

    if args.selftest:
        return _selftest()

    regions = duplicate_regions()
    per_file = {p: sum(b - a for a, b in rs) for p, rs in regions.items()}
    total = sum(per_file.values())
    offenders = sorted(per_file.items(), key=lambda kv: (-kv[1], str(kv[0])))

    print(
        f"Intra-file duplication: {total} line(s) in {len(regions)} file(s) "
        f"(window {WINDOW} significant lines, >= {MIN_CHARS} chars)."
    )
    if args.list:
        for path, lines in offenders:
            ranges = ", ".join(f"{a}-{b}" for a, b in regions[path])
            print(f"  {lines:5d}  {path.relative_to(REPO_ROOT).as_posix()}  [{ranges}]")

    problems = [
        f"{path.relative_to(REPO_ROOT).as_posix()}: {lines} duplicated line(s) "
        f"> MAX_PER_FILE {MAX_PER_FILE}"
        for path, lines in offenders
        if lines > MAX_PER_FILE
    ]
    if total > MAX_TOTAL:
        problems.append(
            f"total duplicated lines {total} > MAX_TOTAL {MAX_TOTAL}"
        )

    if problems:
        print(f"Duplicate blocks: {len(problems)} problem(s)")
        for problem in problems:
            print(f"  - {problem}")
        return 1
    print(
        "Duplicate blocks: OK "
        f"(worst file {offenders[0][1] if offenders else 0} of {MAX_PER_FILE}, "
        f"total {total} of {MAX_TOTAL})"
    )
    return 0


def _selftest() -> int:
    """The detector must fire on a real copy-paste and stay quiet on distinct code."""
    import tempfile

    repeated = "\n".join(
        [
            "  final controller = TextEditingController(text: value);",
            "  final focus = FocusNode(debugLabel: 'field-$index');",
            "  final validator = (String? input) => input == null || input.isEmpty",
            "      ? 'required'",
            "      : null;",
            "  final onChanged = (String input) => setState(() => value = input);",
            "  final decoration = InputDecoration(labelText: label, filled: true);",
            "  return TextFormField(controller: controller, focusNode: focus);",
            "  // second copy of the same eight lines",
        ]
        * 2
    )
    unique = "\n".join(
        [
            "  final a = TextEditingController(text: 'a');",
            "  final b = TextEditingController(text: 'b');",
            "  return Column(children: [Text(a.text), Text(b.text)]);",
            "  final c = TextEditingController(text: 'c');",
            "  final d = TextEditingController(text: 'd');",
            "  return Row(children: [Text(c.text), Text(d.text)]);",
            "  final e = TextEditingController(text: 'e');",
            "  final f = TextEditingController(text: 'f');",
        ]
    )
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        global LIB
        saved = LIB
        try:
            LIB = base
            (base / "dup.dart").write_text(repeated + "\n", encoding="utf-8")
            (base / "clean.dart").write_text(unique + "\n", encoding="utf-8")
            found = duplicate_regions()
            names = {p.name for p in found}
            if "dup.dart" not in names:
                failures.append("a verbatim copy-paste was not reported")
            if "clean.dart" in names:
                failures.append("distinct code was reported as duplicated")
        finally:
            LIB = saved
    if failures:
        print("selftest FAILED")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("selftest OK (copy-paste detected, distinct code clean)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
