# Local checks (no Flutter SDK required)

Heuristics that catch the repository-specific mistakes repeated while building SGI. `.github/workflows/branch-check.yml` and `.github/workflows/ci.yml` run this static suite. Branch workflows also run `flutter gen-l10n`, `flutter analyze --no-fatal-infos` and `flutter test`. Run this locally first to fail faster.

```bash
bash scripts/checks/run_all.sh
```

They are **not** a replacement for semantic analysis, tests, device validation or release builds. `run_all.sh` is the canonical ordered list; the test strategy and CI matrix are in [docs/TESTING.md](../../docs/TESTING.md), and the main groups are:

| Group | Scripts | What they guard |
|---|---|---|
| Localization EN/ES | `check_l10n_keys.js`, `check_unused_arb_keys.py`, `audit_arb.py`, `check_hardcoded_ui_strings.py`, `check_handmade_values.py`, `add_l10n.py`, `remove_l10n_keys.py` | ARB/generated API consistency, key order/metadata/placeholders, dead keys, untranslated literals and manually assembled dates/times/money. `add_l10n.py` and `remove_l10n_keys.py` are maintenance helpers. |
| Architecture and imports | `check_architecture.py`, `check_imports.py`, `check_unreferenced_lib_files.py`, `check_unused_imports.py`, `check_unused_private_members.py`, `check_duplicate_blocks.py` | Layer boundaries (including `lib/features/`), relative imports, dead files/members/imports and copy-paste blocks inside one file. |
| Dart/API shape | `check_api_usage.py`, `check_dart_scopes.py`, `check_controllers.py`, `check_unawaited_futures.py`, `check_prefer_final_locals.py`, `check_build_context_async.js`, `check_success_after_unchecked_result.py`, `check_test_assertions.py`, `check_test_isolation.py`, `dartparse.js` | Common analyzer/API mistakes without a Dart SDK, controller/subscription disposal, discarded futures, context-after-await risks, test isolation/assertions and tree-sitter syntax checking. `emit_analyzer_annotations.py` turns CI analyzer output into annotations. |
| Storage, security and privacy | `check_android_backup_rules.py`, `check_ios_keychain_policy.py`, `check_backup_limits.py`, `check_atomic_storage_replace.py`, `check_storage_fail_closed.py`, `check_secrets.py`, `check_official_feed_keys.py`, `check_network_hosts.py`, `check_permission_disclosure.py`, `check_notification_permission_flow.py`, `check_provenance_injection.py` | Backup/keychain policy, ZIP limits, recoverable writes, fail-closed storage, credential patterns, official Ed25519 keys, declared hosts against the privacy inventory, native permission disclosure, contextual permission prompts and embedded provenance defines. |
| UI/accessibility/appearance | `check_safe_area.py`, `check_contrast.py`, `check_theme_rebuild.py`, `check_icon_tooltips.py`, `check_tap_targets.py`, `check_assets.py`, `check_tab_counts.py`, `check_flex_overflow_risks.js`, `check_unbounded_flex.js`, `check_build_reads.py` | Safe-area insets, WCAG AA text contrast, settings fields that repaint themes, accessible icon labels/tooltips, asset declarations, tab counts and overflow-prone rows/flex layouts. |
| Models/settings | `check_model_roundtrip.py`, `check_dead_model_fields.py`, `check_copywith_propagation.py`, `check_settings_export.py` | JSON round trips, dead persisted fields, `copyWith` propagation and settings write/read symmetry. |
| Release and repository | `check_spdx_headers.py`, `check_line_endings.py`, `check_version_bumper.py`, `check_toolchain_claims.py`, `check_release_obfuscation.py`, `validate_release_tag.py`, `check_dependency_claims.py`, `check_doc_links.py` | SPDX headers and syntax, line-ending hygiene, monotonic versions/tags, documented toolchain pins, obfuscated release builds, dependency claims, relative documentation links and official feed keys. |

Supporting files:

- `known_secret_fingerprints.txt`: fingerprints of credentials acknowledged by the baseline scan; it does not authorize ignoring a new secret. The old history was cleaned on 22-12-2026 and the historical Google Custom Search key still requires external revocation (see [the public release checklist](../../docs/PUBLIC_RELEASE_CHECKLIST.md)).
- `known_dependency_advisories.txt`: reviewed OSV advisory baseline for `scripts/check_dependency_vulnerabilities.py`, which runs in CI.
- `run_all.sh`: runs the static checks in order with the system Python/Node.
- `check_version_bumper.py`, `validate_release_tag.py` and `check_toolchain_claims.py` enforce the release/toolchain contract shared by workflows and docs.

## Toolchain and optional parser

