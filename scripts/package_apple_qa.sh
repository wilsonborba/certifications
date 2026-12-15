#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
out=.cache/apple-build
mkdir -p "$out"
for pair in 'macos/Build/Products/Release/Certifications.app:macos-universal-unsigned-qa' 'ios/iphoneos/Runner.app:ios-device-unsigned-qa'; do
 source="build/${pair%%:*}"; name="${pair#*:}"
 if [[ -d "$source" ]]; then ditto -c -k --sequesterRsrc --keepParent "$source" "$out/certifications-$name.zip"; fi
done
if [[ -d "$out/production-simulator.app" ]]; then
 ditto -c -k --sequesterRsrc --keepParent "$out/production-simulator.app" "$out/certifications-ios-simulator-qa.zip"
 rm -rf "$out/production-simulator.app" "$out/route-probe-simulator.app"
fi
