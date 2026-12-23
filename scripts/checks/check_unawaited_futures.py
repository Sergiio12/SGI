#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_unawaited_futures.py — a discarded Future is a write that may not happen.

Why it exists
-------------
In an offline-first app almost every interesting operation is asynchronous and
almost every one of them ends in a disk write: `saveNotes`, `deleteAttachment`,
`flush`, `migrate`. Calling one of those without `await` (and without
`unawaited(...)` saying so on purpose) means the caller continues, the UI reports
success, and the write may still be in flight when the process is killed. The
Dart lint `unawaited_futures` catches this, but enabling it today would fail
`flutter analyze` in CI, so `analysis_options.yaml` lists it as "unmeasured".
This script measures it with the information available without a compiler.

Method
------
1. Walk `lib/`. A *declaration* is a line whose first token is `Future` /
   `FutureOr`, or a line containing `=>`. Those are excluded: they return the
   Future to someone else, they do not discard it.
2. Collect the names that are declared `Future`/`FutureOr` somewhere in the
   project AND never declared with a non-Future return type. Without type
   inference a name that has both kinds of declaration is ambiguous, so it is
   dropped rather than guessed at.
3. A call site is a finding when the line is a statement ending in `;`, contains
   no `await`, no `unawaited`, no `return`, no `=>`, and no assignment.
4. `ALLOWED` lists the sites that are fire-and-forget on purpose and cannot be
   awaited (a `void` lifecycle callback, for instance). Anything not on that
   list fails.

Usage:
    python3 scripts/checks/check_unawaited_futures.py
    python3 scripts/checks/check_unawaited_futures.py --list
    python3 scripts/checks/check_unawaited_futures.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LIB = REPO_ROOT / "lib"

GENERATED_PARTS = ("l10n",)

DECLARATION = re.compile(
    r"^\s*(?:@\w+\s+)*(?:(?:static|external|late|final|const|abstract|sealed|base|interface|mixin)\s+)*"
    r"(Future(?:<[^;{]*?>)?|FutureOr(?:<[^;{]*?>)?)\s+"
    r"([A-Za-z_]\w*)\s*(?:\(|<)",
    re.M,
)
NON_FUTURE_DECLARATION = re.compile(
    r"^\s*(?:@\w+\s+)*(?:(?:static|external|late|final|const)\s+)*"
    r"(?!Future\b|FutureOr\b)(?:void|dynamic|[A-Za-z_][\w<>,\.\?\s]*?)\s+"
    r"([A-Za-z_]\w*)\s*(?:\(|<)"
)
CALL = re.compile(r"(?<![\w.])([a-z_]\w*)\s*\(")

# Fire-and-forget on purpose. `didChangeAppLifecycleState` is `void`, so it
# cannot await; `LockService.lock()` only flips in-memory state and notifies.
ALLOWED = {
    ("lib/services/lock_service.dart", "lock"),
}


def _files() -> list[Path]:
    return [
        p
        for p in sorted(LIB.rglob("*.dart"))
        if not any(part in GENERATED_PARTS for part in p.relative_to(LIB).parts[:-1])
    ]


def _future_only_names(files: list[Path]) -> set[str]:
    future: dict[str, int] = defaultdict(int)
    other: dict[str, int] = defaultdict(int)
    for path in files:
        text = _code_only(path.read_text(encoding="utf-8", errors="ignore"))
        for match in DECLARATION.finditer(text):
            future[match.group(2)] += 1
        for match in NON_FUTURE_DECLARATION.finditer(text):
            other[match.group(1)] += 1
    return {name for name in future if name not in other}


def _code_only(source: str) -> str:
    source = re.sub(r"/\*.*?\*/", " ", source, flags=re.S)
    return re.sub(r"//[^\n]*", " ", source)


