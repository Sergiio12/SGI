#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Validate the official notification feed.

Publishing is handled outside this repository by the maintainer's private
signing tooling, which signs the feed with an Ed25519 key that never enters
the repository. This script is kept as the source validator used by CI.

Running it with a token and no --allow-unsigned-publish only validates; that
guard prevents an accidental unsigned feed from overwriting a signed one.

Usage:
  python3 scripts/publish_official_notifications.py
  python3 scripts/publish_official_notifications.py --validate-only
  python3 scripts/publish_official_notifications.py --self-test
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

# Keep these values in sync with
# lib/services/official_notification_service.dart.
GIST_OWNER = "Sergiio12"
GIST_DESCRIPTION = "SGI official notifications"
GIST_FILE = "notifications.json"
GITHUB_API = "https://api.github.com"

MAX_ITEMS = 50
MAX_ID = 64
MAX_TITLE = 120
MAX_BODY = 1200
MAX_URL = 500
ALLOWED_TYPES = {"info", "update", "warning"}

ROOT = Path(__file__).resolve().parents[1]
FEED_PATH = ROOT / "docs" / "official_notifications.json"


def _clean(value, max_length: int) -> str:
    text = "" if value is None else str(value).strip()
    text = "".join(ch for ch in text if ch == "\n" or ord(ch) >= 32)
    text = text.strip()
    return text[:max_length]


def _parse_date(value):
    raw = "" if value is None else str(value).strip().replace("Z", "+00:00")
    if not raw:
        return None
    try:
        parsed = datetime.fromisoformat(raw)
    except ValueError:
        return False
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed.astimezone(timezone.utc)


def validate_feed(payload) -> list[str]:
    """Every reason the feed cannot be published, in reading order."""
    problems: list[str] = []
    if not isinstance(payload, dict):
        return ["the feed must be a JSON object with a notifications list"]
    notifications = payload.get("notifications")
    if not isinstance(notifications, list):
        return ["notifications must be a list"]
    if len(notifications) > MAX_ITEMS:
        problems.append(f"notifications has {len(notifications)} items; max {MAX_ITEMS}")
    seen: set[str] = set()
    for index, item in enumerate(notifications):
        where = f"notifications[{index}]"
        if not isinstance(item, dict):
            problems.append(f"{where} must be an object")
            continue
        identifier = _clean(item.get("id"), MAX_ID)
        title = _clean(item.get("title"), MAX_TITLE)
        body = _clean(item.get("body"), MAX_BODY)
        if not identifier:
            problems.append(f"{where}.id is required")
        elif len(str(item.get("id", "")).strip()) > MAX_ID:
            problems.append(f"{where}.id exceeds {MAX_ID} characters")
        elif identifier in seen:
            problems.append(f"{where}.id is duplicated: {identifier}")
        else:
            seen.add(identifier)
        if not title:
            problems.append(f"{where}.title is required")
        elif len(str(item.get("title", "")).strip()) > MAX_TITLE:
            problems.append(f"{where}.title exceeds {MAX_TITLE} characters")
        if not body:
            problems.append(f"{where}.body is required")
        elif len(str(item.get("body", "")).strip()) > MAX_BODY:
            problems.append(f"{where}.body exceeds {MAX_BODY} characters")
        if item.get("publishedAt") is not None and _parse_date(item.get("publishedAt")) is False:
            problems.append(f"{where}.publishedAt is not an ISO-8601 date")
        kind = str(item.get("type", "info")).strip().lower() or "info"
        if kind not in ALLOWED_TYPES:
            problems.append(f"{where}.type must be one of {sorted(ALLOWED_TYPES)}")
        raw_url = item.get("url")
        if raw_url is not None and str(raw_url).strip():
            text = str(raw_url).strip()
            if len(text) > MAX_URL:
                problems.append(f"{where}.url exceeds {MAX_URL} characters")
            elif not text.startswith("https://") or " " in text:
                problems.append(f"{where}.url must be an https:// link")
    return problems


