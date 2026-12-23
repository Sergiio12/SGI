#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_prefer_final_locals.py — how many locals could be `final` and are not.

Why it exists
-------------
`prefer_final_locals` is listed in `analysis_options.yaml` as "unmeasured, high
count expected". That was true but useless: nobody could say how high. This
script measures it with the information available without a compiler, so the
number in the backlog is a fact and not an adjective.

Method and its limits
---------------------
For every Dart file under `lib/` (generated localization excluded), take the
statements, drop comments, blank string contents and the `final`/`const`/`late`
declarations. A local is counted when

  * it is introduced by `var name = ...` or by `Type name = ...`,
  * the name is never the target of an assignment anywhere else in the file
    (`name =`, `name +=`, `name ??=`, `name++`, `name--`, `for (name in ...)`).

Limits, stated so nobody trusts the number more than it deserves:

  * No type inference. A `var x = someFuture` whose type is not obvious is still
    a local; the rule only cares about reassignment, not about the type.
  * No scope analysis. A name that appears in two unrelated methods is treated
    as one name, so the count is conservative: a reassignment in a *different*
    method hides a candidate that the real lint would report. The measured
    number is therefore a **lower bound**.
  * Closures that capture and mutate a variable are seen, because the
    assignment text is still in the file.

Because the real lint has full type information, this number will always be
lower than what `flutter analyze` reports. That is fine: it is a floor and a
ratchet, not a claim.

Usage:
    python3 scripts/checks/check_prefer_final_locals.py
    python3 scripts/checks/check_prefer_final_locals.py --list
    python3 scripts/checks/check_prefer_final_locals.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LIB = REPO_ROOT / "lib"

GENERATED_PARTS = ("l10n",)

# Ratchet. Measured and fixed on 2026-10-17: 0 candidates (there were 7, all
# converted and each one verified by reading the code around it). The budget is
# deliberately not zero: the method is a lower bound and can over-report on
# exotic code, and a false positive must not block CI on correct code.
MAX_TOTAL = 20

# A local introduction needs either the `var` keyword or an explicit type before
# the name. Without that requirement a plain assignment (`moved = 3;`) would be
# read as a declaration and would then be excluded from its own reassignment
# scan, hiding every reassigned variable.
LOCAL = re.compile(
    r"^\s*(?:var\s+([a-z_]\w*)|[A-Za-z_][\w<>,.\?]*\s+([a-z_]\w*))"
    r"\s*(?::[^=]+)?=(?!=)\s*\S"
)
# One pass per line: any `name <assign-op>` or `for (name in ...)` marks `name`
# as reassigned. Built from the candidate names of the file.
# Every Dart assignment operator, not just the common ones. The first version of
# this script listed only `= += -= *= /= %= ??= ++ --` and therefore reported
# `var diff = 0;` in lib/core/provenance.dart and `var difference = 0;` in
# lib/services/security/pin_credential_hasher.dart as "could be final" when both
# are reassigned with `|=`. Those are the constant-time comparison and the
# authorship fingerprint: turning them into `final` would not have compiled.
ASSIGN = re.compile(
    r"(?<![\w.])([a-z_]\w*)\s*(?:=[^=]|\+=|-=|\*=|/=|%=|\?\?=|&=|\|=|\^=|~/=|<<=|>>=|>>>=|\+\+|--)"
)
FOR_IN = re.compile(r"for\s*\(\s*(?:final\s+|var\s+)?([a-z_]\w*)\s+in\b")
PREFIX_UPDATE = re.compile(r"(?:\+\+|--)\s*([a-z_]\w*)")
# `name =` at the very end of a line, with the value on the next one.
DANGLING_ASSIGN = re.compile(
    r"([a-z_]\w*)\s*(?:=(?!=)|\+=|-=|\*=|/=|%=|\?\?=|&=|\|=|\^=|~/=|<<=|>>=|>>>=)\s*$"
)
# `name` at the end of a line with `= value;` on the next one is still an
# assignment.
TRAILING_NAME = re.compile(r"(?:^|[\s(,:])([a-z_]\w*)$")


INTERPOLATION = re.compile(r"\$\{[^}]*\}")


def _blank_strings(text: str) -> str:
    """Blank string *literals* but keep `${...}` expressions visible.

    The first version replaced whole string literals with `''`, which hid
    `${suffix++}` in lib/utils/error_log_store.dart and `${scheduled++}` in
    lib/services/notification_service.dart: two variables that are reassigned
    inside an interpolation were reported as "could be final".
    """

    def replace(match: re.Match) -> str:
        body = match.group(0)[1:-1]
        expressions = INTERPOLATION.findall(body)
        return "'' " + " ".join(expressions) if expressions else "''"

    text = re.sub(r"'(?:\\.|[^'\\])*'", replace, text)
    return re.sub(r'"(?:\\.|[^"\\])*"', replace, text)
