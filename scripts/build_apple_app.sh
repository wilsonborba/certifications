#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$(uname -s)" == Darwin ]] || { echo 'Apple builds require macOS and Xcode.' >&2; exit 2; }
platform="${1:-}"
[[ $# -eq 1 && "$platform" =~ ^(macos|ios|simulator)$ ]] || { echo 'Usage: build_apple_app.sh macos|ios|simulator' >&2; exit 2; }
cd "$ROOT_DIR"
mkdir -p .cache/tmp .cache/apple-build
export TMPDIR="$ROOT_DIR/.cache/tmp"
version="$(awk '/^version: / { print $2; exit }' pubspec.yaml)"
name="${version%%+*}"; number="${version#*+}"
[[ "$name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$number" =~ ^[0-9]+$ ]] || { echo 'Invalid package version.' >&2; exit 2; }
stamp="${CERTIFICATIONS_DEPLOYED_AT:-$(TZ=Asia/Bangkok date '+%Y-%m-%dT%H:%M:%S+07:00')}"
flags=("--build-name=$name" "--build-number=$number" "--dart-define=BUILD_NAME=$name" "--dart-define=BUILD_NUMBER=$number" "--dart-define=BUILD_TIMESTAMP=$stamp")
flutter="${FLUTTER_BIN:-flutter}"
case "$platform" in
 macos)
  "$flutter" build macos --release "${flags[@]}"
  xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
    ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
    CONFIGURATION_BUILD_DIR="$ROOT_DIR/build/macos/Build/Products/Release" > .cache/apple-build/macos-universal.log 2>&1
  python3 "$ROOT_DIR/scripts/ensure_macos_monterey_compat.py" "$ROOT_DIR/build/macos/Build/Products/Release/Certifications.app" "$ROOT_DIR"
  codesign --force --deep --sign - --entitlements macos/Runner/Release.entitlements build/macos/Build/Products/Release/Certifications.app
  codesign --verify --deep --strict build/macos/Build/Products/Release/Certifications.app
  lipo -archs build/macos/Build/Products/Release/Certifications.app/Contents/MacOS/Certifications
  ;;
 ios) "$flutter" build ios --release --no-codesign "${flags[@]}" ;;
 simulator) "$flutter" build ios --debug --simulator "${flags[@]}" ;;
esac
python3 - "$platform" "$name" "$number" "$stamp" <<'PY'
import json, pathlib, subprocess, sys
platform,version,number,stamp=sys.argv[1:]
receipt={'platform':platform,'version':version,'build_number':number,'deployed_at':stamp,'source_sha':subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip(),'distribution':'ad-hoc macOS or unsigned iOS QA build, not a public install release'}
pathlib.Path('.cache/apple-build/'+platform+'.json').write_text(json.dumps(receipt,indent=2)+'\n')
PY
