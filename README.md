<p align="center">
  <img src="docs/images/banner.png" alt="SGI · Sistema de Gestión Integral — your offline-first, encrypted digital second brain" width="100%">
</p>

<h1 align="center">SGI · Sistema de Gestión Integral</h1>

<p align="center">
  <strong>Your personal data stays yours.</strong><br>
  An offline-first, encrypted second brain for tasks, projects, notes, diary, finances, health, learning and everyday life — local by design, with no account, no cloud and no tracking.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white" alt="Flutter 3.50.1">
  <img src="https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3.13+">
  <img src="https://img.shields.io/badge/version-8.0.3-2563EB" alt="Version 8.0.3">
  <img src="https://img.shields.io/badge/license-PolyForm%20Noncommercial%201.0.0-orange" alt="License: PolyForm Noncommercial 1.0.0 (source-available)">
  <img src="https://img.shields.io/badge/platform-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-lightgrey" alt="Supported platforms">
  <a href="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml"><img src="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <img src="https://img.shields.io/badge/tests-1%2C676%20passing-brightgreen" alt="1,676 automated tests">
  <img src="https://img.shields.io/badge/security-AES--256--GCM%20%C2%B7%20Ed25519%20%C2%B7%20fail--closed-blue" alt="AES-256-GCM, Ed25519 signatures and fail-closed storage">
  <a href="https://github.com/Sergiio12/SGI/releases/latest"><img src="https://img.shields.io/badge/%E2%AC%87%20Download-APK-2ea043?logo=android&logoColor=white" alt="Download APK from GitHub Releases"></a>
</p>

<p align="center">
  <strong>English</strong> · <a href="README.es.md">Español</a>
</p>

<p align="center">
  <a href="#-what-is-sgi"><strong>What is SGI?</strong></a> ·
  <a href="#-download-apk"><strong>Download APK</strong></a> ·
  <a href="#-screenshots"><strong>Screenshots</strong></a> ·
  <a href="#-features"><strong>Features</strong></a> ·
  <a href="#-privacy--security"><strong>Privacy &amp; Security</strong></a> ·
  <a href="#-architecture-at-a-glance"><strong>Architecture</strong></a> ·
  <a href="#-quick-start"><strong>Quick start</strong></a> ·
  <a href="#-documentation"><strong>Docs</strong></a> ·
  <a href="#-project-status--roadmap"><strong>Status</strong></a>
</p>

> [!IMPORTANT]
> **SGI is source-available, not OSI open source.** The code and documentation are published under [PolyForm Noncommercial 1.0.0](LICENSE): you may use, study, modify and redistribute them for non-commercial purposes with the required notices; commercial use requires written permission. Read [Licensing](docs/LICENSING.md) before reusing any part of the project.

> [!NOTE]
> **Independent project.** SGI is **not affiliated with Silicon Graphics International (HPE)** or any other company, organisation or app using the same acronym. «SGI» and «Sistema de Gestión Integral» are used as the project's own names; the licence grants no trademark rights.

> [!WARNING]
> **Beta software — use at your own risk.** SGI is still in **beta**. The developer is not liable for any loss of information or data, or for any improper use of the app. Keep your own backups. See the [Legal notice](docs/LEGAL_NOTICE.md) ([English](docs/LEGAL_NOTICE_EN.md)) and the [Binary terms](docs/EULA_BINARIOS.md) ([English](docs/EULA_BINARIOS_EN.md)) for the full terms.

## ✨ What is SGI?

**SGI (Sistema de Gestión Integral)** is a Flutter application built around one idea: **your personal data should stay yours — on your device, encrypted at rest and usable without an internet connection**.

Instead of combining a dozen cloud apps that each collect and sync your life, SGI brings **fifteen modules** into one consistent local-first second brain with a bilingual interface (English / Spanish), a coherent design system, optional OS reminders, encrypted backups and a signed update channel.

