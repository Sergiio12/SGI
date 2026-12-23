<!-- SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez -->
<!-- SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 -->

## What changes

Describe the problem and the smallest change that solves it.

## Checks

- [ ] I ran `flutter gen-l10n` (if ARB files changed).
- [ ] I ran `flutter analyze --no-fatal-infos` with no errors or warnings.
- [ ] I ran `flutter test` and the suite passes.
- [ ] I ran `bash scripts/checks/run_all.sh` when the change touches repository contracts.
- [ ] I updated tests, documentation, privacy inventory and store declarations when the behavior or data flow changed.
- [ ] If documentation changed, I updated `docs/README.md` (and `check_doc_links.py` for new docs) and `check_doc_links.py` passes.
- [ ] If permissions, network hosts, dependencies or toolchain changed, I updated the matching checks and docs together.
- [ ] If UI text changed, both `app_es.arb` and `app_en.arb` are updated and `flutter gen-l10n` was run.
- [ ] I added no secrets, personal data, API keys, keystores or release binaries.
- [ ] I preserved SPDX headers and the license/NOTICE notices.

## Privacy and licensing

- [ ] This change does not add a backend, analytics, tracking or a new third-party host without updating the privacy documentation.
- [ ] I accept the contribution terms in CONTRIBUTING.md.

## Notes for the reviewer

Anything that needs real-device verification, a store submission or a legal review.
