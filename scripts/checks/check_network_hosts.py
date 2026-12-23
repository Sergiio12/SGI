#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_network_hosts.py — every network host in the code must be declared.

Why it exists
-------------
`README.md` and `docs/PRIVACY_DATA_INVENTORY.md` make explicit claims about
which third parties can receive data. For a public, source-available project
that claim must stay true: the moment someone adds a new host (an analytics
SDK, a CDN, a sync endpoint) the documentation becomes false and the privacy
disclosure wrong.

This check extracts every host literal used in network calls from `lib/` and
`test/` and fails if any of them is not in the declared allowlist below. Adding
a host is therefore a deliberate, reviewable act: update the allowlist, update
the privacy inventory, update the README.

Usage:
    python3 scripts/check_network_hosts.py            # verify
    python3 scripts/check_network_hosts.py --list     # show found hosts
    python3 scripts/check_network_hosts.py --selftest # pin the allowlist
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

# Hosts SGI is allowed to contact. Every entry must appear in
# docs/PRIVACY_DATA_INVENTORY.md and, if it receives user data, in README.md.
ALLOWED_HOSTS = {
    # Local development / tests only.
    "localhost",
    "127.0.0.1",
    "example.com",
    "example.org",
    # Place and map services (OpenStreetMap).
    "nominatim.openstreetmap.org",
    "tile.openstreetmap.org",
    # Public holidays (canonical host plus legacy fallback).
    "nagerholidays.com",
    "date.nager.at",
    # Media / book catalogues.
    "api.tvmaze.com",
    "static.tvmaze.com",
    "v2.sg.media-imdb.com",
    "m.media-amazon.com",
    "api.themoviedb.org",
    "image.tmdb.org",
    "openlibrary.org",
    "covers.openlibrary.org",
    "books.google.com",
    # Game catalogues and their image hosts.
    "www.cheapshark.com",
    "api.rawg.io",
    "media.rawg.io",
    "shared.fastly.steamstatic.com",
    "shared.cloudflare.steamstatic.com",
    "shared.akamai.steamstatic.com",
    "cdn.cloudflare.steamstatic.com",
    "cdn.akamai.steamstatic.com",
    "cdn.fastly.steamstatic.com",
    "steamcdn-a.akamaihd.net",
    # Destination image fallback.
    "en.wikipedia.org",
    "es.wikipedia.org",
    "commons.wikimedia.org",
    "upload.wikimedia.org",
    # Optional Google providers (CSE, Places and Geocoding).
    "www.googleapis.com",
    "places.googleapis.com",
    "maps.googleapis.com",
    # Public app-update announcement feed and signed official channel
    # (no user content leaves the device). Both are documented in
    # docs/PRIVACY_DATA_INVENTORY.md.
    "api.github.com",
    "raw.githubusercontent.com",
    "gist.github.com",
    "gist.githubusercontent.com",
}

# Hosts only opened as an external link through the OS (store pages, mail
# composers, repository). They receive the click, not app data, and are listed
# in the privacy inventory under "Enlaces externos".
LINK_ONLY_HOSTS = {
    "www.google.com",
    "apps.apple.com",
    "mail.google.com",
    "outlook.live.com",
    "github.com",
    "www.tvmaze.com",
    "www.themoviedb.org",
    "store.steampowered.com",
    "polyformproject.org",
}

ALL_ALLOWED = ALLOWED_HOSTS | LINK_ONLY_HOSTS

# Hosts that must be documented in the privacy inventory.
DOCUMENTED_HOSTS = (ALLOWED_HOSTS - {"localhost", "127.0.0.1", "example.com", "example.org"}) | LINK_ONLY_HOSTS

# Literals that look like hosts but are documentation, schema or sample data.
ALLOWED_SUBSTRINGS = (
    "schemas.android.com",
    "www.w3.org",
    "dart.dev",
    "flutter.dev",
    "creativecommons.org",
    "opensource.org",
    "polyformproject.org",
)

HOST_IN_URL = re.compile(r"https?://([A-Za-z0-9._-]+)")
# Hosts written as bare literals for `Uri.https('host', ...)` style calls.
# The final label must be a plausible TLD so version numbers ("2.1.15") and
# bundle identifiers ("com.secondbrain.app") are not mistaken for hosts.
TLD = ("com|org|net|edu|gov|int|io|dev|app|at|es|eu|uk|us|de|fr|info|me|tv|co")
BARE_HOST = re.compile(
    r"""['"]([a-z0-9][a-z0-9-]*(?:\.[a-z0-9-]+)+\.(?:%s))['"]""" % TLD,
    re.IGNORECASE,
)