| SGI is | SGI is not |
|---|---|
| A local-first, encrypted personal organiser and knowledge base | A cloud service, social network or sync platform |
| Source-available under a non-commercial licence | OSI-approved open source |
| Multi-platform: Android, iOS, macOS, Windows and Linux | A telemetry, advertising or data-collection product |
| A single, independent project | Affiliated with Silicon Graphics International or any other "SGI" |

**At a glance**

- **Current version:** the current declaration is `8.0.3+1798138926` in `pubspec.yaml`. See [Versioning and releases](docs/VERSIONADO.md) and [CHANGELOG.md](CHANGELOG.md).
- **Primary targets:** Android and iOS, with desktop runners for macOS, Windows and Linux. A web shell exists in the repository, but Web is **not a supported target** while storage depends on `dart:io` and platform key storage.
- **Storage:** one encrypted JSON document per record, encrypted attachments, index, settings and daily plans under the app's private `brain/` directory. Every persisted file uses **AES-256-GCM** (`SGIENC03`) with a random 256-bit key kept in the platform secure store.
- **No accounts, no cloud, no telemetry:** no registration, no first-party backend, no analytics, no crash reporting, no advertising SDKs, no tracking and no cross-device sync. **No video player** is bundled either.
- **Languages:** English and Spanish for the UI, onboarding, help, screenshots tour and legal documents.
- **Quality:** 1,676 automated tests, 0 analyzer errors/warnings (367 informational deprecation notices for `package:flutter/material.dart`), an OSV dependency audit over 198 locked packages (Pub + npm) and a repository-specific static-check suite in [`scripts/checks/`](scripts/checks/README.md).

## ⬇️ Download APK

