#!/usr/bin/env bash
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/reFrame"
TARGETS=(
  "/Applications/World of Warcraft/_forever_/Interface/AddOns/reFrame"
  "/Applications/World of Warcraft/_retail_/Interface/AddOns/reFrame"
)

for TARGET in "${TARGETS[@]}"; do
  PARENT="$(dirname "$TARGET")"
  if [ ! -d "$PARENT" ]; then
    echo "Skipping $TARGET (parent directory does not exist)"
    continue
  fi

  if [ -L "$TARGET" ]; then
    echo "Already symlinked: $TARGET -> $(readlink "$TARGET")"
    continue
  fi

  if [ -d "$TARGET" ]; then
    BACKUP="${TARGET}.bak-$(date +%Y%m%d%H%M%S)"
    echo "Backing up existing directory to $BACKUP"
    mv "$TARGET" "$BACKUP"
  fi

  ln -s "$SRC" "$TARGET"
  echo "Symlinked $SRC -> $TARGET"
done
