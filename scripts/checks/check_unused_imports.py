#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_unused_imports.py — an import nobody reads is dead weight and a warning.

Why it exists
-------------
`unused_import` is an *analyzer warning*, and `flutter analyze` fails on
warnings, so a single forgotten import is enough to turn CI red. It is also the
kind of thing a reviewer notices immediately on a public repository: it says the
file was copied from somewhere else and never cleaned up.

There is no Dart analyzer in this environment, so this script approximates it
from the text. It is deliberately conservative: it only reports an import when
it can prove nothing from that library is referenced, and it stays silent in
every case where it cannot tell.

What it can decide
------------------
* **Prefixed imports** (`import '...' as foo;`): used if `foo.` appears
  anywhere outside the import lines. Exact.
* **Relative imports and `package:second_brain/...` imports**: the imported
  file is parsed for its public top-level names (classes, enums, mixins,
  extensions by name, typedefs, functions and top-level `const`/`final`/`var`).
  The import is reported only if none of those names appears in the rest of the
  file.

Where it stays silent, on purpose
---------------------------------
* `dart:` imports and third-party packages: their exports cannot be resolved
  without a `pub-cache`.
* Libraries that declare an `extension`: extension members are used as
  `context.foo()` without ever naming the extension, so the name test would
  report every one of them.

Because of that, the output is a subset of what `flutter analyze` would say.
It found 3 real ones on 2026-10-17; the rest need the real analyzer.

Usage:
    python3 scripts/checks/check_unused_imports.py
    python3 scripts/checks/check_unused_imports.py --list
    python3 scripts/checks/check_unused_imports.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LIB = REPO_ROOT / "lib"
TEST = REPO_ROOT / "test"

GENERATED_PARTS = ("l10n",)
PROJECT_PREFIX = "package:second_brain/"

IMPORT = re.compile(r"^\s*import\s+'([^']+)'(?:\s+as\s+(\w+))?", re.M)
IMPORT_LINE = re.compile(r"^\s*import\s+'[^']+'.*$", re.M)
COMMENT = re.compile(r"//[^\n]*")
EXTENSION = re.compile(r"^extension\s+\w+\s+on\s", re.M)

CLASSISH = re.compile(
    r"^(?:abstract\s+|sealed\s+|final\s+|base\s+|interface\s+|mixin\s+|enum\s+"
    r"|class\s+|typedef\s+)*([A-Za-z_]\w*)[<\w,\s>\.\?]*\s*[\{\(]",
    re.M,
)
FUNC = re.compile(
    r"^(?:[A-Za-z_][\w<>,\.\?\[\]]*\s+)+([A-Za-z_]\w*)\s*(?:<[^>\n]*>)?\s*\(",
    re.M,
)
VAR = re.compile(
    # Generic arguments may contain spaces after commas: `Map<String, String>`.
    r"^(?:const|final|var|late)\s+(?:[\w<>.,?\[\]]+(?:\s+[\w<>.,?\[\]]+)*\s+)?([A-Za-z_]\w*)\s*=",
    re.M,
)
# A top-level getter is a public name too: `bool get shimmer => ...` is read
# without any call syntax, so the FUNC pattern above cannot see it.
GETTER = re.compile(
    r"^(?:[A-Za-z_][\w<>,\.\?\[\]]*\s+)+get\s+([A-Za-z_]\w*)\s*=>", re.M
)
# A library can re-export names of another one (`export 'x.dart' show Name;`).
# Those names are part of its public surface too.
EXPORT = re.compile(r"^\s*export\s+'[^']+'\s+show\s+([^;]+);", re.M)

KEYWORDS = {
    "if", "for", "while", "switch", "try", "catch", "do", "else", "return",
    "class", "enum", "mixin", "extension", "with", "library", "import",
    "export", "part", "main", "get", "set", "new", "await", "async", "static",
    "final", "const", "void", "late", "required", "covariant", "external",
    "factory", "operator", "this", "super", "true", "false", "null",
}


def _files() -> list[Path]:
    found = {p.resolve() for p in LIB.rglob("*.dart")}
    found |= {p.resolve() for p in TEST.rglob("*.dart")}
    return [
        p for p in sorted(found) if not any(part in GENERATED_PARTS for part in p.parts)
    ]


