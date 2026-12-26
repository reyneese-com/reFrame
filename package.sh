#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$ROOT/dist"
TOC_FILE="$ROOT/reFrame/reFrame.toc"

VERSION=$(grep -E "^## Version:" "$TOC_FILE" | awk '{print $3}' | tr -d '\r\n')
if [ -z "$VERSION" ]; then
  VERSION="dev"
fi

ZIP_NAME="reFrame-${VERSION}.zip"
mkdir -p "$DIST_DIR"
rm -f "$DIST_DIR/$ZIP_NAME"

cd "$ROOT"
zip -r "$DIST_DIR/$ZIP_NAME" reFrame -x "*.DS_Store" "*__pycache__*" "*.bak"

echo "Packaged: $DIST_DIR/$ZIP_NAME"
