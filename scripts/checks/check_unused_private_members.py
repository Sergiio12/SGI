#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_unused_private_members.py — a private member nobody calls is dead code.

Why it exists
-------------
`unused_element` is an analyzer *warning*, and `flutter analyze` fails on
warnings. A private method, field or top-level function that nothing references
is also exactly what a reviewer reads as "this used to do something": it costs
attention and it lies about the shape of the code.

This is the same job `check_unreferenced_lib_files.py` does for whole files, one
level down. It measured 1515 private declarations across `lib/` and `test/` and
found exactly one real case (`MediaSearchService._api`, a leftover of the TVmaze
base URL that was already inlined at its point of use).

Method, and the four traps it fell into
---------------------------------------
A declaration is a line that introduces a name, and in Dart that always means
one of three shapes: a return type before the name, `var`/`final`/`const`/`late`,
or `get`/`set`. A call site has none of those. Everything below exists because
the naive version of this rule produced hundreds of false positives:

1. **The generic parameter list must not contain `>`** — otherwise `<` swallows
   `> get tasksResults => _resultsOf` up to the `>` of the arrow, and every
   getter body looks like a declaration. It must not contain `(`, `;` or `{`
   either.
2. **Block comments are replaced by the same number of newlines**, not by a
   space, or every line after one shifts and the numbers stop meaning anything.
3. **A reference may be preceded by a dot.** Dart privacy is *library*-wide, so
   `other._field` inside the same library is a real reference. Excluding the dot
   reported every private field read through another object.
4. **A declaration line is not counted as a reference to itself.** `var x = 1;`
   matches the assignment pattern too.

Usage:
    python3 scripts/checks/check_unused_private_members.py
    python3 scripts/checks/check_unused_private_members.py --list
    python3 scripts/checks/check_unused_private_members.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LIB = REPO_ROOT / "lib"
TEST = REPO_ROOT / "test"

GENERATED_PARTS = ("l10n",)

# A private declaration. See the docstring for why each part is there.
DECLARATION = re.compile(
    r"^[ \t]*(?:@\w+[ \t]*)*"
    r"(?:(?:static|final|const|late|external|abstract|covariant)[ \t]+)*"
    r"(?:"
    r"(?:var|final|const|late)[ \t]+"
    r"|(?:Future|FutureOr|void|dynamic|bool|int|double|num|String|Map|List|Set|"
    r"[A-Z]\w*)(?:<[^;{()<>]*?>)?[ \t]+"
    r"|(?:get|set)[ \t]+"
    r")"
    r"(_[A-Za-z_]\w*)[ \t]*(?:\(|=|=>|;|\{)"
)
# A reference: the name on its own. No dot exclusion (library-wide privacy).
REFERENCE = re.compile(r"(?<!\w)(_[A-Za-z_]\w*)(?!\w)")
BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.S)
LINE_COMMENT = re.compile(r"//[^\n]*")


def _files() -> list[Path]:
    found = {p.resolve() for p in LIB.rglob("*.dart")}
    found |= {p.resolve() for p in TEST.rglob("*.dart")}
    return [
        p for p in sorted(found) if not any(part in GENERATED_PARTS for part in p.parts)
    ]


def _code(path: Path) -> str:
    source = path.read_text(encoding="utf-8", errors="ignore")
    # Keep the line count identical so reported numbers are source line numbers.
    source = BLOCK_COMMENT.sub(lambda m: "\n" * m.group(0).count("\n"), source)
    return LINE_COMMENT.sub(" ", source)


def unused_members() -> dict[str, list[tuple[Path, int, str]]]:
    files = _files()
    sources = {path: _code(path) for path in files}

    declared: dict[str, list[tuple[Path, int, str]]] = defaultdict(list)
    for path in files:
        for number, line in enumerate(sources[path].split("\n"), start=1):
            match = DECLARATION.match(line)
            if match:
                declared[match.group(1)].append(
                    (path, number, line.strip()[:80])
                )

    references: dict[str, int] = defaultdict(int)
    for path in files:
        for match in REFERENCE.finditer(sources[path]):
            references[match.group(1)] += 1

    unused: dict[str, list[tuple[Path, int, str]]] = {}
    for name, locations in declared.items():
        if references[name] <= len(locations):
            unused[name] = locations
    return unused


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        return _selftest()

    unused = unused_members()
    print(
        f"Unused private members: {len(unused)} of "
        f"{sum(len(v) for v in _declared_count().values())} declaration(s) "
        f"have no reference outside their own declaration."
    )
    if args.list:
        for name, locations in sorted(unused.items()):
            where = ", ".join(
                f"{p.relative_to(REPO_ROOT).as_posix()}:{n}" for p, n, _ in locations
            )
            print(f"  {name}: {where}")

    if unused:
        print(f"Unused private members: {len(unused)} problem(s)")
        for name, locations in sorted(unused.items()):
            for path, number, text in locations:
                print(
                    f"  - {path.relative_to(REPO_ROOT).as_posix()}:{number}: "
                    f"{name} — {text}"
                )
        return 1
    print("Unused private members: OK")
    return 0


def _declared_count() -> dict[str, list[tuple[Path, int, str]]]:
    declared: dict[str, list[tuple[Path, int, str]]] = defaultdict(list)
    for path in _files():
        for number, line in enumerate(_code(path).split("\n"), start=1):
            match = DECLARATION.match(line)
            if match:
                declared[match.group(1)].append((path, number, line.strip()[:80]))
    return declared


def _selftest() -> int:
    import tempfile

    source = "\n".join(
        [
            "class Sample {",
            "  int _used = 1;",                      # referenced below
            "  int _dead = 2;",                      # never referenced
            "  static const String _tag = 'x';",     # never referenced
            "  void _helper() {}",                   # referenced below
            "  void _orphan() {}",                   # never referenced",
            "  List<int> get items => [_used];",
            "  void run() {",
            "    _helper();",
            "    print(_used + items.length);",
            "    final other = Sample();",
            "    print(other._used);",               # library-wide privacy
            "  }",
            "}",
            "/* a block comment",
            "   spanning lines */",
            "int _topLevelUnused() => 0;",
            "int _topLevelUsed() => 1;",
            "void useIt() => print(_topLevelUsed());",
        ]
    )
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        global LIB, TEST
        saved_lib, saved_test = LIB, TEST
        try:
            LIB = Path(tmp)
            TEST = Path(tmp)
            (Path(tmp) / "sample.dart").write_text(source, encoding="utf-8")
            found = unused_members()
            names = set(found)
            for expected in ("_dead", "_tag", "_orphan", "_topLevelUnused"):
                if expected not in names:
                    failures.append(f"{expected} was not reported as unused")
            for unexpected in ("_used", "_helper", "items", "_topLevelUsed"):
                if unexpected in names:
                    failures.append(f"{unexpected} was wrongly reported as unused")
        finally:
            LIB, TEST = saved_lib, saved_test
    if failures:
        print("selftest FAILED")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("selftest OK (dead private members found, referenced ones spared)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