def _public_names(path: Path) -> set[str] | None:
    """Public top-level names of a project file, or None when undecidable."""
    if not path.exists():
        return None
    source = path.read_text(encoding="utf-8", errors="ignore")
    if EXTENSION.search(source):
        return None  # extension members are used without naming the extension
    source = re.sub(r"/\*.*?\*/", " ", source, flags=re.S)
    source = COMMENT.sub(" ", source)
    names: set[str] = set()
    for pattern in (CLASSISH, FUNC, VAR, GETTER):
        for match in pattern.finditer(source):
            name = match.group(1)
            if not name.startswith("_") and name not in KEYWORDS:
                names.add(name)
    for match in EXPORT.finditer(source):
        for name in match.group(1).split(","):
            name = name.strip().split(" as ")[0].strip()
            if name and not name.startswith("_"):
                names.add(name)
    return names


def _resolve(path: Path, target: str) -> Path | None:
    """Where an import points, or None when this script cannot decide.

    `dart:` and third-party `package:` imports need a pub-cache to resolve, so
    they are left alone. Everything else is a project file.
    """
    if target.startswith("dart:"):
        return None
    if target.startswith("package:"):
        if target.startswith(PROJECT_PREFIX):
            return LIB / target[len(PROJECT_PREFIX):]
        return None
    return (path.parent / target).resolve()


def unused_imports() -> list[tuple[Path, int, str]]:
    findings: list[tuple[Path, int, str]] = []
    for path in _files():
        source = path.read_text(encoding="utf-8", errors="ignore")
        body = COMMENT.sub(" ", IMPORT_LINE.sub("", source))
        for match in IMPORT.finditer(source):
            target, prefix = match.group(1), match.group(2)
            line = source[: match.start()].count("\n") + 1
            if prefix:
                if not re.search(r"\b" + re.escape(prefix) + r"\s*\.", body):
                    findings.append((path, line, f"'{target}' as {prefix}"))
                continue
            resolved = _resolve(path, target)
            if resolved is None:
                continue  # dart: or third-party: undecidable here
            names = _public_names(resolved)
            if not names:
                continue
            if not any(re.search(r"\b" + re.escape(n) + r"\b", body) for n in names):
                findings.append((path, line, f"'{target}'"))
    return findings


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        return _selftest()

    findings = unused_imports()
    print(
        f"Unused imports: {len(findings)} provably unused "
        f"(dart:, third-party packages and extension libraries excluded)."
    )
    if args.list:
        for path, line, target in findings:
            print(f"  {path.relative_to(REPO_ROOT).as_posix()}:{line}: {target}")

    if findings:
        print(f"Unused imports: {len(findings)} problem(s)")
        for path, line, target in findings:
            print(
                f"  - {path.relative_to(REPO_ROOT).as_posix()}:{line}: {target}"
            )
        return 1
    print("Unused imports: OK")
    return 0


def _selftest() -> int:
    import tempfile

    # `dead.dart` exports a name nobody mentions; `live.dart` exports one that is.
    dead = "class NeverMentioned {}\n"
    live = "class Used {}\nconst topLevelValue = 1;\nint helper(int x) => x;\n"
    consumer = "\n".join(
        [
            "import 'dead.dart';",
            "import 'ext.dart';",
            "import 'live.dart';",
            "import 'other.dart' as other;",
            "",
            "void main() {",
            "  final u = Used();",
            "  print(topLevelValue + helper(1));",
            "  print('extension members are used without naming them'.length);",
            "  print(other.Other());",
            "}",
        ]
    )
    extension_library = "\n".join(["extension Ext on String {", "  int get len => length;", "}"])
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        (base / "dead.dart").write_text(dead, encoding="utf-8")
        (base / "live.dart").write_text(live, encoding="utf-8")
        (base / "ext.dart").write_text(extension_library, encoding="utf-8")
        (base / "other.dart").write_text("class Other {}\n", encoding="utf-8")
        (base / "consumer.dart").write_text(consumer, encoding="utf-8")
        global LIB, TEST
        saved_lib, saved_test = LIB, TEST
        try:
            LIB = base
            TEST = base
            found = unused_imports()
            targets = [t for _, _, t in found]
            if "'dead.dart'" not in targets:
                failures.append("a library with no referenced name was not reported")
            if "'ext.dart'" in targets:
                failures.append("an extension library was reported (undecidable)")
            if "'other.dart' as other" in targets:
                failures.append("a used prefixed import was reported")
            if len(found) != 1:
                failures.append(f"expected exactly 1 finding, got {len(found)}: {targets}")
        finally:
            LIB, TEST = saved_lib, saved_test
    if failures:
        print("selftest FAILED")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("selftest OK (unreferenced library reported, extension/prefix cases spared)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
