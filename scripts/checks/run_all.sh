#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Quick pre-push checks that work without the Flutter SDK.
#
# These are heuristics, not a replacement for the real gate:
# `.github/workflows/branch-check.yml` runs `flutter gen-l10n`,
# `flutter analyze` and `flutter test` on every push to an `arena/**`
# branch. Run this script first to catch the usual mistakes earlier.
#
# Usage:  bash scripts/checks/run_all.sh
set -u
cd "$(dirname "$0")/../.." || exit 1
status=0

echo '== ARB <-> generated AppLocalizations =='
node scripts/checks/check_l10n_keys.js . || status=1

echo
echo '== Android app-data backup/transfer policy =='
python3 scripts/checks/check_android_backup_rules.py || status=1

echo
echo '== iOS Keychain backup/migration policy =='
python3 scripts/checks/check_ios_keychain_policy.py || status=1

echo
echo '== Backup ZIP resource limits =='
python3 scripts/checks/check_backup_limits.py || status=1

echo
echo '== Atomic storage replacement =='
python3 scripts/checks/check_atomic_storage_replace.py || status=1

echo
echo '== Storage fail-closed policy =='
python3 scripts/checks/check_storage_fail_closed.py || status=1

echo
echo '== Contextual notification permissions =='
python3 scripts/checks/check_notification_permission_flow.py || status=1

echo
echo '== Release Dart obfuscation =='
python3 scripts/checks/check_release_obfuscation.py || status=1

echo
echo '== Monotonic versioning and release tags =='
python3 scripts/checks/check_version_bumper.py || status=1
python3 scripts/checks/validate_release_tag.py --selftest || status=1

echo
echo '== Repository credential patterns =='
python3 scripts/checks/check_secrets.py || status=1

echo
echo '== Official feed signing keys =='
python3 scripts/checks/check_official_feed_keys.py || status=1

echo
echo '== Line endings =='
python3 scripts/checks/check_line_endings.py lib test scripts || status=1

echo
echo '== Documented dependency claims =='
python3 scripts/checks/check_dependency_claims.py || status=1

echo
echo '== Documented toolchain versions match CI =='
python3 scripts/checks/check_toolchain_claims.py || status=1

echo
echo '== Undeclared network hosts =='
python3 scripts/checks/check_network_hosts.py || status=1

echo
echo '== Settings write/read symmetry =='
python3 scripts/checks/check_settings_export.py --selftest >/dev/null || status=1
python3 scripts/checks/check_settings_export.py || status=1

echo
echo '== Screens and sheets inside the safe area =='
python3 scripts/checks/check_safe_area.py --selftest >/dev/null || status=1
python3 scripts/checks/check_safe_area.py || status=1

echo
echo '== Undisclosed platform permissions =='
python3 scripts/checks/check_permission_disclosure.py --selftest >/dev/null || status=1
python3 scripts/checks/check_permission_disclosure.py || status=1

echo
echo '== Unreachable files in lib/ =='
python3 scripts/checks/check_unreferenced_lib_files.py || status=1

echo
echo '== Discarded Futures (unawaited persistence) =='
python3 scripts/checks/check_unawaited_futures.py || status=1

echo
echo '== Locals that could be final =='
python3 scripts/checks/check_prefer_final_locals.py || status=1

echo
echo '== Unused imports =='
python3 scripts/checks/check_unused_imports.py || status=1

echo
echo '== Unused private members =='
python3 scripts/checks/check_unused_private_members.py || status=1

echo
echo '== Copy-paste inside a single Dart file =='
python3 scripts/checks/check_duplicate_blocks.py || status=1

echo
echo '== Documentation links =='
python3 scripts/checks/check_doc_links.py || status=1

echo
echo '== Provenance defines injected into every build =='
python3 scripts/checks/check_provenance_injection.py || status=1

echo
echo '== SPDX license headers on key sources =='
python3 scripts/checks/check_spdx_headers.py --selftest >/dev/null || status=1
python3 scripts/checks/check_spdx_headers.py || status=1

