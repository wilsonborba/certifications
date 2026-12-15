#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
out=.cache/apple-build
mkdir -p "$out"
for pair in 'ios/iphoneos/Runner.app:ios-device-unsigned-qa'; do
 source="build/${pair%%:*}"; name="${pair#*:}"
 if [[ -d "$source" ]]; then ditto -c -k --sequesterRsrc --keepParent "$source" "$out/certifications-$name.zip"; fi
done
if [[ -d "$out/production-simulator.app" ]]; then
 ditto -c -k --sequesterRsrc --keepParent "$out/production-simulator.app" "$out/certifications-ios-simulator-qa.zip"
 rm -rf "$out/production-simulator.app" "$out/route-probe-simulator.app"
fi

if [[ -d "$out/production-macos.app" ]]; then
 ditto -c -k --sequesterRsrc --keepParent "$out/production-macos.app" "$out/certifications-macos-universal-unsigned-qa.zip"
 rm -rf "$out/production-macos.app"
elif [[ -d build/macos/Build/Products/Release/Certifications.app ]]; then
 ditto -c -k --sequesterRsrc --keepParent build/macos/Build/Products/Release/Certifications.app "$out/certifications-macos-universal-unsigned-qa.zip"
fi
