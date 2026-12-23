#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Validate the embedded Ed25519 public keys for official feeds.

An empty map makes the app fail closed, but a release must not be published
without at least one valid key: otherwise signed official notices and #MAJOR
announcements can never be accepted. The release workflows and the signed
Android release script run this check with --require-keys.
"""
from __future__ import annotations

import argparse
import base64
import binascii
import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
KEYS_FILE = ROOT / "lib" / "config" / "official_feed_keys.dart"

MAP_BLOCK = re.compile(
    r"officialFeedPublicKeys\s*=\s*<String,\s*String>\s*\{(.*?)\};",
    re.DOTALL,
)
ENTRY = re.compile(r"['\"]([^'\"]+)['\"]\s*:\s*['\"]([^'\"]*)['\"]")
KEY_ID = re.compile(r"^sgi-[0-9a-f]{16}$")


def _strip_comments(block: str) -> str:
    lines = []
    for raw in block.splitlines():
        line = raw
        if "//" in line:
            line = line.split("//", 1)[0]
        lines.append(line)
    return "\n".join(lines)


def parse_entries(text: str) -> list[tuple[str, str]]:
    match = MAP_BLOCK.search(text)
    if not match:
        raise ValueError("officialFeedPublicKeys map not found")
    block = _strip_comments(match.group(1))
    return ENTRY.findall(block)


def validate_entries(entries: list[tuple[str, str]]) -> list[str]:
    problems: list[str] = []
    seen: set[str] = set()
    for key_id, public_key in entries:
        if key_id in seen:
            problems.append(f"duplicate key id {key_id!r}")
            continue
        seen.add(key_id)
        if not KEY_ID.match(key_id):
            problems.append(f"invalid key id {key_id!r}; expected sgi-<16 lowercase hex>")
        try:
            raw = base64.b64decode(public_key.strip(), validate=True)
        except (binascii.Error, ValueError):
            problems.append(f"{key_id}: public key is not valid base64")
            continue
        if len(raw) != 32:
            problems.append(f"{key_id}: public key must be 32 bytes, got {len(raw)}")
            continue
        expected = "sgi-" + hashlib.sha256(raw).hexdigest()[:16]
        if key_id != expected:
            problems.append(f"{key_id}: does not match the SHA-256 fingerprint {expected}")
    return problems


def selftest() -> int:
    good_key = base64.b64encode(bytes(range(32))).decode("ascii")
    good_id = "sgi-" + hashlib.sha256(bytes(range(32))).hexdigest()[:16]
    good_map = (
        "const Map<String, String> officialFeedPublicKeys = <String, String>{\n"
        f"  '{good_id}': '{good_key}',\n"
        "};\n"
    )
    entries = parse_entries(good_map)
    assert entries == [(good_id, good_key)], entries
    assert validate_entries(entries) == []
    assert validate_entries(parse_entries(
        "const Map<String, String> officialFeedPublicKeys = <String, String>{\n};\n"
    )) == []
    bad_fingerprint = [("sgi-0000000000000000", good_key)]
    assert any("fingerprint" in p for p in validate_entries(bad_fingerprint))
    bad_base64 = [(good_id, "not base64!")]
    assert any("base64" in p for p in validate_entries(bad_base64))
    short_key = [(good_id, base64.b64encode(b"short").decode("ascii"))]
    assert any("32 bytes" in p for p in validate_entries(short_key))
    print("self-test OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--require-keys",
        action="store_true",
        help="fail when officialFeedPublicKeys is empty (release builds)",
    )
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()
    if args.selftest:
        return selftest()

    text = KEYS_FILE.read_text(encoding="utf-8")
    try:
        entries = parse_entries(text)
    except ValueError as error:
        print(f"Official feed keys check failed: {error}")
        return 1
    problems = validate_entries(entries)
    if not entries and args.require_keys:
        problems.append(
            "officialFeedPublicKeys is empty; copy the public key from the maintainer's private signing tool"
        )
    if problems:
        print("Official feed keys check failed:")
        for problem in problems:
            print(f"  - {problem}")
        print("\nCopy the public-key entry from the maintainer's private signing tool into")
        print("lib/config/official_feed_keys.dart before building a release.")
        return 1
    if not entries:
        print(
            "Official feed keys: empty map is allowed for development; "
            "release check (--require-keys) will block publication."
        )
    else:
        print(f"Official feed keys: OK ({len(entries)} key(s) valid and fingerprint-checked)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
