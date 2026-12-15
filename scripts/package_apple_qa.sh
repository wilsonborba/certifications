#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
out=.cache/apple-build
mkdir -p "$out"
package() {
  local source="$1" name="$2"
  [[ -d "$source" ]] || return 0
  if [[ ! -f "$out/$name.zip" ]]; then
    ditto -c -k --sequesterRsrc --keepParent "$source" "$out/$name.zip"
  fi
  python3 - "$out/$name.zip" <<'PY'
import hashlib,json,pathlib,subprocess,sys
path=pathlib.Path(sys.argv[1])
receipt={'filename':path.name,'size_bytes':path.stat().st_size,'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'source_sha':subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip(),'distribution':'QA only, not a public installation channel'}
path.with_suffix('.json').write_text(json.dumps(receipt,indent=2)+'\n')
print(path.name,receipt['size_bytes'],receipt['sha256'])
PY
}
mac_source=build/macos/Build/Products/Release/Certifications.app
[[ ! -d "$out/production-macos.app" ]] || mac_source="$out/production-macos.app"
package "$mac_source" certifications-macos-universal-adhoc-qa
package build/ios/iphoneos/Runner.app certifications-ios-device-unsigned-qa
package "$out/production-simulator.app" certifications-ios-simulator-qa
