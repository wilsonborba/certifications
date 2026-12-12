#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${CERTIFICATIONS_DIST_DIR:-$ROOT_DIR/.cache/dist}"
BUNDLE="${CERTIFICATIONS_LINUX_BUNDLE:-$ROOT_DIR/build/linux/x64/release/bundle}"
[[ -x "$BUNDLE/certifications" && ! -L "$BUNDLE" ]] || { echo 'Release Linux bundle is missing.' >&2; exit 2; }
mkdir -p "$DIST_DIR"
stage="$(mktemp -d "$DIST_DIR/.linux.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
mkdir "$stage/certifications"
cp -a "$BUNDLE/." "$stage/certifications/"
cp "$ROOT_DIR/web/icons/Icon-512.png" "$stage/certifications/icon.png"
cp "$ROOT_DIR/scripts/install_linux.sh" "$stage/certifications/install.sh"
cp "$ROOT_DIR/scripts/linux_installer.py" "$stage/certifications/linux_installer.py"
chmod 0755 "$stage/certifications/install.sh"
python3 "$ROOT_DIR/scripts/check_linux_bundle.py" "$stage/certifications"
tar -C "$stage" -czf "$stage/certifications-linux-x64.tar.gz" certifications
mv "$stage/certifications-linux-x64.tar.gz" "$DIST_DIR/certifications-linux-x64.tar.gz"
(cd "$DIST_DIR"; sha256sum certifications-linux-x64.tar.gz; if [[ -f certifications-android.apk ]]; then sha256sum certifications-android.apk; fi) > "$stage/SHA256SUMS"
mv "$stage/SHA256SUMS" "$DIST_DIR/SHA256SUMS"
echo 'Packaged certifications-linux-x64.tar.gz'
