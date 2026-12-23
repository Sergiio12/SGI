#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Ensure notification prompts are contextual and exact alarms stay optional."""

from __future__ import annotations

import sys
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    service = (root / "lib/services/notification_service.dart").read_text(
        encoding="utf-8"
    )
    screen = (root / "lib/screen/settings/notifications_screen.dart").read_text(
        encoding="utf-8"
    )

    init_start = service.find("static Future<void> init()")
    request_start = service.find("static Future<bool> requestNotificationPermission()")
    if init_start < 0 or request_start < 0 or request_start <= init_start:
        print("Notification permission check failed: expected service methods are missing.", file=sys.stderr)
        return 1
    initialization = service[init_start:request_start]
    denied_branch = screen.find("if (!granted)")
    enable_setting = screen.find("setNotificationsEnabled(true)")
    requirements = {
        "iOS/macOS initialization does not request permission": all(
            text in initialization
            for text in (
                "requestAlertPermission: false",
                "requestBadgePermission: false",
                "requestSoundPermission: false",
            )
        ),
        "notification and exact-alarm requests are absent from startup":
            "requestNotificationsPermission" not in initialization
            and "requestExactAlarmsPermission" not in initialization,
        "runtime permission is requested from the explicit settings toggle":
            "NotificationService.requestNotificationPermission()" in screen,
        "the app only enables reminders after permission is granted":
            denied_branch >= 0 and enable_setting > denied_branch,
        "exact-alarm permission stays under the explicit settings control":
            "requestExactAlarmsPermission" not in initialization
            and "NotificationService.requestExactAlarmsPermission()" in screen,
    }
    failed = [description for description, passed in requirements.items() if not passed]
    if failed:
        for description in failed:
            print(f"Notification permission check failed: {description}.", file=sys.stderr)
        return 1

    print("Contextual notification permission flow checks passed (5 checks).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
