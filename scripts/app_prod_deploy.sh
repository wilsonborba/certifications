#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_DIR=$(cd "$SCRIPT_DIR/.." && pwd)

# Calculate current Bangkok time (+07) automatically
BKK_TIMESTAMP=$(TZ="Asia/Bangkok" date +"%Y-%m-%d %H:%M:%S +07")

echo "=== Building Certifications Web (Timestamp: $BKK_TIMESTAMP) ==="
cd "$REPO_DIR"
BUILD_NAME=$(awk '/^version:/ {split($2, parts, "+"); print parts[1]; exit}' pubspec.yaml)
SOURCE_COMMIT=$(git rev-parse HEAD)

flutter build web \
  --release \
  --no-tree-shake-icons \
  --no-web-resources-cdn \
  --no-wasm-dry-run \
  --dart-define=DEVELOPMENT_MODE=false \
  --dart-define=BUILD_NAME="$BUILD_NAME" \
  --dart-define=BUILD_TIMESTAMP="$BKK_TIMESTAMP"

echo "=== Deploying to Cloudflare Pages (certifications.asodya.com) ==="
python3 - "$SCRIPT_DIR" "$REPO_DIR/build/web" "$BKK_TIMESTAMP" "$SOURCE_COMMIT" <<'PY'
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
