# Changelog

SGI uses **Semantic Versioning** and monotonic numeric build numbers. The release notes shown in the app live in [`assets/changelog.json`](assets/changelog.json) (written by `scripts/generate_changelog.py`); GitHub Releases carry the same text and the signed artifacts.

See [Versioning and releases](docs/VERSIONADO.md) for the tag/build procedure.

## 8.0.3 — 24 December 2026

Security, legal and documentation update for version 8.0.3 (`pubspec.yaml` = `8.0.3+1798138926`), distributed as signed direct APKs through this repository's GitHub Releases. No data-model or storage-format migration is required over 8.0.2.

### Security and privacy
- **Pinned Android signing certificate:** `UpdatePolicyService.officialSignerSha256` requires the official release certificate (`fd0e402e…deed`) in the signed update manifest before any download; rotating the certificate requires shipping a new app build with the new fingerprint.
- **Central HTTPS and bounded downloads:** `SgiHttp` rejects non-HTTPS URLs, caps error previews at 64 KiB and cancels oversized streams instead of draining them; the remote image cache also requires HTTPS and cancels excessive responses.
- **Hardened XLSX import:** every ZIP entry is inflated into a capped sink and must match its declared size before decoding, rejecting forged headers (zip bombs) and symlinks while keeping the 64 MiB / 4,096-entry / 5,000-row limits.
- **Cleaner diagnostics:** copied error reports also redact search terms, addresses and coordinates (`q`, `query`, `search`, `gsrsearch`, `text`, `address`, `latlng`).
- **Supply chain and CI:** OSV dependency scanning covers both `pubspec.lock` and the npm lockfile of `scripts/checks` (198 packages); all GitHub Actions checkouts set `persist-credentials: false`.

### Legal and documentation
- **Legal texts v2.2 (24-12-2026):** Privacy Policy, Legal Notice and Official Binary Terms (ES, with courtesy EN translations and Spanish prevailing) clarify local diagnostics and the debug-only log, support email and the technical draft details, HTTPS for app-initiated requests versus external links, and the pinned Android signing certificate; added explicit portable-backup data scope and Proton Mail support mailbox details.
- **Reworked in-app legal viewer:** renders the repository Markdown sources with headings, paragraphs, lists, emphasis, inline code, tappable links and readable table cards instead of showing raw Markdown symbols. It loads the matching Spanish or courtesy English `docs/` assets shipped in the repository and adds a direct **View in repository** action to the exact GitHub file; About subtitles now show v2.2.
- **Documentation refresh:** functional guide (including security guidance for testers), security model, authenticity, privacy inventory, finance module, decisions, testing, licensing, versioning, provider terms, checklists and bilingual READMEs aligned with the code and v2.2 texts.

### Fixed
- Removed the residual ZIP-header trust issue in Finance XLSX import and the stale v2.1 legal labels/subtitles in Settings → About → Legal.
- Added regression tests for forged XLSX headers, non-HTTPS URL rejection, pinned update certificate, diagnostics redaction and the legal Markdown viewer (1,676 tests green).

## 8.0.2 — 23 December 2026

Changes prepared after the 8.0.0 tag for version 8.0.2 (`pubspec.yaml` = `8.0.2+1798059812`), distributed as signed direct APKs through this repository's GitHub Releases. This build replaces the short-lived 8.0.1 release (tag withdrawn) and includes its changes:

