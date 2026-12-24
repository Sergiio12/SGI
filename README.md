<p align="center">
  <img src="docs/images/banner.png" alt="SGI · Sistema de Gestión Integral — your offline-first, encrypted digital second brain" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white" alt="Flutter 3.50.1">
  <img src="https://img.shields.io/badge/Dart-3.13%2B-0175C2?logo=dart&logoColor=white" alt="Dart 3.13+">
  <img src="https://img.shields.io/badge/license-PolyForm%20Noncommercial%201.0.0-orange" alt="License: PolyForm Noncommercial 1.0.0 (source-available)">
  <img src="https://img.shields.io/badge/platform-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux-lightgrey" alt="Supported platforms">
  <a href="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml"><img src="https://github.com/Sergiio12/SGI/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <img src="https://img.shields.io/badge/state-offline--first%20%C2%B7%20encrypted%20%C2%B7%20local-success" alt="Offline-first, encrypted, local">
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
  <a href="#-quick-start"><strong>Quick start</strong></a> ·
  <a href="#-documentation"><strong>Docs</strong></a>
</p>

> **SGI is a personal, free, offline-first organiser and knowledge base: tasks, projects, goals, notes, diary, finances, calendar, trips, parking, books, media, games, medications and gym — all encrypted on your device, with no account, no analytics and no ads.**
>
> **Source-available, not OSI open source.** The code is published under [PolyForm Noncommercial 1.0.0](LICENSE): non-commercial use, study, modification and distribution are allowed with the required notices; commercial use needs written permission. Read [Licensing](docs/LICENSING.md) before reusing the code.
>
> **Independent project.** SGI is **not affiliated with Silicon Graphics International (HPE)** or any other company using the same acronym. «SGI» and «Sistema de Gestión Integral» are used as the project's own names.

## ⬇️ Download APK

