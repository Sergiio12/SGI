# Security Policy — SGI

> **Status:** active. SGI is a single-maintainer, source-available project.
> Please do not publish vulnerability details before a fix is available.

## Reporting a vulnerability

**Do not open a public issue for a suspected vulnerability.**

Preferred channel:

1. GitHub → this repository → **Security** tab → **Report a vulnerability**
   (private security advisory). This is available to any logged-in GitHub user
   and keeps the report confidential between you and the maintainer.
2. If you cannot use GitHub, write to **sergiioar@protonmail.com** with the
   subject `SGI security report`. Do not attach personal records, keys or
   exploitable details in a first message.

Please include: affected version (Settings → About → technical section shows
build, commit and fingerprint), platform, steps to reproduce, and impact as
you understand it. PoC code is welcome in the private advisory. Do not include
real personal records, backup passphrases, API keys or other people's data;
use synthetic fixtures where possible.

## What to expect

- Acknowledgement as soon as the report is reviewed (target: within a week;
  this is a one-person project, not an SLA).
- Fix or mitigation coordinated with you; credit is given by default unless
  you ask to remain anonymous.
- A release note and, when warranted, a GitHub security advisory.

## Scope

In scope:

- The encrypted storage engine and its key handling
  (`lib/services/security/`, `lib/services/storage/`).
- Backup creation/import (ZIP handling, path validation, authenticated
  inventories).
- Anything that lets data leave the device without an explicit user action,
  or reach a host not documented in
  [`docs/PRIVACY_DATA_INVENTORY.md`](docs/PRIVACY_DATA_INVENTORY.md).
- Build/release configuration (secrets, signing, symbol handling).

Also in scope:

- Readable export ZIP (`ReadableExportService`) and Finance CSV/XLSX import
  parsing: path handling, data exclusion (no attachments/settings/API keys/trash/
  backups in the readable export), limits, plaintext staging cleanup and
  atomic rollback.
- Notification scheduling and the portable-backup reminder timestamp/state.
- Documentation claims that contradict the shipped code or privacy inventory.

Out of scope (will not be treated as vulnerabilities of SGI):

- Compromise of the operating system or the platform secure storage itself.
- Attacks that require the attacker to already hold the data key.
- Passive observation of traffic to third-party services that the user
  explicitly invoked (documented in the privacy inventory).
- Loss of a portable-backup passphrase: by design it cannot be recovered.
- Private maintainer signing/release tooling, which is kept outside this
  repository and is not distributed here.
- Unencrypted readable exports or portable copies that the user intentionally
  shares with another app; receiving apps may keep copies.
- Weak user-chosen backup passphrases or device lock-screen/PIN choices beyond
  the documented policy.

## Disclosure policy

Coordinated disclosure: fixes are published in a stable release before or
together with the public advisory. SGI is distributed as source under its
license; please allow a reasonable window before publishing technical details
(target: 90 days or until a fix is available and deployed, whichever comes
first, unless active exploitation requires earlier notice). We will keep you
informed about progress and credit you by default unless you ask to remain
anonymous.

This policy does not create a legal safe-harbor promise or an SLA; it describes
the maintainer's best-effort process for a single-maintainer, non-commercial
project. Please avoid privacy violations, data destruction, social engineering
and tests against third-party services without permission.

## Supported versions

Security fixes are prepared for the latest stable release line and, when the
issue is serious, for the immediately previous line. Older beta builds and
unofficial forks are not supported.

## Security overview

The full threat model, assets, cryptographic formats, residual risks and
verification commands are in [`docs/SECURITY_MODEL.md`](docs/SECURITY_MODEL.md).
In short: offline-first storage encrypted with AES-256-GCM (`SGIENC03`), a random
256-bit key in platform secure storage (iOS Keychain device-only), optional
PIN/biometrics for the UI, PBKDF2-HMAC-SHA256 + AES-GCM portable backups (v3
authenticated inventory), Ed25519-signed public channel/update/control feeds
with monotonic serials and encrypted caches, Android update verification, and
HTTPS-only optional third-party lookups. Local-only features include Finance
CSV/XLSX import, readable ZIP export, backups and notification reminders.

Security checks run in CI and locally via `scripts/checks/` (`check_secrets.py`,
`check_network_hosts.py`, `check_permission_disclosure.py`,
`check_storage_fail_closed.py`, `check_backup_limits.py`, `check_architecture.py`,
`check_provenance_injection.py` and others). They are heuristics, not a proof of
security.

## Known, already-tracked items

See [`docs/RELEASE_CHECKLIST.md`](docs/RELEASE_CHECKLIST.md) for validated
blockers and pending device checks. The public repository was recreated from a clean history with a single root
commit; the reachable tree and history no longer contain the historical Google
credential, but that credential still requires revocation in Google Cloud
(manual owner action). The
`SGIENC03` format uses a 96-bit per-write prefix and authenticated backup
inventories; see [`docs/SGIENC03_DESIGN.md`](docs/SGIENC03_DESIGN.md). Other
tracked limitations: no real-device `integration_test` suite runs in CI,
legacy Gist fallback remains for an explicitly empty channel URL, legacy v1/v2
ciphertext and plaintext v1 restore journals remain accepted for compatibility,
and the signed official channel is checked automatically on launch/resume as
documented in the privacy inventory. Finance XLSX import verifies real
decompressed sizes with a capped sink instead of trusting ZIP headers, the
update manifest requires the pinned official Android signing certificate, and
copied error diagnostics redact credentials, paths, search terms and
coordinates. Reporting something already tracked there is still welcome — the
tracker may be stale.
