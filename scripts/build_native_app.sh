#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
platform="${1:-}"
[[ "$platform" == linux || "$platform" == android ]] || { echo 'Usage: build_native_app.sh linux|android' >&2; exit 2; }
[[ $# -eq 1 ]] || { echo 'Usage: build_native_app.sh linux|android' >&2; exit 2; }
cd "$ROOT_DIR"
mkdir -p "$ROOT_DIR/.cache/tmp"
export TMPDIR="$ROOT_DIR/.cache/tmp"
version="$(awk '/^version: / { print $2; exit }' pubspec.yaml)"
build_name="${version%%+*}"
build_number="${version#*+}"
[[ "$build_name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$build_number" =~ ^[0-9]+$ ]] || { echo 'pubspec version must include a numeric build number.' >&2; exit 2; }
stamp="$(TZ=Asia/Bangkok date '+%Y-%m-%d %H:%M:%S +07')"
if [[ "$platform" == android ]]; then
  for key in CERTIFICATIONS_RELEASE_KEYSTORE_PATH CERTIFICATIONS_RELEASE_KEYSTORE_PASSWORD CERTIFICATIONS_RELEASE_KEY_ALIAS CERTIFICATIONS_RELEASE_KEY_PASSWORD; do
    [[ -n "${!key:-}" ]] || { printf 'Missing release setting: %s\n' "$key" >&2; exit 2; }
  done
  [[ -f "$CERTIFICATIONS_RELEASE_KEYSTORE_PATH" ]] || { echo 'Release keystore is missing.' >&2; exit 2; }
  target=apk
else
  target=linux
fi
# Pub must run for the exact worktree so native plugin registration stays current.
"${FLUTTER_BIN:-flutter}" build "$target" --release --build-name="$build_name" --build-number="$build_number" \
  --dart-define="BUILD_NAME=$build_name" --dart-define="BUILD_NUMBER=$build_number" --dart-define="BUILD_TIMESTAMP=$stamp"
