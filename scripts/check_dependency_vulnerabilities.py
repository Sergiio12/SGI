#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Query OSV for known vulnerabilities in pubspec.lock."""

from __future__ import annotations

import argparse
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OSV_BATCH_URL = "https://api.osv.dev/v1/querybatch"
BATCH_SIZE = 500


def parse_pubspec_lock(text: str) -> list[tuple[str, str, str]]:
    out: list[tuple[str, str, str]] = []
    in_packages = False
    current: str | None = None
    version = ""
    source = ""
    def flush() -> None:
        nonlocal current, version, source
        if current and version and source == "hosted":
            out.append(("Pub", current, version))
        current = None
        version = ""
        source = ""
    for raw in text.splitlines():
        if raw and not raw[0].isspace():
            flush()
            in_packages = raw.strip() == "packages:"
            continue
        if not in_packages:
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        stripped = raw.strip()
        if indent == 2 and stripped.endswith(":"):
            flush()
            current = stripped[:-1]
        elif indent >= 4 and current:
            if stripped.startswith("version:"):
                version = stripped.split(":", 1)[1].strip().strip('"')
            elif stripped.startswith("source:"):
                source = stripped.split(":", 1)[1].strip()
    flush()
    return out


def parse_package_lock(text: str) -> list[tuple[str, str, str]]:
    data = json.loads(text)
    packages = data.get("packages")
    if not isinstance(packages, dict):
        return []
    seen: set[tuple[str, str, str]] = set()
    for path, meta in packages.items():
        if not path or not isinstance(meta, dict):
            continue
        version = meta.get("version")
        name = meta.get("name")
        if not isinstance(name, str) or not name:
            marker = "node_modules/"
            if marker not in path:
                continue
            name = path.rsplit(marker, 1)[1]
        if not isinstance(version, str) or not version:
            continue
        seen.add(("npm", name, version))
    return sorted(seen)


def self_test() -> int:
    pub = 'packages:\n  http:\n    dependency: "direct main"\n    source: hosted\n    version: "1.6.0"\n'
    assert parse_pubspec_lock(pub) == [("Pub", "http", "1.6.0")]
    npm = json.dumps(
        {
            "lockfileVersion": 3,
            "packages": {
                "": {"name": "checks", "dependencies": {"left-pad": "^1.0.0"}},
                "node_modules/left-pad": {"version": "1.3.0"},
                "node_modules/a/node_modules/@scope/pkg": {"version": "2.0.0"},
            },
        }
    )
    assert parse_package_lock(npm) == [
        ("npm", "@scope/pkg", "2.0.0"),
        ("npm", "left-pad", "1.3.0"),
    ]
    print("dependency vulnerability check self-test passed")
    return 0


def query_osv(packages: list[tuple[str, str, str]]) -> dict[tuple[str, str, str], list[dict]]:
    found: dict[tuple[str, str, str], list[dict]] = {}
    for start in range(0, len(packages), BATCH_SIZE):
        batch = packages[start:start + BATCH_SIZE]
        body = {
            "queries": [
                {"version": version, "package": {"name": name, "ecosystem": ecosystem}}
                for ecosystem, name, version in batch
            ]
        }
        request = urllib.request.Request(
            OSV_BATCH_URL,
            data=json.dumps(body).encode("utf-8"),
            headers={"Content-Type": "application/json", "User-Agent": "SGI-dependency-check"},
            method="POST",
        )
        with urllib.request.urlopen(request, timeout=90) as response:
            payload = json.load(response)
        results = payload.get("results", [])
        if len(results) != len(batch):
            raise RuntimeError("OSV returned an unexpected number of results")
        for key, result in zip(batch, results):
            vulns = result.get("vulns") or []
            if vulns:
                found[key] = vulns
    return found


def load_baseline(path: Path) -> set[str]:
    if not path.exists():
        raise FileNotFoundError(f"Baseline file not found: {path}")
    out: set[str] = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.split("#", 1)[0].strip()
        if stripped:
            out.add(stripped)
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--baseline", type=Path, default=None)
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    packages: list[tuple[str, str, str]] = []
    pubspec_lock = ROOT / "pubspec.lock"
    if pubspec_lock.exists():
        packages.extend(parse_pubspec_lock(pubspec_lock.read_text(encoding="utf-8")))
    npm_lock = ROOT / "scripts" / "checks" / "package-lock.json"
    if npm_lock.exists():
        packages.extend(parse_package_lock(npm_lock.read_text(encoding="utf-8")))
    if not packages:
        print("No lockfiles found to check.")
        return 1
    try:
        found = query_osv(packages)
    except (urllib.error.URLError, TimeoutError, RuntimeError, json.JSONDecodeError) as error:
        print(f"OSV vulnerability query failed: {error}")
        return 2
    baseline = load_baseline(args.baseline) if args.baseline else set()
    new_findings: list[str] = []
    known_count = 0
    for (ecosystem, name, version), vulns in sorted(found.items()):
        for vuln in vulns:
            vuln_id = vuln.get("id", "?")
            line = f"{ecosystem}:{name}:{vuln_id}"
            if line in baseline:
                known_count += 1
            else:
                new_findings.append(
                    f"{ecosystem}:{name}@{version}: {vuln_id} ({vuln.get('summary', '')})"
                )
    if known_count:
        print(
            f"Acknowledged {known_count} advisory match(es) from the baseline; "
            "review scripts/checks/known_dependency_advisories.txt."
        )
    if new_findings:
        print(f"New dependency vulnerabilities found: {len(new_findings)}")
        for line in new_findings:
            print(f"- {line}")
        return 1
    print(f"OSV check passed for {len(packages)} locked package(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