# `Future<void> init(` / `Future<List<int>?> load(` is a declaration, not a call
# site: the first token is a type and a name follows it.
TYPE_START = re.compile(r"^\s*(?:Future|FutureOr|void|dynamic|bool|int|double|num|String|[A-Z]\w*)")
DECLARED_HEAD = re.compile(r"^\s*\S+.*?\s+[A-Za-z_]\w*$")


def unawaited_calls(files: list[Path], names: set[str]) -> list[tuple[Path, int, str]]:
    findings: list[tuple[Path, int, str]] = []
    for path in files:
        lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
        continued = False
        for number, raw in enumerate(lines, start=1):
            line = raw.strip()
            if not line or line.startswith("//") or line.startswith("*"):
                continue
            if not line.endswith(";"):
                # `Future<void> f() =>` continues on the next line.
                continued = line.endswith("=>")
                continue
            previous_continued = continued
            continued = False
            if previous_continued:
                continue
            head = line.split("(")[0]
            if TYPE_START.match(head) and DECLARED_HEAD.match(head):
                continue  # declaration
            if any(token in line for token in ("await ", "unawaited", "return ", "=>")):
                continue  # handled, returned or forwarded
            if any(token in line for token in (".then(", ".catchError(", ".ignore(", ".timeout(")):
                continue  # continuation attached to the Future
            if "=" in head:
                continue  # assigned to something
            for match in CALL.finditer(line):
                if match.group(1) in names:
                    findings.append((path, number, line[:110]))
                    break
    return findings


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument("--list", action="store_true", help="list every finding")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        return _selftest()

    files = _files()
    names = _future_only_names(files)
    findings = unawaited_calls(files, names)
    flagged = [
        f
        for f in findings
        if (f[0].relative_to(REPO_ROOT).as_posix(), f[2].split("(")[0]) not in ALLOWED
    ]

    print(
        f"Unawaited Futures: {len(findings)} call site(s) to methods that always "
        f"return a Future; {len(findings) - len(flagged)} on the documented "
        f"allowlist."
    )
    if args.list:
        for path, number, line in flagged:
            print(f"  {path.relative_to(REPO_ROOT).as_posix()}:{number}: {line}")

    if flagged:
        print(f"Unawaited Futures: {len(flagged)} problem(s)")
        for path, number, line in flagged:
            print(
                f"  - {path.relative_to(REPO_ROOT).as_posix()}:{number}: {line}"
            )
        return 1
    print("Unawaited Futures: OK")
    return 0


def _selftest() -> int:
    import tempfile

    source = (
        "class Store {\n"
        "  Future<void> save(String id) async {}\n"
        "  Future<void> flush() async {}\n"
        "  String label(String id) => id;\n"
        "  void caller() {\n"
        "    save('a');\n"          # finding
        "    final x = label('b');\n"  # not a Future
        "    save('c').then((_) {});\n"  # handled
        "  }\n"
        "  Future<void> other() => save('d');\n"  # returned, not discarded
        "  Future<void> awaited() async {\n"
        "    await save('e');\n"
        "  }\n"
        "  void notify() {\n"
        "    flush();\n"            # finding
        "  }\n"
        "}\n"
    )
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        global LIB
        saved = LIB
        try:
            LIB = Path(tmp)
            (Path(tmp) / "store.dart").write_text(source, encoding="utf-8")
            names = _future_only_names([Path(tmp) / "store.dart"])
            if "save" not in names or "label" in names:
                failures.append("Future-returning names were not classified")
            found = unawaited_calls([Path(tmp) / "store.dart"], names)
            lines = {number for _, number, _ in found}
            if 6 not in lines:
                failures.append("the discarded `save('a')` call was not reported")
            if 15 not in lines:
                failures.append("the discarded `flush()` call was not reported")
            if len(found) != 2:
                failures.append(
                    f"expected exactly 2 findings, got {len(found)}: {found}"
                )
        finally:
            LIB = saved
    if failures:
        print("selftest FAILED")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("selftest OK (discarded Future reported, returned/awaited/handled ignored)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
