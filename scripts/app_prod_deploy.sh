#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_DIR=$(cd "$SCRIPT_DIR/.." && pwd)

# Calculate current Bangkok time (+07:00) automatically (Rule 29)
DEPLOYED_AT=$(TZ="Asia/Bangkok" date --iso-8601=seconds)

echo "=== Building Certifications Web (Deployed at: $DEPLOYED_AT) ==="
cd "$REPO_DIR"
BUILD_NAME=$(awk '/^version:/ {split($2, parts, "+"); print parts[1]; exit}' pubspec.yaml)
BUILD_NUMBER=$(awk '/^version:/ {split($2, parts, "+"); print parts[2]; exit}' pubspec.yaml)
SOURCE_COMMIT=$(git rev-parse HEAD)

flutter build web \
  --release \
  --no-tree-shake-icons \
  --no-web-resources-cdn \
  --no-wasm-dry-run \
  --dart-define=DEVELOPMENT_MODE=false \
  --dart-define=BUILD_NAME="$BUILD_NAME" \
  --dart-define=BUILD_NUMBER="$BUILD_NUMBER" \
  --dart-define=BUILD_TIMESTAMP="$DEPLOYED_AT"

python3 - "$REPO_DIR/build/web/version.json" "$DEPLOYED_AT" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
deployed_at = sys.argv[2]
data = json.loads(path.read_text(encoding="utf-8"))
for key in ("app_name", "version", "build_number", "package_name"):
    if key in data:
        data[key] = str(data[key])
data["deployed_at"] = deployed_at
path.write_text(json.dumps(data, ensure_ascii=False) + "\n", encoding="utf-8")
PY

echo "=== Deploying to Cloudflare Pages (certifications.asodya.com) ==="
python3 - "$SCRIPT_DIR" "$REPO_DIR/build/web" "$DEPLOYED_AT" "$SOURCE_COMMIT" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
from cloudflare_deployer import deploy_pages_project

deploy_pages_project(
    project_name='asodya-certifications',
    build_dir=sys.argv[2],
    custom_domain='certifications.asodya.com',
    branch='main',
    timestamp_str=sys.argv[3],
    expected_environment='production',
    commit_hash=sys.argv[4],
)
PY