def _api(method: str, path: str, token: str, body=None):
    data = None if body is None else json.dumps(body).encode("utf-8")
    request = urllib.request.Request(
        GITHUB_API + path,
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
            "Content-Type": "application/json",
            "User-Agent": "SGI-official-notifications",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")[:500]
        raise RuntimeError(
            f"GitHub API {method} {path} failed ({error.code}): {detail}"
        ) from error


def _current_payload(gist: dict):
    files = gist.get("files")
    file = files.get(GIST_FILE) if isinstance(files, dict) else None
    content = file.get("content") if isinstance(file, dict) else None
    if not content:
        return None
    try:
        decoded = json.loads(content)
    except ValueError:
        return None
    return decoded if isinstance(decoded, dict) else None


def canonical(payload) -> str:
    return json.dumps(payload, ensure_ascii=False, indent=2) + "\n"


def publish(token: str, payload: dict) -> None:
    user = _api("GET", "/user", token)
    login = user.get("login") if isinstance(user, dict) else None
    if login != GIST_OWNER:
        raise RuntimeError(
            f"GIST_TOKEN belongs to {login!r}; it must belong to {GIST_OWNER!r} "
            "because the app reads that public profile."
        )

    gists = _api("GET", "/gists?per_page=100", token)
    matches = (
        [
            gist
            for gist in gists
            if gist.get("description") == GIST_DESCRIPTION
            and gist.get("public") is True
        ]
        if isinstance(gists, list)
        else []
    )
    content = canonical(payload)
    files = {GIST_FILE: {"content": content}}

    if matches:
        gist = max(matches, key=lambda item: item.get("updated_at", ""))
        current = _current_payload(gist)
        if current is not None and canonical(current) == content:
            print("The public gist already has this exact feed; skipping.")
            return
        updated = _api("PATCH", f"/gists/{gist['id']}", token, {"files": files})
        print(f"Updated notifications gist: {updated.get('html_url', gist.get('id'))}")
        return

    created = _api(
        "POST",
        "/gists",
        token,
        {
            "description": GIST_DESCRIPTION,
            "public": True,
            "files": files,
        },
    )
    print(f"Created notifications gist: {created.get('html_url', created.get('id'))}")


def load_feed() -> dict:
    try:
        return json.loads(FEED_PATH.read_text(encoding="utf-8"))
    except FileNotFoundError as error:
        raise RuntimeError(f"Feed not found: {FEED_PATH}") from error
    except ValueError as error:
        raise RuntimeError(f"Feed is not valid JSON: {error}") from error


def self_test() -> int:
    good = {
        "version": 1,
        "notifications": [
            {
                "id": "2026-12-10-welcome",
                "title": "Nuevo canal de avisos",
                "body": "Los avisos oficiales llegan aquí.",
                "publishedAt": "2026-12-10T09:00:00Z",
                "type": "info",
                "url": "https://example.com/noticias",
            }
        ],
    }
    assert validate_feed(good) == []
    assert validate_feed({}) == ["notifications must be a list"]
    duplicate = json.loads(json.dumps(good))
    duplicate["notifications"].append(dict(good["notifications"][0]))
    assert any("duplicated" in problem for problem in validate_feed(duplicate))
    no_title = json.loads(json.dumps(good))
    no_title["notifications"][0]["title"] = " "
    assert any("title is required" in problem for problem in validate_feed(no_title))
    bad_type = json.loads(json.dumps(good))
    bad_type["notifications"][0]["type"] = "urgent"
    assert any("type must be" in problem for problem in validate_feed(bad_type))
    bad_url = json.loads(json.dumps(good))
    bad_url["notifications"][0]["url"] = "http://example.com"
    assert any("https://" in problem for problem in validate_feed(bad_url))
    bad_date = json.loads(json.dumps(good))
    bad_date["notifications"][0]["publishedAt"] = "not-a-date"
    assert any("publishedAt" in problem for problem in validate_feed(bad_date))
    too_many = {"notifications": [dict(good["notifications"][0], id=f"id-{i}") for i in range(MAX_ITEMS + 1)]}
    assert any("max" in problem for problem in validate_feed(too_many))
    assert canonical({"notifications": []}) == '{\n  "notifications": []\n}\n'
    print("self-test OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--validate-only", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--allow-unsigned-publish", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        return self_test()

    try:
        payload = load_feed()
    except RuntimeError as error:
        print(error, file=sys.stderr)
        return 1

    problems = validate_feed(payload)
    if problems:
        print("Official notifications feed is invalid:", file=sys.stderr)
        for problem in problems:
            print(f"  - {problem}", file=sys.stderr)
        return 1
    print(f"Official notifications feed is valid ({len(payload.get('notifications', []))} notices).")
    if args.validate_only or args.dry_run:
        return 0
    if not args.allow_unsigned_publish:
        print(
            "Publishing is handled by the maintainer's private signing tool (signed feeds). "
            "Pass --allow-unsigned-publish only for an intentional legacy publish.",
            file=sys.stderr,
        )
        return 0

    token = os.environ.get("GIST_TOKEN", "").strip()
    if not token:
        print("GIST_TOKEN is not set; cannot publish the public gist.", file=sys.stderr)
        return 2
    try:
        publish(token, payload)
    except (RuntimeError, urllib.error.URLError) as error:
        print(error, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
