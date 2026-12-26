#!/usr/bin/env bash
# Download the free (SIL OFL) fonts used by the SVG mockups and preview renders.
# Roblox itself uses its built-in fonts; these are only for design files.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/assets/fonts"
mkdir -p "$DEST"
base="https://github.com/google/fonts/raw/main/ofl"
curl -sSL -o "$DEST/Bangers-Regular.ttf" "$base/bangers/Bangers-Regular.ttf"
curl -sSL -o "$DEST/Oswald[wght].ttf" "$base/oswald/Oswald%5Bwght%5D.ttf"
curl -sSL -o "$DEST/SpaceMono-Regular.ttf" "$base/spacemono/SpaceMono-Regular.ttf"
curl -sSL -o "$DEST/SpaceMono-Bold.ttf" "$base/spacemono/SpaceMono-Bold.ttf"
curl -sSL -o "$DEST/Michroma-Regular.ttf" "$base/michroma/Michroma-Regular.ttf"
ls -la "$DEST"