SGI is distributed **only through this repository**. Signed, obfuscated APKs are attached to the [GitHub Releases](https://github.com/Sergiio12/SGI/releases/latest) of this repository:

| Device | Direct download | Requirements |
|---|---|---|
| **Modern Android phones (64-bit, recommended)** | [sgi-android-arm64-v8a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-arm64-v8a.apk.sha256) | Android 7.0+ (API 24), arm64-v8a |
| **Older 32-bit Android devices** | [sgi-android-armeabi-v7a.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-armeabi-v7a.apk.sha256) | Android 7.0+ (API 24), armeabi-v7a |
| **Emulators / x86_64 devices** | [sgi-android-x86_64.apk](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk) · [SHA-256](https://github.com/Sergiio12/SGI/releases/latest/download/sgi-android-x86_64.apk.sha256) | Android 7.0+ (API 24), x86_64 |

1. Download the APK for your device (or open the [latest release page](https://github.com/Sergiio12/SGI/releases/latest) for all assets and release notes).
2. Optional but recommended — verify the checksum:

```bash
sha256sum -c sgi-android-arm64-v8a.apk.sha256
```
3. Open the APK on Android. If Android asks, allow installing unknown apps for your browser or file manager.
4. Updates are installed over the previous version with the same signing key and keep your encrypted data. The signing certificate SHA-256 is `fd0e402e72acae31a1e7683a327107888865aee84b6c1670afd073e67f35deed` (check with `apksigner verify --print-certs`).

iOS, macOS, Windows and Linux can be built from source; only Android APKs are published as prebuilt downloads.

## ✨ What is SGI?

**SGI (Sistema de Gestión Integral)** is a Flutter application built around one idea: your personal data should stay **yours, on your device, encrypted at rest and usable without an internet connection**.

Instead of juggling a dozen cloud apps that each collect and sync your life, SGI brings fifteen modules into a single local-first second brain with bilingual UI (English / Spanish), a consistent design system, optional OS reminders, encrypted backups and a signed update channel.

| SGI is | SGI is not |
|---|---|
| A local-first, encrypted personal organiser and knowledge base | A cloud service, social network or sync platform |
| Source-available under a noncommercial licence | OSI-approved open source |
| Multi-platform: Android, iOS, macOS, Windows and Linux | A telemetry, advertising or data-collection product |
| A single, independent project | Affiliated with Silicon Graphics International or any other "SGI" |

- **Storage:** AES-256-GCM authenticated encryption (`SGIENC03`) with the random 256-bit key in the platform secure store.
- **Primary targets:** Android and iOS, with desktop runners for macOS, Windows and Linux. A web shell exists in the repository but Web is **not a supported target** while storage depends on `dart:io` and platform key storage.
- **Current version:** `8.0.3+1798138926` in `pubspec.yaml`. See [Versioning and releases](docs/VERSIONADO.md).
- **Languages:** English and Spanish for the UI, onboarding, help and legal documents.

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

## 🚀 Highlights

- 🔐 **Encrypted by design** — every persisted document, attachment, index and backup is encrypted with AES-256-GCM; new files use the `SGIENC03` format with path-bound associated data. Damaged ciphertext is preserved, never rewritten as plaintext; a missing key fails closed instead of silently generating a new one.
- 📴 **Offline-first** — record management, search and settings work without a network connection. External calls happen only when you use an online feature, plus the signed official channel checks described below.
- 🛡️ **No accounts, no tracking** — no registration, no first-party backend, no analytics, no crash reporting, no advertising SDKs and no cross-device sync.
- 💾 **Backups you control** — encrypted internal backups (up to 7, 256 MiB budget, same installation), passphrase-protected portable backups (PBKDF2-HMAC-SHA256 600,000 iterations + AES-GCM, v3 authenticated inventory), and explicit readable exports (PDF, Markdown, JSON, XLSX, ZIP) with a plaintext warning.
- 🔏 **Verified official channel** — signed notifications, announcements, remote maintenance/module control and update policy (Ed25519, monotonic serials, encrypted cache). Android APK builds verify downloaded updates (size, SHA-256, package, version, certificate) before opening the system installer and ask for unknown-apps permission when Android requires it.
- 📊 **Serious Finance module** — integer-cent money model, categories, monthly budgets with per-category limits, recurring transactions, assets and patrimony estimates, XLSX export and local CSV/XLSX import with preview and rollback-safe persistence.
- 🌍 **Bilingual and accessible** — English/Spanish ARB localization, theme and accent options, reduced motion, font scaling, contrast-checked palette, screen-reader labels and 48 px touch targets.
- 🧾 **Transparent provenance and licensing** — per-file SPDX headers, embedded SHA-256 authorship fingerprint, offline verification script, CycloneDX SBOM in CI, and an in-app licence viewer for SGI's own licence and every third-party package and font.
- ⚖️ **Clear legal documents** — [Privacy Policy](docs/PRIVACY_POLICY.md) ([EN](docs/PRIVACY_POLICY_EN.md)), [Legal Notice](docs/LEGAL_NOTICE.md) and [Terms of Use for the official binary](docs/EULA_BINARIOS.md) are bundled in the app and readable offline from **Settings → About → Legal**.

## 🧩 Features

### Organise your day

| Module | What it does |
|---|---|
| **Dashboard** | Personal greeting, daily intention and reflection, planned tasks, module summary cards and quick access to every area. Sections can be shown, hidden and reordered. |
| **Tasks & agenda** | Priorities, statuses, due dates with optional time, reminders, subtasks, recurring rules, project/note/goal links and colour. List and agenda views (day / week / month) plus a natural-language quick capture: `Call the manager tomorrow at 18:30 #work !high @launch`. |
| **Calendar** | Month grid with local events, active tasks and project deadlines; switch between month, week, day and upcoming agenda. Optional public holidays via Nager.Date for the selected country and, in Spain, autonomous community. |
| **Projects & goals** | Track project tasks and progress plus measurable monthly, quarterly or yearly goals. Three built-in project templates create a project and initial tasks as one recoverable transaction. |

### Think, write and plan

| Module | What it does |
|---|---|
| **Inbox & notes** | Rich notes with notebooks, tags, favourites, attachments and links; the inbox shows signed developer announcements cached for offline reading. |
| **Diary** | Daily entries with mood/rating, templates and attachments; export entries to PDF, Markdown or JSON. |
| **Global search** | Searches tasks, projects, notes, goals, diary, events, books, media, trips, parking, medications, gym and finance with type/status/tag/link/date operators. The text corpus is built in memory; up to 10 recent queries are stored encrypted. |

### Money and life

| Module | What it does |
|---|---|
| **Finance** | Income and expenses, categories, monthly budgets with optional per-category limits, recurring transactions, assets and estimated patrimony. Budget card highlights overspent categories and can reuse the previous month's budget. Export the selected month or all transactions to XLSX; import CSV/XLSX locally with confirmation, skipped-row counts, automatic categories and atomic rollback on failure. |
| **Trips & parking** | Plan trips, destinations and cover images; save a parked location with optional encrypted photo. Optional maps use OpenStreetMap tiles. |
| **Books, TV & movies, games** | Personal libraries with statuses, ratings, tags and covers. Book search via Open Library (default) or Google Books; series via TVmaze, movies via IMDb suggestions (default) or TMDB with your own key; games via CheapShark (default) or RAWG with your own key. Manual registration works offline. |
| **Medications & gym** | Medication plans with multiple daily times and weekdays, daily dose check-off, repeat recent intakes and pause without deleting history; gym workouts with exercises, copied sessions, personal weight records and progress views. Both are local-only. |

### Make it yours

- **Design:** light, dark and system themes, accent colours, dynamic colour, corner radius, animation speed, OLED black, reduced transparency, compact mode and reduced motion.
- **Navigation:** reorder destinations, choose the start tab or restore the last tab, configure the bottom bar or the resizable desktop sidebar.
- **Regional:** language (English / Spanish), country/region, first day of week, date format, 24-hour clock, currency and symbol position.
- **Notifications:** local reminders for tasks, events, daily summary and the optional portable-backup reminder (30 days after a successful export); quiet hours, Android exact-alarm access when available.
- **Help & About:** searchable FAQ, quick start and guided tour with real screenshots; About shows version, platform, build, commit, provenance fingerprint and support diagnostics, plus quick access to SGI's licence, third-party licences and the legal documents.

## 🔐 Privacy & Security

### What leaves your device?

| When | Data | Where it goes |
|---|---|---|
| **Automatic** — launch, resume, opening the inbox | Read-only GET of public files (`notifications.json`, `announcement.json`, `update-manifest.json`, `app-config.json`) and public commits | GitHub (or the HTTPS channel you configure). No record content, only your IP and standard HTTP metadata; a generic `SGI` user agent is used. |
| **On demand** — only when you use the feature | Search text, coordinates, country/year, title, language, page/cover IDs or map tile coordinates | The third-party provider you selected: OpenStreetMap/Nominatim or Google Places/Geocoding, OpenStreetMap tiles, Nager.Date, TVmaze, IMDb, TMDB, CheapShark, RAWG, Open Library, Google Books, Wikipedia/Wikimedia Commons, Google Custom Search or Google Maps. Your own optional API keys stay encrypted on the device. |
| **Never** | Your tasks, notes, diary, finance records, health data, attachments, settings or backups | No first-party server exists. No analytics, ads, telemetry or tracking SDKs. |

- **Encryption at rest:** AES-256-GCM in authenticated 64 KiB blocks. `SGIENC03` binds each ciphertext to its storage-relative path with a random 96-bit prefix; legacy `SGIENC01`/`SGIENC02` files are migrated on startup.
- **Key storage:** random 256-bit data key in platform secure storage (`flutter_secure_storage`); iOS Keychain uses `unlocked_this_device`, non-synchronisable.
- **App lock:** optional PIN and biometrics protect the interface; the PIN does not derive the encryption key. Android screen-protection is optional and off by default.
- **Backups:** internal encrypted backups (up to 7, 256 MiB), portable encrypted backups with a ≥12-character passphrase, and a readable ZIP export that excludes attachments, settings/API keys, trash and backups.
- **Import hardening:** CSV/XLSX imports are local, capped at 8 MiB, 5,000 rows and a preflight ZIP check (64 MiB expanded, 4,096 entries), and save atomically with rollback.
- **Network:** all external connections use HTTPS; `usesCleartextTraffic="false"`; Android `allowBackup="false"` with explicit transfer exclusions.

Read the full [Privacy Policy](docs/PRIVACY_POLICY.md) ([English](docs/PRIVACY_POLICY_EN.md)), the technical [Privacy Data Inventory](docs/PRIVACY_DATA_INVENTORY.md) and the [Security Model](docs/SECURITY_MODEL.md).

### Notifications, updates and the signed channel

- **Official channel:** by default SGI reads signed files from `Sergiio12/SGI` on GitHub; you can set your own HTTPS channel in **Settings → Notifications**. Feeds are verified with an embedded Ed25519 public key, monotonic serials and schema checks, then cached encrypted for offline use.
- **Remote control:** `app-config.json` can enable a maintenance screen or disable individual modules (the dashboard always remains available). Cached verified state is kept for at most 72 hours on refresh failure.
- **Updates:** `update-manifest.json` supports optional, recommended (24-hour grace period) and mandatory policies, minimum builds, revocations and deadlines. Since SGI is distributed as direct APKs from this repository, downloaded updates are verified (size, SHA-256, package, `versionCode` and signing certificate); on Android 8+ the app asks for unknown-apps permission before opening the system installer. The app never installs silently and never deletes local data.
- **Reminders:** all reminders are local notifications scheduled by the OS. Android may use inexact alarms when exact-alarm access is not granted. Do not rely on them for critical or emergency matters.

### Permissions (all optional, requested in context)

`INTERNET` · `POST_NOTIFICATIONS` · `SCHEDULE_EXACT_ALARM` · `RECEIVE_BOOT_COMPLETED` · `VIBRATE` · `USE_BIOMETRIC` · `ACCESS_FINE_LOCATION` · `ACCESS_COARSE_LOCATION` · `REQUEST_INSTALL_PACKAGES` (only to open the installer for a verified update; Android 8+ asks you to allow installing unknown apps), plus the system file/photo picker for selected attachments. SGI does not read or write the OS calendar.

## 🏗️ Architecture at a glance

```text
Flutter screens & widgets  (Material 3, custom theme tokens)
          │ user actions
          ▼
ChangeNotifier providers   (state, derived views, debounced saves)
          │ IStorageService
          ▼
FileStorageService / StorageEngine / BackupManager / SecureDataCipher
          │ AES-256-GCM (SGIENC03) before writing
          ▼
Private app storage: brain/{documents, attachments, metadata, backups, trash, temp}
          │
          ├── Platform secure storage (256-bit data key, PIN verifier)
          └── Signed official channel (Ed25519) · local notifications · optional HTTPS APIs
```

- **Entry points:** `lib/main.dart`, `lib/app_bootstrap.dart`, `lib/app.dart`, `lib/providers/`.
- **Layers:** models in `lib/models/`, UI in `lib/screen/` and `lib/widgets/`, the layered Finance feature in `lib/features/finance/`, shared services in `lib/services/` and utilities in `lib/utils/`.
- **Persistence:** one JSON document per record, encrypted settings, metadata index, per-day planner files and encrypted attachments. Desktop runners allow a single instance.
- **Exports & imports:** readable ZIP runs in an isolate; Finance CSV/XLSX parsing is pure Dart and writes atomically.
- **Quality:** 1,670 automated tests, 367 informational analyzer notices (deprecation of `package:flutter/material.dart` only), a repository-specific static-check suite in `scripts/checks/`.

See [Architecture](docs/ARCHITECTURE.md), [Code map](docs/CODE_MAP.md) and [Decisions](docs/DECISIONS.md) for details.

## ⚡ Quick start

### Requirements

- **Flutter 3.50.1** (pinned in `.fvmrc` and all CI workflows)
- **Dart 3.13+** (bundled with Flutter 3.50.1; see `pubspec.lock`)
- **Node 26** and **Python 3** for the repository static checks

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
# Repository-specific static checks (no Flutter SDK required, Node 26 + Python 3)
npm ci --prefix scripts/checks --no-audit --no-fund   # optional tree-sitter parser
bash scripts/checks/run_all.sh

# Flutter checks
flutter gen-l10n
flutter analyze --no-fatal-infos
flutter test --coverage
```

See [Testing](docs/TESTING.md), [Contributing](CONTRIBUTING.md) and the [static checks](scripts/checks/README.md) for the full workflow.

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
| [Architecture](docs/ARCHITECTURE.md) · [Code map](docs/CODE_MAP.md) | How the app is built and where each responsibility lives |
| [Security model](docs/SECURITY_MODEL.md) · [SGIENC03 design](docs/SGIENC03_DESIGN.md) | Threat model, crypto formats, keys, backups and residual risks |
| [Privacy data inventory](docs/PRIVACY_DATA_INVENTORY.md) | Every local file, host, permission and network flow |
| [Privacy Policy](docs/PRIVACY_POLICY.md) / [EN](docs/PRIVACY_POLICY_EN.md) · [Legal Notice](docs/LEGAL_NOTICE.md) · [Binary terms](docs/EULA_BINARIOS.md) | The legal texts bundled in the app (v2.2, 24 December 2026) |
| [Licensing](docs/LICENSING.md) · [Provenance](docs/PROVENANCE.md) | PolyForm Noncommercial 1.0.0, third-party notices, authorship fingerprint |
| [Provider terms review](docs/PROVIDER_TERMS_REVIEW.md) · [Trademark review](docs/TRADEMARK_REVIEW.md) · [Legal review](docs/LEGAL_ES.md) | External-service obligations, name risk and open compliance actions |
| [Testing](docs/TESTING.md) · [Troubleshooting](docs/TROUBLESHOOTING.md) | Quality strategy, FAQ and recovery |
| [Release checklist](docs/RELEASE_CHECKLIST.md) · [Public release checklist](docs/PUBLIC_RELEASE_CHECKLIST.md) | Direct APK releases, device checks and repository publication |
| [Official notifications](docs/OFFICIAL_NOTIFICATIONS.md) · [Authenticity](docs/AUTHENTICITY.md) · [Versioning](docs/VERSIONADO.md) | Signed channel, anti-tampering and release process |

## 🧭 Project status and roadmap

SGI is actively developed as a source-available personal project. The current release line is **8.0.3**; signed Android APKs are published as assets in this repository's GitHub Releases (see [Download APK](#-download-apk)). This repository is the only official distribution channel, and the legal texts v2.2 are bundled in the app and repository.

The following items still require manual actions outside the source tree:

- publication of the signed official channel files (`channel/`) by the maintainer's private signing tooling (notifications, update policy and remote control remain inert until then);
- final real-device testing on the release checklist;
- review of provider terms (Wikimedia, IMDb, OpenStreetMap, TMDB) and trademark review of the name "SGI";
- external security housekeeping: revoke the historical Google Custom Search credential (see [Public release checklist](docs/PUBLIC_RELEASE_CHECKLIST.md)).

See [Release checklist](docs/RELEASE_CHECKLIST.md) for the complete list.

## 🤝 Contributing, support and security

- **Contributions:** read [CONTRIBUTING.md](CONTRIBUTING.md) (contribution licensing, checks and style) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).
- **Support:** [SUPPORT.md](SUPPORT.md) and [Troubleshooting](docs/TROUBLESHOOTING.md); in-app **Help** has a searchable FAQ and guided tour.
- **Security:** report vulnerabilities privately as described in [SECURITY.md](SECURITY.md). Never post exploit details in a public issue.

## 📄 Licence and acknowledgements

- **SGI code and documentation:** © 2026 Sergio Asensio Rodríguez — [PolyForm Noncommercial 1.0.0](LICENSE) (**source-available, not OSI open source**). Commercial use requires written permission. See [NOTICE](NOTICE), [AUTHORS](AUTHORS) and [Licensing](docs/LICENSING.md).
- **Bundled fonts:** Inter, Roboto, Nunito, Lora and Poppins under the SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- **Third-party packages:** every dependency licence is available offline in **Settings → About → Third-party licenses**.
- **Data providers:** TVmaze (CC BY-SA attribution), TMDB (where enabled), OpenStreetMap contributors (© OpenStreetMap contributors) and the other providers listed in the [privacy inventory](docs/PRIVACY_DATA_INVENTORY.md).
- **Trademarks:** all third-party names and marks belong to their respective owners. SGI is not affiliated with Silicon Graphics International (HPE) or any other organisation using the same acronym.