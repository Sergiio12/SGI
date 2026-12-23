#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Scan the working tree, or opt-in scan of Git-reachable file history."""

from __future__ import annotations

import argparse
import hashlib
import re
import subprocess
import sys
from pathlib import Path

PATTERNS = (
    ("Google API key", re.compile(rb"AIza[0-9A-Za-z_-]{20,}")),
    ("Google OAuth client secret", re.compile(rb"GOCSPX-[0-9A-Za-z_-]{20,}")),
    ("GitHub token", re.compile(rb"(?:gh[pousr]_|github_pat_)[A-Za-z0-9_]{20,}")),
    ("AWS access key", re.compile(rb"\bAKIA[0-9A-Z]{16}\b")),
    ("OpenAI-style secret", re.compile(rb"\bsk-[A-Za-z0-9_-]{20,}")),
    ("Stripe secret key", re.compile(rb"\bsk_(?:live|test)_[A-Za-z0-9]{20,}\b")),
    ("Slack token", re.compile(rb"\bxox[baprs]-[A-Za-z0-9-]{20,}\b")),
    ("Private key", re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----")),
)
_MAX_HISTORY_BLOB_BYTES = 32 * 1024 * 1024

# Binary signing material is invisible to the text patterns; a committed
# keystore or certificate must fail on its own.
_SIGNING_SUFFIXES = {".jks", ".keystore", ".p12", ".pfx", ".pem", ".mobileprovision"}


def candidate_files(root: Path) -> list[Path]:
    result = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"],
        cwd=root,
        check=True,
        capture_output=True,
    )
    return [root / raw for raw in result.stdout.decode().split("\0") if raw]


def scan_working_tree(root: Path) -> int:
    findings: list[tuple[Path, int, str, str]] = []
    files = candidate_files(root)

    for path in files:
        if not path.is_file():
            continue
        if path.suffix.lower() in _SIGNING_SUFFIXES:
            findings.append((
                path.relative_to(root),
                1,
                "Binary signing material",
                "file is not scanned as text",
            ))
            continue
        if path.suffix in {".lock", ".png", ".jpg", ".jpeg"}:
            continue
        try:
            lines = path.read_text(encoding="utf-8").splitlines()
        except (UnicodeDecodeError, OSError):
            continue
        for line_number, line in enumerate(lines, start=1):
            encoded = line.encode("utf-8")
            for label, pattern in PATTERNS:
                match = pattern.search(encoded)
                if match:
                    masked = f"{match.group(0)[:4].decode('ascii', 'replace')}…"
                    findings.append((path.relative_to(root), line_number, label, masked))

    if findings:
        print("Potential credentials found in repository files:")
        for path, line_number, label, masked in findings:
            print(f"- {path}:{line_number}: {label} ({masked})")
        return 1

    print(f"Checked {len(files)} tracked and non-ignored untracked file(s); 0 credential pattern(s).")
    return 0


def load_baseline(path: Path | None) -> set[str]:
    if path is None:
        return set()
    if not path.exists():
        raise FileNotFoundError(f"Baseline file not found: {path}")
    out: set[str] = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.split("#", 1)[0].strip()
        if stripped:
            out.add(stripped.split()[0])
    return out


def scan_reachable_history(root: Path, baseline: set[str]) -> int:
    """Scans unique blob objects reachable from local branches/tags/remotes.

    This is opt-in because existing credentials can remain in published history
    even after removal from the current tree. Fetch relevant remote refs first;
    unreachable objects and refs not fetched into this clone are not included.
    Fingerprints listed in --baseline are acknowledged known leaks (they must
    still be revoked externally); every new match fails the scan.
    """
    listing = subprocess.run(
        ["git", "rev-list", "--objects", "--all"],
        cwd=root,
        check=True,
        capture_output=True,
        text=True,
    ).stdout.splitlines()
    paths: dict[str, str] = {}
    for line in listing:
        parts = line.split(" ", 1)
        if len(parts) == 2:
            paths.setdefault(parts[0], parts[1])

    metadata = subprocess.run(
        ["git", "cat-file", "--batch-check=%(objectname) %(objecttype) %(objectsize)"],
        cwd=root,
        input="".join(f"{oid}\n" for oid in paths),
        check=True,
        capture_output=True,
        text=True,
    ).stdout.splitlines()
    blob_ids: list[str] = []
    skipped = 0
    for row in metadata:
        object_id, object_type, size = row.split()
        if object_type != "blob":
            continue
        if int(size) > _MAX_HISTORY_BLOB_BYTES:
            skipped += 1
        else:
            blob_ids.append(object_id)

    reader = subprocess.Popen(
        ["git", "cat-file", "--batch"],
        cwd=root,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
    )
    assert reader.stdin is not None and reader.stdout is not None
    checked = 0
    findings: list[tuple[str, int, str, str, str]] = []
    try:
        for object_id in blob_ids:
            reader.stdin.write(f"{object_id}\n".encode())
            reader.stdin.flush()
            header = reader.stdout.readline().split()
            if len(header) < 3 or header[1] != b"blob":
                raise RuntimeError("Git returned an invalid object while scanning history.")
            size = int(header[2])
            content = reader.stdout.read(size)
            reader.stdout.read(1)  # cat-file's trailing newline
            if b"\0" in content[:8192]:
                skipped += 1
                continue
            checked += 1
            for label, pattern in PATTERNS:
                for match in pattern.finditer(content):
                    line_number = content[:match.start()].count(b"\n") + 1
                    prefix = match.group(0)[:4].decode("ascii", "replace") + "…"
                    fingerprint = hashlib.sha256(match.group(0)).hexdigest()
                    findings.append((
                        paths.get(object_id, "<unknown blob>"),
                        line_number,
                        label,
                        prefix,
                        fingerprint,
                    ))
    finally:
        reader.stdin.close()
        reader.wait()

    shallow = subprocess.run(
        ["git", "rev-parse", "--is-shallow-repository"],
        cwd=root,
        check=True,
        capture_output=True,
        text=True,
    ).stdout.strip() == "true"
    print(
        f"Scanned {checked} reachable text blobs; {skipped} binary/large blobs skipped; "
        f"shallow clone: {'yes' if shallow else 'no'}."
    )
    new_findings = [finding for finding in findings if finding[4] not in baseline]
    known = len(findings) - len(new_findings)
    if known:
        print(
            f"Acknowledged {known} historical credential match(es) from the baseline; "
            "revoke/rotate those credentials externally."
        )
    if new_findings:
        print(f"New potential credentials found in Git history: {len(new_findings)} match(es).")
        for path, line_number, label, masked, fingerprint in new_findings:
            print(f"- {path}:{line_number}: {label} ({masked}; sha256:{fingerprint})")
        return 1

    print("No new credential patterns found in reachable local Git history.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--history",
        action="store_true",
        help="scan unique blobs reachable from local refs (fetch refs first)",
    )
    parser.add_argument(
        "--baseline",
        type=Path,
        default=None,
        help="file with acknowledged historical credential SHA-256 fingerprints",
    )
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    if args.history:
        baseline = args.baseline
        if baseline is not None and not baseline.is_absolute():
            baseline = root / baseline
        return scan_reachable_history(root, load_baseline(baseline))
    return scan_working_tree(root)


if __name__ == "__main__":
    sys.exit(main())
