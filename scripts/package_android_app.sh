#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${CERTIFICATIONS_DIST_DIR:-$ROOT_DIR/.cache/dist}"
APK="${CERTIFICATIONS_ANDROID_APK:-$ROOT_DIR/build/app/outputs/flutter-apk/app-release.apk}"
ASSET="certifications-android.apk"
tmp_artifact=""
tmp_sums=""
tmp_certificate=""
APK_ANALYZER="${APKANALYZER:-apkanalyzer}"
APKSIGNER="${APKSIGNER:-apksigner}"

fail() {
  printf 'package_android_app: %s\n' "$*" >&2
  exit 2
}

cleanup() {
  [[ -z "$tmp_artifact" ]] || rm -f "$tmp_artifact"
  [[ -z "$tmp_sums" ]] || rm -f "$tmp_sums"
  [[ -z "$tmp_certificate" ]] || rm -f "$tmp_certificate"
}
trap cleanup EXIT

for key in \
  CERTIFICATIONS_RELEASE_KEYSTORE_PATH \
  CERTIFICATIONS_RELEASE_KEYSTORE_PASSWORD \
  CERTIFICATIONS_RELEASE_KEY_ALIAS \
  CERTIFICATIONS_RELEASE_KEY_PASSWORD; do
  [[ -n "${!key:-}" ]] || fail "required release signing setting is missing: $key"
done
[[ -f "$CERTIFICATIONS_RELEASE_KEYSTORE_PATH" ]] || fail 'release signing keystore is not a file'
[[ -f "$APK" && ! -L "$APK" ]] || fail 'release APK is missing or is a symbolic link'

if ! command -v "$APKSIGNER" >/dev/null 2>&1; then
  for sdk_root in "${ANDROID_SDK_ROOT:-}" "${ANDROID_HOME:-}" "$HOME/Android/Sdk"; do
    candidate="$(ls -1d "$sdk_root"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -n 1 || true)"
    if [[ -n "$candidate" && -x "$candidate" ]]; then
      APKSIGNER="$candidate"
      break
    fi
  done
fi
command -v "$APKSIGNER" >/dev/null 2>&1 || fail 'apksigner from the Android SDK build-tools must be on PATH'
command -v keytool >/dev/null 2>&1 || fail 'keytool from the JDK must be on PATH'
command -v openssl >/dev/null 2>&1 || fail 'openssl must be on PATH'
if ! command -v "$APK_ANALYZER" >/dev/null 2>&1; then
  for sdk_root in "${ANDROID_SDK_ROOT:-}" "${ANDROID_HOME:-}" "$HOME/Android/Sdk"; do
    candidate="${sdk_root:+$sdk_root/cmdline-tools/latest/bin/apkanalyzer}"
    if [[ -n "$candidate" && -x "$candidate" ]]; then
      APK_ANALYZER="$candidate"
      break
    fi
  done
fi
command -v "$APK_ANALYZER" >/dev/null 2>&1 || fail 'apkanalyzer must be on PATH (or set APKANALYZER)'

mkdir -p "$DIST_DIR"
if [[ -L "$DIST_DIR/$ASSET" ]]; then
  fail "refusing to replace a symbolic link at $ASSET"
fi
tmp_artifact="$(mktemp "$DIST_DIR/.certifications-android.XXXXXX.apk")"
cp -- "$APK" "$tmp_artifact"
chmod 0644 "$tmp_artifact"

signer_report="$("$APKSIGNER" verify --verbose --print-certs "$tmp_artifact" 2>/dev/null)" || fail 'release APK signature verification failed'
printf '%s\n' "$signer_report" | grep -q '^Verified using v2 scheme (APK Signature Scheme v2): true$' || fail 'release APK must be signed with v2 scheme'
printf '%s\n' "$signer_report" | grep -q '^Verified using v3 scheme (APK Signature Scheme v3): true$' || fail 'release APK must be signed with v3 scheme'
application_id="$("$APK_ANALYZER" manifest application-id "$tmp_artifact" 2>/dev/null)" || fail 'could not read APK application id'
[[ "$application_id" == 'com.asodya.certifications' ]] || fail 'release APK application id is not com.asodya.certifications'
debuggable="$("$APK_ANALYZER" manifest debuggable "$tmp_artifact" 2>/dev/null)" || fail 'could not read APK debuggable flag'
[[ "$debuggable" == false ]] || fail 'release APK must not be debuggable'
signer_count="$(printf '%s\n' "$signer_report" | awk '/^Signer #[0-9][0-9]* certificate SHA-256 digest:/ { count++ } END { print count + 0 }')"
[[ "$signer_count" == 1 ]] || fail 'release APK must have exactly one signer'
apk_signer_digest="$(printf '%s\n' "$signer_report" | awk -F': ' '/^Signer #1 certificate SHA-256 digest:/ { print tolower($2) }')"
[[ "$apk_signer_digest" =~ ^[[:xdigit:]]{64}$ ]] || fail 'could not read release APK signer certificate digest'

tmp_certificate="$(mktemp "$DIST_DIR/.certificate.XXXXXX")"
keytool -exportcert \
  -alias "$CERTIFICATIONS_RELEASE_KEY_ALIAS" \
  -keystore "$CERTIFICATIONS_RELEASE_KEYSTORE_PATH" \
  -storepass:env CERTIFICATIONS_RELEASE_KEYSTORE_PASSWORD \
  -file "$tmp_certificate" >/dev/null 2>&1 || fail 'could not read certificate for configured release alias'
expected_signer_digest="$(openssl dgst -sha256 "$tmp_certificate" | awk '{ print tolower($NF) }')"
[[ "$apk_signer_digest" == "$expected_signer_digest" ]] || fail 'release APK signer does not match the configured release alias'
rm -f "$tmp_certificate"
tmp_certificate=""

mv -f "$tmp_artifact" "$DIST_DIR/$ASSET"
tmp_artifact=""

tmp_sums="$(mktemp "$DIST_DIR/.SHA256SUMS.XXXXXX")"
(cd "$DIST_DIR" && sha256sum certifications-android.apk; if [[ -f certifications-linux-x64.tar.gz ]]; then sha256sum certifications-linux-x64.tar.gz; fi) > "$tmp_sums"
mv -f "$tmp_sums" "$DIST_DIR/SHA256SUMS"
tmp_sums=""
printf 'Packaged %s\n' "$ASSET"
