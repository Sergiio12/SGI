#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""
check_toolchain_claims.py — the documented toolchain must match the CI one.

Why it exists
-------------
Three documents state which Node and Flutter versions this project uses: the
README, `scripts/checks/README.md` and the workflows themselves. They drifted:
two workflows pinned Node 26, one pinned Node 22, and both documents said 22.
Nobody noticed because nothing compared them.

This check reads the versions out of the workflow files and out of the documents
and fails when they disagree. A wrong version in the docs is a small lie; a
workflow that disagrees with the others is a build that passes on one trigger and
behaves differently on another.

Usage:
    python3 scripts/checks/check_toolchain_claims.py
    python3 scripts/checks/check_toolchain_claims.py --selftest
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]

WORKFLOWS = [
    ".github/workflows/ci.yml",
    ".github/workflows/branch-check.yml",
]

DOCS = [
    "README.md",
    "scripts/checks/README.md",
]

NODE_PIN = re.compile(r"node-version:\s*['\"]?(\d+)['\"]?")
FLUTTER_PIN = re.compile(r"FLUTTER_VERSION:\s*['\"]?([0-9.]+)['\"]?")
FVMRC_PIN = re.compile(r'"flutter"\s*:\s*"([0-9.]+)"')


def read(rel: str) -> str:
    return (REPO_ROOT / rel).read_text(encoding="utf-8", errors="ignore")


def workflow_pins() -> tuple[set[str], set[str]]:
    nodes: set[str] = set()
    flutters: set[str] = set()
    for rel in WORKFLOWS:
        if not (REPO_ROOT / rel).exists():
            continue
        text = read(rel)
        nodes.update(NODE_PIN.findall(text))
        flutters.update(FLUTTER_PIN.findall(text))
    fvmrc = REPO_ROOT / ".fvmrc"
    if fvmrc.exists():
        flutters.update(FVMRC_PIN.findall(fvmrc.read_text(encoding="utf-8", errors="ignore")))
    return nodes, flutters


def doc_mentions() -> tuple[set[str], set[str]]:
    """Versions the documents claim, as 'Node 22' / 'Flutter 3.41.0' strings."""
    nodes: set[str] = set()
    flutters: set[str] = set()
    for rel in DOCS:
        if not (REPO_ROOT / rel).exists():
            continue
        text = read(rel)
        nodes.update(re.findall(r"Node\s+(\d+)", text))
        flutters.update(re.findall(r"Flutter\s+([0-9]+\.[0-9.]+)", text))
    return nodes, flutters


def selftest() -> int:
    nodes, flutters = workflow_pins()
    if not nodes:
        print("SELFTEST FAIL: no node-version pin found in the workflows")
        return 1
    if not flutters:
        print("SELFTEST FAIL: no FLUTTER_VERSION pin found in the workflows")
        return 1
    print(
        f"selftest OK (workflows pin Node {sorted(nodes)} and "
        f"Flutter {sorted(flutters)}; documents claim Node "
        f"{sorted(doc_mentions()[0])} and Flutter {sorted(doc_mentions()[1])})"
    )
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Compare documented and CI toolchain versions")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()

    if args.selftest:
        return selftest()

    wf_nodes, wf_flutters = workflow_pins()
    doc_nodes, doc_flutters = doc_mentions()
    problems: list[str] = []

    if len(wf_nodes) > 1:
        problems.append(
            f"the workflows pin different Node versions: {sorted(wf_nodes)}"
        )
    if len(wf_flutters) > 1:
        problems.append(
            f"the workflows pin different Flutter versions: {sorted(wf_flutters)}"
        )

    for label, wf, doc in (
        ("Node", wf_nodes, doc_nodes),
        ("Flutter", wf_flutters, doc_flutters),
    ):
        undocumented = wf - doc
        if undocumented:
            problems.append(
                f"{label} {sorted(undocumented)} is pinned in CI but the "
                "documentation does not say so"
            )
        overclaimed = doc - wf
        if overclaimed:
            problems.append(
                f"the documentation claims {label} {sorted(overclaimed)} but no "
                "workflow pins it"
            )

    if problems:
        print(f"Toolchain claims: {len(problems)} mismatch(es)")
        for problem in problems:
            print(f"  - {problem}")
        print(
            "\nUpdate the workflow, the README and scripts/checks/README.md in the "
            "same change."
        )
        return 1

    print(
        "Toolchain claims: OK — the workflows and the documentation agree on "
        f"Node {sorted(wf_nodes)} and Flutter {sorted(wf_flutters)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
