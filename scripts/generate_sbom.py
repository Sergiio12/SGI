#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
generate_sbom.py — emits a CycloneDX 1.5 SBOM for SGI.

Why this exists
---------------
For a public source-available project, an SBOM is the standard, machine-readable
answer to "what is actually inside this build?". It complements (and is far
stronger than) any hidden watermark: it is signed/attested by CI, it is public,
and it lets anyone reproduce and audit the dependency set.

The document lists the direct dependencies declared in `pubspec.yaml`. It is
deliberately conservative: it does NOT claim to resolve the transitive tree
(that needs `flutter pub get` / a full resolution), and it says so in
`metadata.component.properties` so nobody mistakes it for a complete graph.

Usage:
    python3 scripts/generate_sbom.py                       # writes build/sbom.json
    python3 scripts/generate_sbom.py --output out.json
    python3 scripts/generate_sbom.py --include-pubspec-lock

Exit code 0 on success.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]

AUTHOR = "Sergio Asensio Rodriguez"
LICENSE_ID = "PolyForm-Noncommercial-1.0.0"
COMPONENT_TYPE_APPLICATION = "application"
COMPONENT_TYPE_LIBRARY = "library"

# Rough license inference for the well-known packages SGI uses. Only direct
# dependencies are listed; each package keeps its own upstream license.
KNOWN_LICENSES = {
    "provider": "MIT",
    "uuid": "MIT",
    "intl": "BSD-3-Clause",
    "path": "BSD-3-Clause",
    "path_provider": "BSD-3-Clause",
    "file_picker": "MIT",
    "flutter_animate": "BSD-3-Clause",
    "flutter_slidable": "MIT",
    "flutter_local_notifications": "BSD-3-Clause",
    "timezone": "BSD-2-Clause",
    "flutter_timezone": "Apache-2.0",
    "fl_chart": "MIT",
    "flutter_quill": "MIT",
    "local_auth": "BSD-3-Clause",
    "cryptography": "Apache-2.0",
    "flutter_secure_storage": "BSD-3-Clause",
    "package_info_plus": "BSD-3-Clause",
    "url_launcher": "BSD-3-Clause",
    "share_plus": "BSD-3-Clause",
    "geolocator": "MIT",
    "http": "BSD-3-Clause",
    "flutter_map": "BSD-3-Clause",
    "latlong2": "Apache-2.0",
    "cached_network_image": "MIT",
    "image_picker": "BSD-3-Clause",
    "pdf": "Apache-2.0",
    "excel": "MIT",
    "archive": "MIT",
    "flutter": "BSD-3-Clause",
    "flutter_localizations": "BSD-3-Clause",
}


def git_commit() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=REPO_ROOT, text=True
        ).strip()
    except Exception:
        return os.environ.get("GITHUB_SHA", "unknown")


def read_pubspec() -> dict:
    text = (REPO_ROOT / "pubspec.yaml").read_text(encoding="utf-8", errors="ignore")
    data: dict = {"name": "second_brain", "version": "0.0.0", "dependencies": {}}
    section = None
    for raw in text.splitlines():
        line = raw.rstrip()
        if not line or line.lstrip().startswith("#"):
            continue
        if not line.startswith(" "):
            key, _, value = line.partition(":")
            key = key.strip()
            value = value.strip()
            section = key
            if key in ("name", "version") and value:
                data[key] = value.strip("'\"")
            continue
        if section == "dependencies":
            stripped = line.strip()
            if stripped.startswith("sdk:"):
                continue
            name, _, value = stripped.partition(":")
            value = value.strip()
            if value and not value.startswith("{"):
                data["dependencies"][name.strip()] = value.strip("'\"")
    return data


def component_for(name: str, version: str) -> dict:
    purl = f"pkg:pub/{name}@{version}" if version else f"pkg:pub/{name}"
    return {
        "type": COMPONENT_TYPE_LIBRARY,
        "bom-ref": purl,
        "name": name,
        "version": version or "unspecified",
        "purl": purl,
        "licenses": [{"license": {"id": KNOWN_LICENSES.get(name, "NOASSERTION")}}],
        "properties": [{"name": "cdi:source", "value": "pubspec.yaml (direct dependency)"}],
    }


