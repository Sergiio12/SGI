# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Check that every settings key SGI writes is also read back.

The settings document is a plain JSON map in settings.json; restore copies it
wholesale. A key that SettingsProvider writes
but never reads loses its value at restore without any error. This checker
collects the literal write surface (``_pendingWrites['key']`` and
``_settings.set*('key', ...)``) and the literal read surface
(``_settings.get*('key')``) across ``lib/``, resolves simple identifier keys
(``_pendingWrites[CONST_NAME]`` where ``NAME = 'key'`` is assigned anywhere in
``lib/``), and fails on writes that are never read. Dynamic map access such as
``_pendingWrites[entry.key]`` is iteration over known keys and is ignored.
"""
from __future__ import annotations

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LIB = os.path.join(ROOT, "lib")

WRITE_CALL = re.compile(
    r"_pendingWrites\[(?:'(?P<pl>[^']+)'|(?P<pi>[A-Za-z_][A-Za-z0-9_]*))\]"
    r"|\b(?:_settings|settings)\s*\.set(?:String|Bool|Int|Double|StringList)\(\s*'(?P<sc>[^']+)'"
)
REMOVE_CALL = re.compile(
    r"\b(?:_settings|settings)\s*\.remove(?:All)?\((?P<r>[^)]*)\)"
)
READ_CALL = re.compile(
    r"\b(?:_settings|settings)\s*\.get(?:String|Bool|Int|Double|StringList)\(\s*"
    r"(?:'(?P<k>[^']+)'|(?P<vi>[A-Za-z_][A-Za-z0-9_.]*))\s*[,)]"
)
CONST_DEF = re.compile(r"\b(?P<name>[A-Za-z_][A-Za-z0-9_]*)\s*=\s*'(?P<lit>[^']+)'")

# Keys with measured, documented reasons to exist on the write side without a
# same-file reader. Keep empty; add with justification if a future writer is
# consumed by native code, a legacy migration or the restore path itself.
ALLOWED_WRITES_WITHOUT_READS: dict[str, str] = {}

DYNAMIC_ONLY = {"entry.key"}  # iteration over already-known keys


def iter_dart_files():
    for base, _dirs, files in os.walk(LIB):
        for fn in files:
            if fn.endswith(".dart"):
                yield os.path.join(base, fn)


def collect():
    writes: dict[str, list[str]] = {}
    reads: dict[str, list[str]] = {}
    const_lits: dict[str, str] = {}
    sources: dict[str, str] = {}
    for path in iter_dart_files():
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        src = open(path, encoding="utf-8", errors="replace").read()
        sources[rel] = src
        for m in CONST_DEF.finditer(src):
            name, lit = m.group("name"), m.group("lit")
            # Keys only: plausible snake_case literals, not prose strings.
            if re.fullmatch(r"[a-z][a-z0-9_]{3,60}", lit) and "_" in lit:
                const_lits.setdefault(name, lit)
        for m in WRITE_CALL.finditer(src):
            lit = m.group("pl") or m.group("sc")
            if lit:
                writes.setdefault(lit, []).append(rel)
            elif m.group("pi"):
                target = m.group("pi")
                if target in DYNAMIC_ONLY:
                    continue
                resolved = const_lits.get(target)
                if resolved:
                    writes.setdefault(resolved, []).append(rel + f" (via {target})")
        for m in READ_CALL.finditer(src):
            key = m.group("k")
            if not key and m.group("vi"):
                tail = m.group("vi").rsplit(".", 1)[-1]
                key = const_lits.get(tail)
            if key:
                reads.setdefault(key, []).append(rel)
        for m in REMOVE_CALL.finditer(src):
            inner = m.group("r")
            for lit in re.findall(r"'([^']+)'", inner):
                reads.setdefault(lit, []).append(rel)
    return writes, reads, sources


def scan(root: str) -> list[str]:
    global ROOT, LIB
    ROOT, LIB = root, os.path.join(root, "lib")
    writes, reads, _sources = collect()
    findings = []
    for key, places in sorted(writes.items()):
        if key in reads:
            continue
        if key in ALLOWED_WRITES_WITHOUT_READS:
            continue
        findings.append(
            "written but never read: '%s' at %s -> restore silently drops it"
            % (key, ", ".join(sorted(set(places))))
        )
    return findings


def selftest() -> bool:
    import tempfile

    ok = True
    with tempfile.TemporaryDirectory() as tmp:
        lib = os.path.join(tmp, "lib")
        os.makedirs(lib)
        with open(os.path.join(lib, "provider.dart"), "w", encoding="utf-8") as f:
            f.write(
                "const lastSeenBuildKey = 'changelog_last_seen_build';\n"
                "class FakeSettings {\n"
                "  String? getString(String k) => null;\n"
                "}\n"
                "final _pendingWrites = <String, dynamic>{};\n"
                "final _settings = FakeSettings();\n"
                "static const String notifSeenKey =\n"
                "    'official_notifications_last_seen_build';\n"
                "void f() {\n"
                "  _pendingWrites['symmetric_key'] = 1;\n"
                "  use(_settings.getString('symmetric_key'));\n"
                "  _pendingWrites[lastSeenBuildKey] = 'x';\n"
                "  use(_settings.getString('changelog_last_seen_build'));\n"
                "  _settings.setString('written_via_set', 'v');\n"
                "  use(_settings.getString('written_via_set'));\n"
                "  _pendingWrites[notifSeenKey] = 3;\n"
                "  use(_settings.getInt(notifSeenKey));\n"
                "  _pendingWrites['orphan_key'] = 2;\n"
                "}\n"
            )
        got = scan(tmp)
        want_orphan = any("'orphan_key'" in line for line in got)
        quiet = all(
            "orphan" not in line
            for line in got
            if "symmetric" in line or "changelog" in line or "written_via_set" in line
        )
        if not want_orphan:
            print("SELFTEST FAIL: orphan_key not reported")
            print("\n".join(got))
            ok = False
        if not quiet:
            print("SELFTEST FAIL: resolved/known keys were reported")
            print("\n".join(got))
            ok = False
        if len(got) != 1:
            print("SELFTEST FAIL: expected exactly 1 finding, got %d" % len(got))
            print("\n".join(got))
            ok = False
    if ok:
        print("selftest OK: symmetric and resolved keys are accepted, orphans fail")
    return ok


def main() -> int:
    if "--selftest" in sys.argv:
        return 0 if selftest() else 1
    if not os.path.isdir(LIB):
        print("check_settings_export: lib/ not found under %s" % ROOT)
        return 2
    findings = scan(ROOT)
    for line in findings:
        print("settings asymmetry: " + line)
    if findings:
        print(
            "check_settings_export FAILED: %d write-side key(s) with no reader"
            % len(findings)
        )
        return 1
    writes, reads, _ = collect()
    print(
        "check_settings_export OK: %d written keys, all have readers (%d read keys)"
        % (len(writes), len(reads))
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
