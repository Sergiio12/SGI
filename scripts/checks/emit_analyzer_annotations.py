#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Turn Flutter's machine analyzer output into GitHub Actions annotations."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def _escape(value: object) -> str:
    return str(value).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: emit_analyzer_annotations.py ANALYZE_LOG", file=sys.stderr)
        return 2

    path = Path(sys.argv[1])
    issues = 0
    for raw_line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            payload = json.loads(raw_line)
        except json.JSONDecodeError:
            continue
        if payload.get("type") != "issue":
            continue

        location = payload.get("location") or {}
        start = location.get("start") or (location.get("range") or {}).get("start") or {}
        file_path = location.get("file") or ""
        line = start.get("line")
        column = start.get("column")
        message = payload.get("problemMessage") or payload.get("message") or "Analyzer issue"
        level = "warning" if payload.get("severity") == "INFO" else "error"
        attributes = [f"file={_escape(file_path)}"]
        if isinstance(line, int):
            attributes.append(f"line={line}")
        if isinstance(column, int):
            attributes.append(f"col={column}")
        print(f"::{level} {','.join(attributes)}::{_escape(message)}")
        issues += 1

    print(f"Flutter analyzer reported {issues} issue annotation(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