SGI is distributed **only through this repository**. Signed, obfuscated APKs are published in the [GitHub Releases](https://github.com/Sergiio12/SGI/releases/latest) of this repository. Android is the only platform with prebuilt binaries; everything else is built from source.

| Device | Direct download | Requirements |
|---|---|---|
| **Modern Android phones (64-bit, recommended)** | [sgi-android-arm64-v8a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk.sha256) | Android 7.0+ (API 24), arm64-v8a |
| **Older 32-bit Android devices** | [sgi-android-armeabi-v7a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk.sha256) | Android 7.0+ (API 24), armeabi-v7a |
| **Emulators / x86_64 devices** | [sgi-android-x86_64.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk.sha256) | Android 7.0+ (API 24), x86_64 |

**Installation**

1. Download the APK for your device (or open the [latest release page](https://github.com/Sergiio12/SGI/releases/latest) for all assets, release notes, SBOM and `SHA256SUMS`).
2. Optional but recommended — verify the checksum before installing:

```bash
sha256sum -c sgi-android-arm64-v8a.apk.sha256
```

3. Open the APK on Android. If Android asks, allow installing unknown apps for your browser or file manager. The system installer always asks for your confirmation; SGI never installs anything silently.
4. Updates install over the previous version with the same signing key and keep your encrypted data.

**Verify the signature**

The official Android signing certificate SHA-256 is:

```text
fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed
```

Check any downloaded APK with `apksigner verify --print-certs sgi-android-arm64-v8a.apk`. The app also pins this certificate in its signed update manifest validator, so a manifest declaring a different signer is rejected before anything is downloaded. See [Authenticity](docs/AUTHENTICITY.md) for signing, provenance and update verification details.

## 📸 Screenshots

<p align="center">
  <img src="docs/images/screenshots/dashboard.png" width="170" alt="Dashboard">
  <img src="docs/images/screenshots/tasks.png" width="170" alt="Tasks">
  <img src="docs/images/screenshots/calendar.png" width="170" alt="Calendar">
  <img src="docs/images/screenshots/finance.png" width="170" alt="Finance">
</p>
<p align="center">
  <img src="docs/images/screenshots/projects.png" width="170" alt="Projects">
  <img src="docs/images/screenshots/notes.png" width="170" alt="Notes">
  <img src="docs/images/screenshots/trips.png" width="170" alt="Trips">
  <img src="docs/images/screenshots/medications.png" width="170" alt="Medications">
</p>

<p align="center"><em>Real renders of the app with demonstration data — no real user records. The in-app <strong>Help → Guided tour</strong> includes all fifteen modules and Settings.</em></p>

## 🧩 Features

### Plan and organise

| Module | What it does |
|---|---|
| **Dashboard & daily planning** | Greeting and profile, daily intention and reflection, planned tasks, scheduled time blocks, module summary cards, weekly calendar strip and configurable dashboard sections that can be shown, hidden or reordered. |
| **Tasks & agenda** | Priorities, statuses, due dates with optional time, local reminders, subtasks, recurring rules, project/note/goal links, tags and card colour. List and agenda views (day / week / month), batch actions, undo and a natural-language quick capture: `Call the manager tomorrow at 18:30 #work !high @launch`. |
| **Calendar** | Month, week, day and upcoming-agenda views with configurable event types, all-day or timed events, reminders, drag/long-press creation and optional public holidays via Nager.Date for the selected country and, in Spain, autonomous community. |
| **Projects & goals** | Project status, priority, dates, progress, milestones and linked tasks; measurable monthly, quarterly or yearly goals with pacing. Three built-in project templates create a project and its initial tasks as one recoverable transaction. |

### Capture, write and reflect

| Module | What it does |
|---|---|
| **Inbox & notes** | Signed developer announcements cached for offline reading; rich notes with notebooks, tags, favourites, encrypted attachments, batch actions and links to tasks, projects and goals. |
| **Diary** | Dated entries with mood, rating, writing templates, tags and attachments; export to PDF, Markdown or JSON with a plaintext warning and best-effort temporary cleanup. |
| **Global search** | Searches tasks, projects, goals, notes, diary, events, books, media, trips, parking, medications, gym, finance and more with `type:`, `tag:`, `status:`, linked-item and date operators. The corpus is built in memory; up to 10 recent queries are stored encrypted. |
| **Quick capture** | The `+` action parses one-line natural-language tasks (dates, times, priority, tags and project) and offers direct entry points to notes, projects, goals, diary, finance and trips. |

### Money and everyday life

| Module | What it does |
|---|---|
| **Finance** | Income and expenses with integer-cent money, categories, monthly budgets with per-category limits, recurring transactions, assets and estimated patrimony with a 12-month history. Export a filtered selection or all transactions to XLSX; import CSV/XLSX locally with preview, skipped-row counts, automatic categories and atomic rollback on failure. |
| **Trips & parking** | Plan trips with destinations, dates, status, cover images and coordinates; save a parked location with an optional encrypted photo. Maps use OpenStreetMap tiles when you open them. |
| **Books, TV & movies, games** | Personal libraries with statuses, ratings, tags, notes and covers. Search books via Open Library (default) or Google Books; series via TVmaze, movies via IMDb suggestions (default) or TMDB with your own key; games via CheapShark (default) or RAWG with your own key. Manual registration works offline. |
| **Medications & gym** | Medication plans with multiple daily times and weekdays, daily check-off, repeat recent intakes and pause without losing history; gym workouts with exercises, sets, repetitions and weight, copied sessions, progress views and personal records. Both are local-only. |

### Make it yours

- **Design and accessibility:** light, dark and system themes, accent colours, dynamic colour where supported, corner radius, animation speed, OLED black, reduced transparency, compact mode, reduced motion, font scaling, haptics, contrast-checked palette, screen-reader labels and 48 px touch targets.
- **Navigation:** reorder or hide destinations, choose the start tab or resume the last tab, configure the bottom bar and the resizable desktop sidebar.
- **Regional:** language (English / Spanish), country/region, first day of week, date format, 24-hour clock, currency, symbol position and decimal places.
- **Notifications:** local reminders for tasks, events and due items, daily summary, quiet hours and an optional portable-backup reminder 30 days after a successful export. Android uses exact alarms when access is granted and falls back to inexact alarms otherwise; iOS respects its pending-notification budget.
- **Help & About:** searchable FAQ, onboarding tour with real screenshots, diagnostics copy helper, support email draft, licence viewer, third-party licence browser, provenance fingerprint and the bundled legal documents.

## 🔐 Privacy & Security

### What leaves your device?

| When | Data | Where it goes |
|---|---|---|
| **Automatic** — launch, resume, opening the inbox | Read-only GET of public files (`notifications.json`, `announcement.json`, `update-manifest.json`, `app-config.json`) and public commit metadata | GitHub or the HTTPS channel you configure. No record content; only your IP address and standard HTTP metadata, with a generic `SGI` user agent. |
| **On demand** — only when you use a feature | Search text, coordinates, country/year, title, language, page/cover IDs or map tile coordinates | The third-party provider you selected: OpenStreetMap/Nominatim or Google Places/Geocoding, OpenStreetMap tiles, Nager.Date, TVmaze, IMDb, TMDB, CheapShark, RAWG, Open Library, Google Books, Wikipedia/Wikimedia Commons, Google Custom Search or Google Maps. Optional API keys stay encrypted on the device. |
| **Explicit user action** — copy diagnostics or send a support email | The text you write plus public build metadata (version, build, package, platform/OS version, commit, fingerprint, `SGI-AUTH-1` code) and, for an error report, the sanitized error and stack kept in memory | Only you decide to copy it or send it from your own email app. Copied diagnostics redact local paths, credentials, Bearer tokens, search terms, addresses and coordinates. |
| **Never** | Your tasks, notes, diary, finance records, health data, attachments, settings or backups | No first-party server exists. No analytics, advertising, telemetry or tracking SDKs; no crash reporting. |

### How your data is protected

- **Authenticated encryption at rest:** every persisted document, attachment, index, setting, daily plan, backup and trash file is encrypted with **AES-256-GCM** in 64 KiB blocks. `SGIENC03` binds each ciphertext to its storage-relative path through associated data and uses a fresh random 96-bit prefix per write; legacy `SGIENC01`/`SGIENC02` files are migrated on startup without writing plaintext to disk.
- **Fail-closed key handling:** the random 256-bit data key lives in platform secure storage (`flutter_secure_storage`; iOS Keychain `unlocked_this_device`, non-synchronisable). If ciphertext exists but the key is missing or unreadable, SGI refuses to invent a new key or show an empty store; it offers recovery from a backup instead. Damaged ciphertext is preserved, never rewritten as plaintext.
- **App lock:** optional PIN (salted PBKDF2-HMAC-SHA256 verifier in secure storage with persisted exponential lockout) and optional OS biometrics protect the interface. The PIN does not derive the encryption key. Android screen protection (`FLAG_SECURE`) is optional and off by default.
- **Backups you control:** encrypted internal backups for the same installation (up to 7, 256 MiB budget), passphrase-protected portable backups (PBKDF2-HMAC-SHA256 with 600,000 iterations + AES-256-GCM, authenticated v3 inventory and manifest MAC, portable ZIP limits of 128 MiB compressed/expanded, 65 MiB per entry and 10,000 entries), and explicit **readable** exports with a plaintext warning. The readable ZIP export excludes attachments, settings/API keys, trash and backups; it is unencrypted by design and temporary copies are cleaned best-effort.
- **Import hardening:** Finance CSV/XLSX import is local and capped at 8 MiB, 5,000 rows and 4,096 ZIP entries. For XLSX, every ZIP entry is inflated into a capped sink and its real size must match the declared size before Excel decoding, rejecting forged ZIP headers (zip bombs) and symbolic links; the actual expanded total is bounded to 64 MiB. Imports preview valid/skipped rows and persist atomically with rollback.
- **Network:** all network requests made by the app itself use **HTTPS** (enforced centrally in `SgiHttp` and in the image cache), with explicit timeouts, bounded JSON bodies, 64 KiB error previews and cancellation of oversized streams. Hosts are documented and checked against the privacy inventory; user-opened external links are restricted to `http`, `https` and `mailto`. Android sets `usesCleartextTraffic="false"` and `allowBackup="false"` with explicit cloud/device-transfer exclusions.
- **Verified updates:** the signed update manifest is validated with an embedded Ed25519 public key, monotonic serial anti-replay and schema/URL/version checks, and must declare the **pinned official Android signing certificate**. Downloaded APKs are verified in Dart and again natively in Kotlin (size, SHA-256, package `es.sgi.system`, `versionCode` and single signing certificate) before opening the system installer; nothing is installed silently and local data is never deleted.
- **Official channel:** notifications, announcements, update policy and remote maintenance/module control use Ed25519-signed envelopes with monotonic serials, encrypted cached copies re-verified on load, and a 72-hour stale-cache ceiling for remote control. Without a configured trusted public key the app fails closed; only debug builds with an explicit define can opt into unsigned migration feeds.
- **Diagnostics and logs:** release builds keep a bounded in-memory error buffer only. Debug builds (or builds with `SGI_INTERNAL_DIAGNOSTICS=true`) may write a local rotated readable log; never in distributed releases. No diagnostics are sent automatically to any backend.
- **Supply chain:** dependencies are locked in `pubspec.lock`, scanned against OSV (Pub and npm), tracked with a CycloneDX SBOM, and source files carry SPDX headers. CI actions are pinned by commit SHA and checkouts do not persist credentials.

Read the full [Privacy Policy](docs/PRIVACY_POLICY.md) ([English](docs/PRIVACY_POLICY_EN.md)), the technical [Privacy Data Inventory](docs/PRIVACY_DATA_INVENTORY.md) and the [Security Model](docs/SECURITY_MODEL.md). The legal documents are bundled in the app from the repository's `docs/` files (Spanish originals with courtesy English translations): **Settings → About → Legal** renders them offline with formatted Markdown and a direct **View in repository** link to the exact GitHub file.

### Updates and the signed channel

- **Official channel:** by default SGI reads signed files from `Sergiio12/SGI` on GitHub; you can set your own HTTPS channel in **Settings → Notifications**. Changing the channel clears cached feeds and serials.
- **Remote control:** `app-config.json` can enable a maintenance screen or disable individual modules (the dashboard always remains available).
- **Policies:** `update-manifest.json` supports `optional`, `recommended` (24-hour grace window) and `mandatory` policies, minimum supported builds, revoked builds and `mandatoryFrom` deadlines. The manifest applies to Android; iOS and desktop are not gated by it.
- **Reminders:** all reminders are local notifications scheduled by the OS. Android may use inexact alarms when exact-alarm access is not granted. **Do not rely on SGI reminders for critical, medical or emergency matters.**

### Permissions

All permissions are optional and requested in context: `INTERNET` · `POST_NOTIFICATIONS` · `SCHEDULE_EXACT_ALARM` · `RECEIVE_BOOT_COMPLETED` · `VIBRATE` · `USE_BIOMETRIC` · `ACCESS_FINE_LOCATION` · `ACCESS_COARSE_LOCATION` · `REQUEST_INSTALL_PACKAGES` (only to open the installer for a verified update; Android 8+ asks you to allow installing unknown apps). The system file/photo picker is used for selected attachments and backups. SGI does not read or write the OS calendar. Plugins may add the legacy `USE_FINGERPRINT` permission and the app's own non-exported dynamic-receiver permission to the merged manifest; see [Privacy Data Inventory](docs/PRIVACY_DATA_INVENTORY.md).

## 🏗️ Architecture at a glance

```text
Flutter screens & widgets  (Material 3, custom theme tokens)
          │ user actions
          ▼
ChangeNotifier providers   (state, derived views, debounced saves)
          │ IStorageService
          ▼
FileStorageService / StorageEngine / BackupManager / SecureDataCipher
          │ AES-256-GCM (SGIENC03, path-bound AAD) before writing
          ▼
Private app storage: brain/{documents, attachments, metadata, backups, trash, temp}
          │
          ├── Platform secure storage (256-bit data key, PIN verifier)
          ├── Signed official channel (Ed25519, monotonic serials, encrypted cache)
          └── Local notifications · optional HTTPS providers · system pickers
```

- **Entry points:** `lib/main.dart`, `lib/app_bootstrap.dart`, `lib/app.dart`, `lib/providers/`.
- **Layers:** models in `lib/models/`, UI in `lib/screen/` and `lib/widgets/`, the layered Finance feature in `lib/features/finance/`, shared services in `lib/services/` and utilities in `lib/utils/`.
- **Persistence:** one JSON document per record, encrypted settings, metadata index, per-day planner files, encrypted attachments and encrypted backups. A recoverable restore transaction stages, authenticates and swaps managed directories only after the new tree is complete. Desktop runners enforce a single instance.
- **Exports & imports:** readable ZIP export runs in an isolate; Finance CSV/XLSX parsing is pure Dart and writes atomically with rollback.
- **Repository layout:** `lib/` app source, `test/` 1,676 automated tests, `test/stress/` and `tool/` helpers, `docs/` legal, functional, security and release documentation, `scripts/` release/version/provenance tools, `scripts/checks/` static checks, `assets/` fonts/help/changelog, `android/`, `ios/`, `macos/`, `linux/`, `windows/` native runners, `.github/workflows/` CI.

See [Architecture](docs/ARCHITECTURE.md), [Code map](docs/CODE_MAP.md) and [Decisions](docs/DECISIONS.md) for details.

## ⚡ Quick start

### Requirements

- **Flutter 3.50.1** (pinned in `.fvmrc` and all CI workflows)
- **Dart 3.13+** (bundled with Flutter 3.50.1; see `pubspec.lock`)
- **Node 26** and **Python 3** for the repository static checks
- **Android SDK** (for Android builds) with a JDK supported by the pinned Gradle/AGP toolchain

### Run locally

```bash
git clone https://github.com/Sergiio12/SGI.git
cd SGI
flutter pub get
flutter gen-l10n
flutter run
```

### Test and static checks

```bash
# Repository-specific static checks (no Flutter SDK required; Node 26 + Python 3)
npm ci --prefix scripts/checks --no-audit --no-fund   # optional tree-sitter parser
bash scripts/checks/run_all.sh

# Flutter checks
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test --coverage
```

The static suite includes secret scanning (tree and reachable history), network-host allowlist, permission-disclosure checks, backup/ZIP limits, storage fail-closed checks, atomic replacement, ARB/localization audit, documentation-link checks, SPDX headers, architecture boundaries and more. See [Testing](docs/TESTING.md), [Contributing](CONTRIBUTING.md) and the [static checks](scripts/checks/README.md).

### Release builds (direct APK)

```bash
# Signed, obfuscated Android APKs (split per ABI) for GitHub Releases
bash scripts/build_release_apk.sh
```

The script injects `SGI_BUILD_COMMIT` and `SGI_BUILD_VERSION`, writes versioned APKs to `dist/`, generates the CycloneDX SBOM and `build/SHA256SUMS`, and keeps Dart symbols out of Git. Signing secrets are never committed; see [Versioning and releases](docs/VERSIONADO.md) and the [Release checklist](docs/RELEASE_CHECKLIST.md).

## 📚 Documentation

| Start here | What you will find |
|---|---|
| [Documentation index](docs/README.md) | The complete map of all documents |
| [Functional guide](docs/FUNCTIONAL_GUIDE.md) | Every module, settings screen, limit and behaviour |
| [Finance module](docs/FINANCE_MODULE.md) | Money model, budgets, recurring rules, import/export and tests |
| [Architecture](docs/ARCHITECTURE.md) · [Code map](docs/CODE_MAP.md) · [Decisions](docs/DECISIONS.md) | How the app is built and where each responsibility lives |
| [Security model](docs/SECURITY_MODEL.md) · [SGIENC03 design](docs/SGIENC03_DESIGN.md) | Threat model, crypto formats, keys, backups and residual risks |
| [Privacy data inventory](docs/PRIVACY_DATA_INVENTORY.md) | Every local file, host, permission and network flow |
| [Privacy Policy](docs/PRIVACY_POLICY.md) / [EN](docs/PRIVACY_POLICY_EN.md) · [Legal Notice](docs/LEGAL_NOTICE.md) / [EN](docs/LEGAL_NOTICE_EN.md) · [Binary terms](docs/EULA_BINARIOS.md) / [EN](docs/EULA_BINARIOS_EN.md) | The legal texts bundled in the app (Spanish originals; English courtesy translations; v2.2, 24 December 2026) |
| [Licensing](docs/LICENSING.md) · [Provenance](docs/PROVENANCE.md) · [Changelog](CHANGELOG.md) | PolyForm Noncommercial 1.0.0, third-party notices, authorship fingerprint and release history |
| [Provider terms review](docs/PROVIDER_TERMS_REVIEW.md) · [Trademark review](docs/TRADEMARK_REVIEW.md) · [Legal review](docs/LEGAL_ES.md) | External-service obligations, name risk and open compliance actions |
| [Testing](docs/TESTING.md) · [Troubleshooting](docs/TROUBLESHOOTING.md) | Quality strategy, FAQ and recovery |
| [Release checklist](docs/RELEASE_CHECKLIST.md) · [Public release checklist](docs/PUBLIC_RELEASE_CHECKLIST.md) | Direct APK releases, device checks and repository publication |
| [Official notifications](docs/OFFICIAL_NOTIFICATIONS.md) · [Authenticity](docs/AUTHENTICITY.md) · [Versioning](docs/VERSIONADO.md) | Signed channel, anti-tampering and release process |

## 🧭 Project status and roadmap

SGI is in **beta** and actively developed as a source-available personal project. The current release line is **8.0.3**; signed Android APKs are published as assets in this repository's GitHub Releases (see [Download APK](#-download-apk)). This repository is the only official distribution channel, and the legal texts v2.2 are bundled in the app and repository.

**Not in scope right now:** user accounts, a first-party backend, cloud sync, a REST API, AI features, offline maps, native home-screen widgets (the Widgets settings page is a preview) and a supported Web build. The app is intentionally local-first instead.

The following items still require manual actions outside the source tree:

- publication of the signed official channel files (`channel/`) by the maintainer's private signing tooling (notifications, update policy and remote control remain inert until then);
- final real-device testing on the release checklist (installation, permissions, reminders, backups, restore, signed channel and direct APK update);
- review of provider terms (Wikimedia, IMDb, OpenStreetMap, TMDB) and trademark review of the name "SGI";
- external security housekeeping: revoke the historical Google Custom Search credential (see [Public release checklist](docs/PUBLIC_RELEASE_CHECKLIST.md)).

See [Release checklist](docs/RELEASE_CHECKLIST.md) for the complete list.

## 🤝 Contributing, support and security

- **Contributions:** read [CONTRIBUTING.md](CONTRIBUTING.md) (contribution licensing, checks and style) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
- **Support:** [SUPPORT.md](SUPPORT.md) and [Troubleshooting](docs/TROUBLESHOOTING.md); in-app **Help** has a searchable FAQ and guided tour.
- **Security:** report vulnerabilities privately as described in [SECURITY.md](SECURITY.md). Never post exploit details, personal records, backup passphrases or API keys in a public issue.

## 📄 Licence and acknowledgements

- **SGI code and documentation:** © 2026 Sergio Asensio Rodríguez — [PolyForm Noncommercial 1.0.0](LICENSE) (**source-available, not OSI open source**). Commercial use requires written permission. See [NOTICE](NOTICE), [AUTHORS](AUTHORS) and [Licensing](docs/LICENSING.md).
- **Bundled fonts:** Inter, Roboto, Nunito, Lora and Poppins under the SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- **Third-party packages:** every dependency licence is available offline in **Settings → About → Third-party licenses**.
- **Data providers:** TVmaze (CC BY-SA attribution), TMDB (where enabled), OpenStreetMap contributors (© OpenStreetMap contributors) and the other providers listed in the [privacy inventory](docs/PRIVACY_DATA_INVENTORY.md).
- **Trademarks:** all third-party names and marks belong to their respective owners. SGI is not affiliated with Silicon Graphics International (HPE) or any other organisation using the same acronym.