echo
echo '== Relative imports =='
python3 scripts/checks/check_imports.py . || status=1

echo
echo '== Architecture layer boundaries =='
python3 scripts/checks/check_architecture.py --selftest || status=1
python3 scripts/checks/check_architecture.py || status=1

echo
echo '== Untranslated UI literals =='
python3 scripts/checks/check_hardcoded_ui_strings.py --selftest >/dev/null || status=1
python3 scripts/checks/check_hardcoded_ui_strings.py lib || status=1

echo
echo '== Hand-built values (ignore a formatting preference) =='
python3 scripts/checks/check_handmade_values.py --selftest >/dev/null || status=1
python3 scripts/checks/check_handmade_values.py || status=1

echo
echo '== Unused localization keys =='
python3 scripts/checks/check_unused_arb_keys.py || status=1

echo
echo '== ARB integrity (duplicates, order, metadata, generated members) =='
python3 scripts/checks/audit_arb.py . || status=1

echo
echo '== Dart scope / const / unused-local heuristics =='
python3 scripts/checks/check_dart_scopes.py lib test || status=1

echo
echo '== Localization API shape / AppLogger call shape =='
python3 scripts/checks/check_api_usage.py . || status=1

echo
echo '== Icon buttons without a tooltip =='
python3 scripts/checks/check_icon_tooltips.py lib test || status=1

echo
echo '== Tappable icons without an accessible label =='
python3 scripts/checks/check_tap_targets.py lib test || status=1

echo
echo '== Controllers, observers and stream subscriptions that outlive =='
python3 scripts/checks/check_controllers.py --selftest || status=1
python3 scripts/checks/check_controllers.py lib test || status=1
python3 scripts/checks/check_test_isolation.py --selftest || status=1
python3 scripts/checks/check_test_isolation.py test || status=1
python3 scripts/checks/check_test_assertions.py --selftest || status=1
python3 scripts/checks/check_test_assertions.py test || status=1
python3 scripts/checks/check_assets.py --selftest || status=1
python3 scripts/checks/check_assets.py . || status=1
python3 scripts/checks/check_build_reads.py --selftest || status=1
python3 scripts/checks/check_build_reads.py lib || status=1
python3 scripts/checks/check_tab_counts.py --selftest || status=1
python3 scripts/checks/check_tab_counts.py lib || status=1

echo
echo '== Text palette contrast (WCAG AA) =='
python3 scripts/checks/check_contrast.py --selftest || status=1
python3 scripts/checks/check_contrast.py || status=1

echo
echo '== Appearance settings that never repaint =='
python3 scripts/checks/check_theme_rebuild.py --selftest || status=1
python3 scripts/checks/check_theme_rebuild.py || status=1

echo
echo '== Model JSON round trip and dead persisted fields =='
python3 scripts/checks/check_model_roundtrip.py --selftest || status=1
python3 scripts/checks/check_model_roundtrip.py lib || status=1
python3 scripts/checks/check_dead_model_fields.py --selftest || status=1
python3 scripts/checks/check_dead_model_fields.py || status=1
python3 scripts/checks/check_copywith_propagation.py --selftest || status=1
python3 scripts/checks/check_copywith_propagation.py lib || status=1

echo
echo '== Success messages shown after an unchecked Result =='
python3 scripts/checks/check_success_after_unchecked_result.py --selftest || status=1
python3 scripts/checks/check_success_after_unchecked_result.py || status=1

echo
echo '== context or setState used after an await (heuristic) =='
node scripts/checks/check_build_context_async.js lib || status=1

echo
echo '== Row overflow risk (bare Text next to a Spacer) =='
node scripts/checks/check_flex_overflow_risks.js || status=1

echo
echo '== Unbounded flex children (Column in Row / scroll in Column) =='
node scripts/checks/check_unbounded_flex.js || status=1

echo
echo '== Dart syntax (tree-sitter) =='
if [ -d scripts/checks/node_modules ]; then
  node scripts/checks/dartparse.js --all lib test || status=1
else
  echo 'skipped: run `npm install` in scripts/checks to enable it'
fi

exit $status
