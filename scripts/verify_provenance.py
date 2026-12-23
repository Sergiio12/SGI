#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
verify_provenance.py — Verifies SGI authorship fingerprint offline.

Usage:
  python3 scripts/verify_provenance.py --commit HEAD --license LICENSE
  python3 scripts/verify_provenance.py --commit a1b2c3d --version 2.1.15 --fingerprint <expected>

No network, no secrets. Recomputes the same SHA-256 as lib/core/provenance.dart.
"""
import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]

AUTHOR = "Sergio Asensio Rodriguez"
REPOSITORY = "https://github.com/Sergiio12/SGI"
LICENSE_ID = "PolyForm-Noncommercial-1.0.0"

def resolve_commit(value: str) -> str:
    if value == "HEAD":
        try:
            return subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=REPO_ROOT, text=True
            ).strip()
        except Exception:
            return "dev"
    return value

def compute_fingerprint(commit: str, version: str) -> str:
    payload = json.dumps(
        {
            "author": AUTHOR,
            "repository": REPOSITORY,
            "license": LICENSE_ID,
            "commit": commit,
            "version": version,
        },
        # Must match Dart's jsonEncode ordering: insertion order as above.
        sort_keys=False,
        separators=(",", ":"),
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()

def main() -> int:
    p = argparse.ArgumentParser(description="Verify SGI provenance fingerprint")
    p.add_argument("--commit", default="HEAD", help="git SHA or HEAD")
    p.add_argument("--version", default=None, help="pubspec version (e.g. 2.1.15)")
    p.add_argument("--license", default=str(REPO_ROOT / "LICENSE"), help="path to LICENSE to check SPDX line")
    p.add_argument("--fingerprint", default=None, help="expected fingerprint to verify against")
    p.add_argument("--short", action="store_true", help="print 16-char short fingerprint")
    args = p.parse_args()

    commit = resolve_commit(args.commit)

    version = args.version
    if version is None:
        # Try pubspec.yaml
        try:
            text = (REPO_ROOT / "pubspec.yaml").read_text(encoding="utf-8")
            for line in text.splitlines():
                if line.strip().startswith("version:"):
                    version = line.split("version:", 1)[1].strip().strip("'\"")
                    break
        except Exception:
            pass
        version = version or "dev"

    fp = compute_fingerprint(commit, version)
    short = fp[:16]

    # Optional LICENSE sanity check
    lic_path = Path(args.license)
    if lic_path.exists():
        lic_text = lic_path.read_text(encoding="utf-8", errors="ignore")
        if "PolyForm-Noncommercial-1.0.0" not in lic_text:
            print(f"WARNING: LICENSE does not contain 'PolyForm-Noncommercial-1.0.0' ({lic_path})", file=sys.stderr)
        if "Sergio Asensio Rodriguez" not in lic_text:
            print("WARNING: LICENSE missing expected copyright holder", file=sys.stderr)

    if args.fingerprint:
        expected = args.fingerprint.strip().lower()
        ok = fp == expected or short == expected
        print(f"computed: {fp}")
        print(f"short:    {short}")
        print(f"commit:   {commit}")
        print(f"version:  {version}")
        print("MATCH" if ok else "MISMATCH")
        return 0 if ok else 2

    if args.short:
        print(short)
    else:
        print(f"fingerprint: {fp}")
        print(f"short:       {short}")
        print(f"commit:      {commit}")
        print(f"version:     {version}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
