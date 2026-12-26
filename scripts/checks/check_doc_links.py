#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_doc_links.py — relative links in the docs must resolve.

Why it exists
-------------
The documentation is heavily cross-referenced (root files, the `docs/` set, assets and scripts link to each other). A renamed
or moved file leaves a dead link, and on a public repository dead links in the
README read as neglect.

Only repository-relative links are checked: external URLs are skipped on
purpose (they change without this repository knowing).

Usage:
    python3 scripts/checks/check_doc_links.py                 # check the default set
    python3 scripts/check_doc_links.py docs README.md  # check specific paths
    python3 scripts/check_doc_links.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

# Markdown files whose links matter for a public reader. The internal
# .aiagents/ workspace is intentionally not part of the public repository.
DEFAULT_TARGETS = [
    "README.md",
    "README.es.md",
    "CHANGELOG.md",
    "CONTRIBUTING.md",
    "CODE_OF_CONDUCT.md",
    "SECURITY.md",
    "SUPPORT.md",
    "NOTICE",
    "AUTHORS",
    "docs/README.md",
    "docs/ARCHITECTURE.md",
    "docs/AUTHENTICITY.md",
    "docs/CODE_MAP.md",
    "docs/DECISIONS.md",
    "docs/EULA_BINARIOS.md",
    "docs/EULA_BINARIOS_EN.md",
    "docs/FINANCE_MODULE.md",
    "docs/FUNCTIONAL_GUIDE.md",
    "docs/LEGAL_ES.md",
    "docs/LEGAL_NOTICE.md",
    "docs/LEGAL_NOTICE_EN.md",
    "docs/LICENSING.md",
    "docs/OFFICIAL_NOTIFICATIONS.md",
    "docs/PRIVACY_DATA_INVENTORY.md",
    "docs/PRIVACY_POLICY.md",
    "docs/PRIVACY_POLICY_EN.md",
    "docs/PROVENANCE.md",
    "docs/PROVIDER_TERMS_REVIEW.md",
    "docs/PUBLIC_RELEASE_CHECKLIST.md",
    "docs/RELEASE_CHECKLIST.md",
    "docs/SECURITY_MODEL.md",
    "docs/SGIENC03_DESIGN.md",
    "docs/TESTING.md",
    "docs/TRADEMARK_REVIEW.md",
    "docs/TROUBLESHOOTING.md",
    "docs/VERSIONADO.md",
    "assets/help/README.md",
    "scripts/checks/README.md",
    ".github/PULL_REQUEST_TEMPLATE.md",
]

LINK = re.compile(r"\]\(([^)\s]+?)(?:\s+\"[^\"]*\")?\)")


def selftest() -> int:
    problems = 0
    present = [t for t in DEFAULT_TARGETS if (REPO_ROOT / t).exists()]
    if len(present) < 5:
        print("SELFTEST FAIL: too few documentation files present")
        return 1
    # The license must be reachable from the README, which is the entry point.
    readme = REPO_ROOT / "README.md"
    if readme.exists() and "LICENSE" not in readme.read_text(encoding="utf-8", errors="ignore"):
        print("SELFTEST FAIL: README.md does not link LICENSE")
        problems += 1
    print(f"selftest OK ({len(present)} documentation files in scope)")
    return 1 if problems else 0


def check(targets: list[str]) -> list[tuple[str, str]]:
    broken: list[tuple[str, str]] = []
    for rel in targets:
        path = REPO_ROOT / rel
        if not path.exists():
            broken.append((rel, "file not found"))
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for match in LINK.finditer(text):
            target = match.group(1).strip()
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            if target.startswith("/"):
                target = target[1:]
            resolved = (path.parent / target).resolve()
            try:
                resolved.relative_to(REPO_ROOT.resolve())
            except ValueError:
                continue  # outside the repository: not our problem
            if not resolved.exists():
                broken.append((rel, target))
    return broken


def main() -> int:
    ap = argparse.ArgumentParser(description="Check relative links in the documentation")
    ap.add_argument("paths", nargs="*", help="files to check (default: the documented set)")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    targets = args.paths or DEFAULT_TARGETS
    checked = [t for t in targets if (REPO_ROOT / t).exists()]
    broken = check(targets)

    if broken:
        print(f"Documentation links: {len(broken)} broken link(s)")
        for source, target in broken:
            print(f"  - {source} -> {target}")
        return 1

    print(f"Documentation links: OK — every relative link in {len(checked)} file(s) resolves")
    return 0


if __name__ == "__main__":
    sys.exit(main())