KEYWORDS = {
    "var", "final", "const", "return", "await", "this", "super", "if", "for",
    "while", "switch", "else", "case", "default", "new", "assert", "rethrow",
}


def _significant(path: Path) -> list[tuple[int, str]]:
    """(source line number, stripped text) for every non-comment, non-blank line."""
    out: list[tuple[int, str]] = []
    for number, raw in enumerate(
        path.read_text(encoding="utf-8", errors="ignore").splitlines(), start=1
    ):
        text = raw.strip()
        if not text or text.startswith("//") or text.startswith("*"):
            continue
        out.append((number, text))
    return out


def _is_generated(path: Path) -> bool:
    rel = path.relative_to(LIB)
    return any(part in GENERATED_PARTS for part in rel.parts[:-1])


def candidates() -> dict[Path, list[tuple[int, str]]]:
    found: dict[Path, list[tuple[int, str]]] = {}
    for path in sorted(LIB.rglob("*.dart")):
        if _is_generated(path):
            continue
        significant = _significant(path)

        declared: list[tuple[str, int, str]] = []
        declaration_lines: set[int] = set()
        for number, text in significant:
            # A local introduction ends with `;`. A formal parameter ends with
            # `,` (`bool clearVehiclePlate = false,`) and Dart has no `final`
            # parameters, so those are not candidates.
            if not text.endswith(";"):
                continue
            if text.startswith(("final ", "const ", "late ")):
                continue
            match = LOCAL.match(_blank_strings(text))
            if not match:
                continue
            name = match.group(1) or match.group(2)
            if name in KEYWORDS or name.startswith("_"):
                # `_`-prefixed names are fields (`int _nextId = 0;`), and Dart
                # has no `final` fields that are later reassigned.
                continue
            declared.append((name, number, text[:90]))
            declaration_lines.add(number)

        reassigned: set[str] = set()
        for index, (number, text) in enumerate(significant):
            if number in declaration_lines:
                continue  # a declaration is not evidence of reassignment
            blanked = _blank_strings(text)
            for match in ASSIGN.finditer(blanked):
                reassigned.add(match.group(1))
            for match in FOR_IN.finditer(blanked):
                reassigned.add(match.group(1))
            for match in PREFIX_UPDATE.finditer(blanked):
                reassigned.add(match.group(1))
            for match in DANGLING_ASSIGN.finditer(blanked):
                reassigned.add(match.group(1))
            if index + 1 < len(significant):
                nxt = significant[index + 1][1]
                tail = TRAILING_NAME.search(blanked)
                if tail and nxt.lstrip().startswith("="):
                    reassigned.add(tail.group(1))
                if tail and nxt.rstrip().endswith(("=", "+=", "-=", "*=", "/=")):
                    reassigned.add(tail.group(1))

        for name, number, text in declared:
            if name not in reassigned:
                found.setdefault(path, []).append((number, text))
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        return _selftest()

    found = candidates()
    total = sum(len(v) for v in found.values())
    print(
        f"Locals that could be final: {total} in {len(found)} file(s) "
        f"(lower bound; no type inference, no scope analysis)."
    )
    if args.list:
        for path, items in sorted(found.items(), key=lambda kv: (-len(kv[1]), str(kv[0]))):
            print(f"  {len(items):4d}  {path.relative_to(REPO_ROOT).as_posix()}")

    if total > MAX_TOTAL:
        print(
            f"Locals that could be final: 1 problem(s)\n"
            f"  - {total} candidates > MAX_TOTAL {MAX_TOTAL}"
        )
        return 1
    print(f"Locals that could be final: OK ({total} of {MAX_TOTAL})")
    return 0


def _selftest() -> int:
    import tempfile

    source = "\n".join(
        [
            "void f() {",
            "  var kept = 1;",                 # candidate
            "  var moved = 2;",                # candidate
            "  moved = 3;",                    # reassigned -> not a candidate
            "  var typed = 'x';",              # candidate (typed form)
            "  typed = 'y';",                  # reassigned -> not a candidate
            "  var bumped = 0;",               # candidate
            "  bumped++;",                     # reassigned -> not a candidate
            "  var merged;",                   # candidate
            "  merged ??= 4;",                 # reassigned -> not a candidate
            "  var looped = 0;",               # candidate
            "  for (looped in [1, 2]) {}",    # reassigned -> not a candidate
            "  final already = 5;",            # already final
            "  var captured = 6;",             # candidate
            "  void inner() { captured = 7; }",  # reassigned in a closure
            "}",
        ]
    )
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        global LIB
        saved = LIB
        try:
            LIB = Path(tmp)
            (Path(tmp) / "sample.dart").write_text(source, encoding="utf-8")
            found = candidates()
            names = [text.split("=")[0].strip().split()[-1] for _, items in found.items() for _, text in items]
            if names != ["kept"]:
                failures.append(f"unexpected candidate set: {names}")
        finally:
            LIB = saved
    if failures:
        print("selftest FAILED")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("selftest OK (reassigned, looped and already-final locals excluded)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
