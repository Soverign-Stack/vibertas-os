#!/usr/bin/env bash
# build-image.sh — build a Vibertas SD image.
# Usage: ./scripts/build-image.sh [node]      (default: vibertas-pi)
# Output: ./out/<node>.img.zst  (symlink into the Nix store)
set -euo pipefail

NODE="${1:-vibertas-pi}"
FLAKE_DIR="$(cd "$(dirname "$0")/.." && pwd)"

if [[ "$(uname -m)" != "aarch64" ]] && [[ ! -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]]; then
  echo "No aarch64 emulation. Run ./scripts/setup-builder.sh first." >&2
  exit 1
fi

mkdir -p "$FLAKE_DIR/out"
echo "== Building $NODE (first build downloads ~1.5 GB)"
nix build "$FLAKE_DIR#images.$NODE" --out-link "$FLAKE_DIR/out/$NODE-result" -L

IMG=$(find -L "$FLAKE_DIR/out/$NODE-result/sd-image" -name '*.img.zst' | head -1)
[[ -n "$IMG" ]] || { echo "ERROR: no image produced" >&2; exit 1; }
ln -sf "$IMG" "$FLAKE_DIR/out/$NODE.img.zst"

echo
echo "Image: $FLAKE_DIR/out/$NODE.img.zst ($(du -hL "$IMG" | cut -f1) compressed)"
echo "Flash: ./scripts/flash-node.sh /dev/sdX [--wifi]"