CI pins **Node 26** and **Flutter 3.50.1** in all workflows; `check_toolchain_claims.py` fails if a workflow and the documentation (`README.md` and this file) disagree. `dartparse.js`, `check_build_context_async.js`, `check_flex_overflow_risks.js` and `check_unbounded_flex.js` use a tree-sitter Dart grammar installed locally:

```bash
npm ci --prefix scripts/checks --no-audit --no-fund
node scripts/checks/dartparse.js --all lib test
```

`node_modules/` is ignored; set `DART_GRAMMAR_DIR` to reuse an installation elsewhere. The grammar declares `engines: node >=26`, matching the workflows.

## Secret scan

The default `python3 scripts/checks/check_secrets.py` scans the working tree. For an incident review of Git-reachable blobs in the fetched clone:

```bash
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  git fetch --unshallow --all --tags
else
  git fetch --all --tags
fi
python3 scripts/checks/check_secrets.py --history
```

It masks detected values and never prints full credentials. It does not see unfetched refs, PR refs or unreachable objects. The reachable history is a single clean root commit (rewritten on 23-12-2026) and the latest scan reported 0 matches; `known_secret_fingerprints.txt` is intentionally empty. If this mode reports a historical credential, treat it as a real exposure: revoke/restrict it at the provider, do not add a baseline exception to fake a green result, and evaluate history cleanup. The old Google Custom Search key is no longer in the tree or reachable history but still requires external revocation; see the [public release checklist](../../docs/PUBLIC_RELEASE_CHECKLIST.md).

## Running on Windows or without bash

The scripts only need Python 3 or Node (plus tree-sitter for the parser-based checks). If `bash` is not available, run the individual commands from the repository root, for example:

```bat
python scripts\checks\check_doc_links.py
python scripts\checks\check_secrets.py
python scripts\checks\check_network_hosts.py
python scripts\checks\check_permission_disclosure.py
python scripts\checks\check_settings_export.py
python scripts\checks\check_duplicate_blocks.py
node scripts\checks\check_l10n_keys.js .
```

Use `python -B` to avoid writing `__pycache__` when working under a read-only/isolated environment, and keep generated test/build caches inside the project workspace if your environment restricts writes outside it.

## Adding or changing a check

- Put the new heuristic in `scripts/checks/`, include an SPDX header, and add a `--selftest` when it pins a policy or allowlist.
- Register it in `run_all.sh` and in the table above, and mention it in [docs/TESTING.md](../../docs/TESTING.md) if it affects contributors.
- If it derives policy from documentation (hosts, permissions, toolchain, dependency claims), fail closed when the documentation is missing or contradicts the code.
- Keep checks deterministic, fast and free of network access; do not suppress a finding to get a green result—fix the code or document an explicit baseline with a revocation/cleanup plan.

## Common failures and fixes

| Check | Typical failure | Fix |
|---|---|---|
| `check_doc_links.py` | Broken relative link or new doc not in scope | Fix the link and add new public docs to `DEFAULT_TARGETS`. |
| `audit_arb.py` / `check_l10n_keys.js` | Key missing in one locale, placeholder mismatch or wrong order | Update both ARBs in the same order, then run `flutter gen-l10n`. |
| `check_hardcoded_ui_strings.py` | Literal UI text in a widget | Move it to both ARB files and use `AppLocalizations`. |
| `check_architecture.py` / `check_imports.py` | Layer violation or non-relative import | Follow [docs/CODE_MAP.md](../../docs/CODE_MAP.md) dependency rules. |
| `check_network_hosts.py` | New host in `lib/` or `test/` | Declare it in the allowlist, inventory, README and store disclosures if it receives user data. |
| `check_permission_disclosure.py` | Manifest/Info.plist permission not documented or expected set changed | Document in `PRIVACY_DATA_INVENTORY.md` and update the check ratchet deliberately. |
| `check_duplicate_blocks.py` | Copy-paste inside one Dart file exceeds ratchet | Extract a small shared helper instead of raising the limit. |
| `check_secrets.py` | Credential pattern in working tree/history | Remove/revoke the credential; never ignore a live secret and keep the baseline empty. The historical Google key was removed from reachable history and still requires external revocation. |
| `check_test_isolation.py` / `check_controllers.py` | Leaked state, timer, controller or subscription in tests | Dispose/close in `addTearDown`/`tearDown`, avoid real delays and global state. |

## Limits

These checks are heuristics, not a security audit, type checker or test suite. They complement `flutter analyze`, `flutter test`, device validation and signed release builds; see [TESTING.md](../../docs/TESTING.md), [SECURITY_MODEL.md](../../docs/SECURITY_MODEL.md) and [RELEASE_CHECKLIST.md](../../docs/RELEASE_CHECKLIST.md).

They cannot prove runtime behaviour on a real OS, notification delivery, platform backup/restore, APK signing acceptance by a device, third-party terms compliance, or that a heuristic has no blind spots. A green static suite is necessary but not sufficient for a release.