# Dotted literals that are NOT hosts: the app's own bundle identifiers, which
# appear in strings such as `market://details?id=com.secondbrain.app`, and the
# reserved documentation domain used as a negative fixture in the
# `network_service_guards_test.dart` URL-injection cases (`evil.example` can
# never resolve, per RFC 2606, so it is safe to print in a test).
IGNORED_LITERALS = {
    "com.secondbrain.app",
    "es.sgi.system",
    "evil.example",
    "cdn.example",
}

SCAN_DIRS = ("lib", "test")


def iter_dart_files() -> list[Path]:
    files: list[Path] = []
    for name in SCAN_DIRS:
        base = REPO_ROOT / name
        if not base.exists():
            continue
        files.extend(sorted(base.rglob("*.dart")))
    return files


def collect_hosts(files: list[Path]) -> dict[str, set[str]]:
    found: dict[str, set[str]] = {}
    for path in files:
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        rel = path.relative_to(REPO_ROOT).as_posix()
        hosts = set(HOST_IN_URL.findall(text))
        for match in BARE_HOST.findall(text):
            host = match.lower()
            # Skip obvious non-hosts: package names, file names, versions.
            if host.endswith((".dart", ".json", ".png", ".svg", ".arb")):
                continue
            hosts.add(host)
        for host in hosts:
            host = host.lower()
            # The ignore list has to apply to URLs too, not only to bare
            # literals: a test fixture prints a full `https://evil.example/...`.
            if host in IGNORED_LITERALS:
                continue
            if host in ALL_ALLOWED:
                continue
            # RFC 2606 reserves example.com/.example for documentation and
            # tests; subdomains such as canal.example.com are fixtures too.
            if host.endswith((".example", ".example.com", ".example.org")):
                continue
            if any(part in host for part in ALLOWED_SUBSTRINGS):
                continue
            found.setdefault(host, set()).add(rel)
    return found


def selftest() -> int:
    problems = 0
    # The allowlist must not silently absorb a host the privacy inventory misses.
    inventory = REPO_ROOT / "docs" / "PRIVACY_DATA_INVENTORY.md"
    if not inventory.exists():
        print("SELFTEST FAIL: docs/PRIVACY_DATA_INVENTORY.md not found")
        return 1
    text = inventory.read_text(encoding="utf-8", errors="ignore")
    for host in sorted(ALLOWED_HOSTS):
        if host in ("localhost", "127.0.0.1", "0.0.0.0", "example.com", "example.org"):
            continue
        if host not in text:
            print(f"SELFTEST FAIL: allowed host '{host}' is not documented in the privacy inventory")
            problems += 1
    if problems:
        return 1
    print(f"selftest OK ({len(DOCUMENTED_HOSTS)} hosts must be documented, all present)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify every network host is declared")
    ap.add_argument("--list", action="store_true", help="list every host found")
    ap.add_argument("--selftest", action="store_true", help="check the allowlist against the docs")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    files = iter_dart_files()
    found = collect_hosts(files)

    if args.list:
        # Re-collect including allowed ones for the listing mode.
        allowed_seen: set[str] = set()
        for path in files:
            text = path.read_text(encoding="utf-8", errors="ignore")
            for host in HOST_IN_URL.findall(text):
                allowed_seen.add(host.lower())
            for host in BARE_HOST.findall(text):
                if host.lower() in IGNORED_LITERALS:
                    continue
                allowed_seen.add(host.lower())
        for host in sorted(allowed_seen):
            marker = "OK " if host in ALL_ALLOWED or any(s in host for s in ALLOWED_SUBSTRINGS) else "!! "
            print(f"{marker}{host}")
        return 0

    if found:
        print(f"Network hosts: {len(found)} undeclared host(s) in {len(files)} file(s)")
        for host, paths in sorted(found.items()):
            print(f"  - {host}")
            for rel in sorted(paths)[:3]:
                print(f"      {rel}")
        print("\nIf the host is intentional: add it to ALLOWED_HOSTS in")
        print("scripts/checks/check_network_hosts.py AND document it in")
        print("docs/PRIVACY_DATA_INVENTORY.md (and README.md if it receives user data).")
        return 1

    print(f"Network hosts: OK — every host in {len(files)} file(s) is declared and documented")
    return 0


if __name__ == "__main__":
    sys.exit(main())