def read_locked_versions(path: Path) -> dict:
    """pubspec.lock is YAML, but its shape is fixed and flat: package names sit
    at two spaces under `packages:`, and each package's `version:` sits at four
    spaces directly under that name. A tiny parser avoids a PyYAML dependency
    for CI."""
    versions: dict = {}
    current = None
    in_packages = False
    for raw in path.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = raw.rstrip()
        if not line or line.lstrip().startswith("#"):
            continue
        indent = len(line) - len(line.lstrip(" "))
        text = line.strip()
        if indent == 0:
            in_packages = text == "packages:"
            continue
        if not in_packages:
            continue
        if indent == 2 and text.endswith(":"):
            current = text[:-1]
        elif current is not None and indent == 4 and text.startswith("version:"):
            value = text.split(":", 1)[1].strip().strip("'\"")
            if value:
                versions[current] = value
    return versions


def build_sbom(include_lock: bool) -> dict:
    pubspec = read_pubspec()
    commit = git_commit()
    version = pubspec["version"]
    serial = hashlib.sha256(f"{commit}:{version}:{datetime.now(timezone.utc).isoformat()}".encode()).hexdigest()

    components = [component_for(n, v) for n, v in sorted(pubspec["dependencies"].items())]

    if include_lock:
        lock = REPO_ROOT / "pubspec.lock"
        if lock.exists():
            try:
                packages = read_locked_versions(lock)
                by_name = {c["name"]: c for c in components}
                for name, locked in sorted(packages.items()):
                    direct = by_name.get(name)
                    if direct is not None:
                        # The pubspec constraint (e.g. '^6.1.1') is not a valid
                        # purl version; the lock file holds the resolved one.
                        if locked:
                            purl = f"pkg:pub/{name}@{locked}"
                            direct["bom-ref"] = purl
                            direct["version"] = locked
                            direct["purl"] = purl
                        continue
                    components.append(component_for(name, locked))
            except Exception as exc:  # noqa: BLE001 - SBOM must still be emitted
                print(f"WARNING: could not parse pubspec.lock ({exc})", file=sys.stderr)

    return {
        "bomFormat": "CycloneDX",
        "specVersion": "1.5",
        "serialNumber": f"urn:uuid:{serial[:8]}-{serial[8:12]}-{serial[12:16]}-{serial[16:20]}-{serial[20:32]}",
        "version": 1,
        "metadata": {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "tools": [
                {
                    "vendor": "SGI",
                    "name": "scripts/generate_sbom.py",
                    "version": "1.0.0",
                }
            ],
            "authors": [{"name": AUTHOR}],
            "component": {
                "type": COMPONENT_TYPE_APPLICATION,
                "bom-ref": "pkg:generic/sgi@%s" % version,
                "name": "SGI",
                "version": version,
                "licenses": [{"license": {"id": LICENSE_ID}}],
                "properties": [
                    {"name": "sgi:author", "value": AUTHOR},
                    {"name": "sgi:repository", "value": "https://github.com/Sergiio12/SGI"},
                    {"name": "sgi:license", "value": LICENSE_ID},
                    {"name": "sgi:source-commit", "value": commit},
                    {"name": "sgi:transitive-tree", "value": "not resolved; direct dependencies only"},
                ],
            },
        },
        "components": components,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate a CycloneDX SBOM for SGI")
    ap.add_argument("--output", default="build/sbom.json", help="output path")
    ap.add_argument("--include-pubspec-lock", action="store_true", help="also list locked transitive versions")
    args = ap.parse_args()

    sbom = build_sbom(args.include_pubspec_lock)
    out = Path(args.output)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(sbom, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"SBOM written to {out} ({len(sbom['components'])} components)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