### Added
- **Renewed app icon** (brain + circuit) across Android launcher, adaptive and monochrome icons, notifications, splash, iOS, macOS, Windows and web icons.
- **Third-party licence browser:** searchable list grouped by section, package/font detail view with identified licence types, copy-all button and offline loading from the app's licence registry.
- **Offline legal documents v2.1:** Privacy Policy (ES/EN), Legal Notice and Official Binary Terms, bundled in the app and linked from **Settings → About → Legal**. The texts keep only the author's name and contact email, with no address, location or store references.
- **Readable ZIP export** in Data management: explicit plaintext warning, active documents + daily plans + `manifest.json`, excludes attachments/settings/keys/trash/backups, 128 MiB limit, staging cleanup and managed temporary prefixes.
- **Finance CSV/XLSX import:** local parser with ES/EN headers, 8 MiB/5,000-row limits, XLSX ZIP preflight (64 MiB declared expanded, 4,096 entries), valid/skipped confirmation, automatic categories, atomic save with rollback and reuse of the previous month's budget as an editable draft.
- **Portable backup reminder:** encrypted record of the last portable export, 30-day warning in Data management and optional local 30-day reminder on a dedicated Android channel.
- **Documentation and release assets:** rewritten bilingual README with visual banner, real screenshots, direct APK download links and refreshed in-app help captures; `scripts/build_release_apk.sh` builds signed, obfuscated APKs per ABI for GitHub Releases.

### Security and privacy
- **Key-recovery journal:** restore writes a fingerprinted commit intent before replacing the platform data key; startup only completes the swap when the installed key matches and otherwise keeps the old store readable.
- **Bounded HTTP handling:** oversized or endless error bodies are cancelled after a bounded prefix; declared/actual body limits cancel the stream instead of draining it.
- **Signed feed schema 1:** its unauthenticated serial is ignored; remote control and update manifest require authenticated schema 2 serials.
- **XLSX zip preflight:** entry count and declared expanded size are checked before decoding.
- **Finance & notes reliability:** category type changes and deletions check references in the trash; saving notebooks rolls back on persistence failure.
- **Android privacy defaults:** screenshot and app-switcher protection are opt-in (off by default) with a one-time migration.
- **Settings touch target:** option rows restore the 48 px minimum target.
- **Direct APK updates:** `REQUEST_INSTALL_PACKAGES` and Android 8+ unknown-apps permission flow; the app verifies size, SHA-256, package, versionCode and certificate before opening the system installer.
- **Direct distribution only:** the store publication path, store update SDK dependency and related scripts/checks were removed; signed APKs are published only in this repository's GitHub Releases.

### Changed
- Redesigned Settings, About and several detail screens (tasks, goals, projects, events, notes, trips) with grouped cards, tinted icons and consistent spacing.
- New public-profile-friendly licence and external-licence viewers; diagnostics copy helper and support footer in About.
- Documentation thoroughly updated: functional guide, architecture, security model, privacy inventory, testing, release checklists and a rewritten bilingual README. Removed obsolete internal drafts and unused historical onboarding/reference material.
- Changelog for 8.0.2 recorded in `assets/changelog.json`; `CHANGELOG.md` aligned with the release.
- CI Windows build installs `unzip` on the runner so Flutter setup no longer fails.

### Fixed
- CSV amount test now quotes `"12,50"` as required by RFC 4180; malformed amounts and negative incomes are rejected instead of rewritten.
- Recurrence tests pass the scheduled time in `from`, matching the engine convention used by date-only task reminders.
- Duplicate header validation in `SecureDataCipher` extracted into `_parseEnvelope()`; intra-file duplication is back below the 1,700-line gate (1,679).
- 1,670 automated tests passing; `flutter analyze --no-fatal-infos` exits 0 with informational `material.dart` deprecation notices only.

## 8.0.0 — 16 December 2026

Signed official channel and remote app control (maintenance and module disabling), signed update policy with a 24-hour grace period for optional/recommended updates, medication plans with multiple daily times and weekdays, bulk actions and trash recovery improvements, stronger HTTP/host disclosure, finance budget limits and recurring/patrimony calculations, and persisted encrypted search recents. Exact per-release notes are in [`assets/changelog.json`](assets/changelog.json).

## 7.1.0 — 10 December 2026 (historical)

Statistics screens rebuilt around icon, value and progress tiles with extra states, ratios and averages; official announcement feed with encrypted cache and offline mode; medication plans with several daily doses; gym records; holiday filtering by autonomous community; configurable navigation labels, resume-last-tab and compact list headers; and a corrected message stack.

## Historical releases

The full history is available from the Git tags and GitHub Releases. No separate hand-maintained list is kept here to avoid contradicting the generated changelog.
