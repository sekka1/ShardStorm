#!/usr/bin/env bash
# Builds the game:
#   build/Shardstorm.love          runs anywhere LÖVE 11.5 is installed
#   build/Shardstorm-Windows.zip   double-click Shardstorm.exe, no install needed
#
# The Windows build uses the official LÖVE 11.5 64-bit runtime, downloaded
# once into build/cache and checked against a pinned SHA-256.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build"
CACHE="$BUILD/cache"
LOVE_VERSION="11.5"
LOVE_ZIP_URL="https://github.com/love2d/love/releases/download/${LOVE_VERSION}/love-${LOVE_VERSION}-win64.zip"
LOVE_ZIP_SHA256="ba6e56be2685e53c817749c4a5007f51137136fe5a3ab64920508babc2e74369"

mkdir -p "$BUILD" "$CACHE"

# 1. The .love file is a zip of the game folder with main.lua at the top.
rm -f "$BUILD/Shardstorm.love"
(cd "$ROOT/game" && zip -9 -q -X -r "$BUILD/Shardstorm.love" . -i '*.lua')
echo "Built build/Shardstorm.love"

# 2. Windows: append the .love to love.exe and ship it with LÖVE's DLLs.
LOVE_ZIP="$CACHE/love-${LOVE_VERSION}-win64.zip"
if [ ! -f "$LOVE_ZIP" ]; then
  echo "Downloading LÖVE ${LOVE_VERSION} for Windows..."
  curl -fsSL -o "$LOVE_ZIP.part" "$LOVE_ZIP_URL"
  mv "$LOVE_ZIP.part" "$LOVE_ZIP"
fi
echo "$LOVE_ZIP_SHA256  $LOVE_ZIP" | sha256sum -c --quiet - || {
  echo "The LÖVE download doesn't match the expected checksum; delete $LOVE_ZIP and try again." >&2
  exit 1
}

STAGE="$BUILD/stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/unpacked" "$STAGE/Shardstorm"
unzip -q "$LOVE_ZIP" -d "$STAGE/unpacked"
RUNTIME="$STAGE/unpacked/love-${LOVE_VERSION}-win64"

cat "$RUNTIME/love.exe" "$BUILD/Shardstorm.love" > "$STAGE/Shardstorm/Shardstorm.exe"
for f in SDL2.dll OpenAL32.dll love.dll lua51.dll mpg123.dll msvcp120.dll msvcr120.dll; do
  cp "$RUNTIME/$f" "$STAGE/Shardstorm/"
done
cp "$RUNTIME/license.txt" "$STAGE/Shardstorm/LOVE-license.txt"
cp "$ROOT/packaging/windows/README.txt" "$STAGE/Shardstorm/README.txt"

rm -f "$BUILD/Shardstorm-Windows.zip"
(cd "$STAGE" && zip -9 -q -X -r "$BUILD/Shardstorm-Windows.zip" Shardstorm)
rm -rf "$STAGE"
echo "Built build/Shardstorm-Windows.zip"
