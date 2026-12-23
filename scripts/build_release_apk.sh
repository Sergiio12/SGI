#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Builds the signed, obfuscated, per-ABI release APKs distributed through
# this repository's GitHub Releases (direct channel, no store).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Release builds never read an .env or compile developer API keys into the app:
# every user supplies their own third-party API keys in Settings.
cd "$ROOT_DIR"
# Never produce an apparently distributable but debug-signed/unsigned APK.
export REQUIRE_ANDROID_SIGNING=true
# A signed release must carry at least one valid official feed public key.
python3 "$ROOT_DIR/scripts/checks/check_official_feed_keys.py" --require-keys

version="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1)"
if [[ -z "$version" ]]; then
  printf 'Could not read the app version from pubspec.yaml.\n' >&2
  exit 2
fi
version_name="${version%%+*}"
safe_version="${version//[^[:alnum:]._-]/_}"
git_revision="$(git rev-parse --short HEAD 2>/dev/null || printf 'local')"
full_revision="$(git rev-parse HEAD 2>/dev/null || printf 'local')"
build_stamp="$(date -u +%Y%m%dT%H%M%SZ)"
symbols_dir="${SGI_SYMBOLS_DIR:-$ROOT_DIR/build/symbols/android/apk-${safe_version}-${git_revision}-${build_stamp}}"
mkdir -p "$symbols_dir"

printf 'Building signed, obfuscated Android APKs (split per ABI, direct channel).\n'
printf 'Private Dart symbol files: %s\n' "$symbols_dir"
printf 'Do not commit or publish these symbol files; retain them privately for crash de-obfuscation.\n'

flutter build apk --release --split-per-abi \
  --obfuscate \
  --split-debug-info="$symbols_dir" \
  --dart-define="SGI_BUILD_COMMIT=$full_revision" \
  --dart-define="SGI_BUILD_VERSION=$version"

dist="$ROOT_DIR/dist"
mkdir -p "$dist"
abi_list=(arm64-v8a armeabi-v7a x86_64)
artifact_lines=()
for abi in "${abi_list[@]}"; do
  source_apk="$ROOT_DIR/build/app/outputs/flutter-apk/app-${abi}-release.apk"
  if [[ ! -f "$source_apk" ]]; then
    printf 'Expected APK not found: %s\n' "$source_apk" >&2
    exit 1
  fi
  target_apk="$dist/sgi-${version_name}-${abi}.apk"
  cp "$source_apk" "$target_apk"
  artifact_lines+=("$target_apk")
done

sbom="$ROOT_DIR/build/sbom-${safe_version}-${git_revision}.json"
python3 "$ROOT_DIR/scripts/generate_sbom.py" \
  --include-pubspec-lock \
  --output "$sbom"
artifact_lines+=("$sbom")

python3 - "${artifact_lines[@]}" > "$ROOT_DIR/build/SHA256SUMS" <<'PY'
import hashlib
import sys
from pathlib import Path

for raw in sys.argv[1:]:
    path = Path(raw)
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    print(f"{digest}  {path.name}")
PY

for f in "${artifact_lines[@]}"; do
  printf 'Artifact: %s\n' "$f"
done
printf 'Checksums: %s\n' "$ROOT_DIR/build/SHA256SUMS"
