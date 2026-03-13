#!/usr/bin/env bash
# flash-node.sh
# Flash a NixOS aarch64 SD card image for a Vibertas node
# Usage: ./flash-node.sh <node-name> <sd-device>
# Example: ./flash-node.sh vibertas-master /dev/sdb

set -euo pipefail

NODE="${1:-}"
DEVICE="${2:-}"

if [[ -z "$NODE" || -z "$DEVICE" ]]; then
  echo "Usage: $0 <node-name> <sd-device>"
  echo "  node-name: vibertas-master | vibertas-worker-a | vibertas-worker-b"
  echo "  sd-device: /dev/sdb (check with lsblk)"
  exit 1
fi

FLAKE_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=== Vibertas SD Flash ==="
echo "Node:   $NODE"
echo "Device: $DEVICE"
echo ""

# Safety check
if [[ "$DEVICE" == "/dev/sda" ]]; then
  echo "ERROR: /dev/sda is your system disk. Aborting."
  exit 1
fi

read -rp "Flash $NODE to $DEVICE? This will erase the SD card. [y/N] " confirm
[[ "$confirm" == "y" || "$confirm" == "Y" ]] || exit 1

# ── Option A: Build SD image from flake (requires nix with flakes) ─────────
echo ""
echo "Building SD image for $NODE..."
echo "(This takes 10-20 minutes on first build — subsequent builds are cached)"
echo ""

nix build \
  --extra-experimental-features "nix-command flakes" \
  "$FLAKE_DIR#images.$NODE" \
  --out-link /tmp/vibertas-image

IMAGE=$(find /tmp/vibertas-image/sd-image/ -name "*.img.zst" | head -1)

if [[ -z "$IMAGE" ]]; then
  echo "ERROR: Image not found after build"
  exit 1
fi

echo "Image built: $IMAGE"
echo ""

# ── Flash ──────────────────────────────────────────────────────────────────
echo "Flashing to $DEVICE..."
zstd -d "$IMAGE" --stdout | sudo dd of="$DEVICE" bs=4M status=progress conv=fsync
sync

echo ""
echo "=== Flash complete ==="
echo ""
echo "Next steps:"
echo "1. Insert SD card into Pi"
echo "2. Connect to Ethernet"
echo "3. Power on"
echo "4. Wait ~60s for first boot (identity generation + model pull)"
echo "5. SSH in: ssh vibertas@$NODE.local"
echo "   (mDNS .local resolution via Avahi)"
echo ""
echo "Then run: cd /home/pythia/topos/Vibertas && ./scripts/deploy-binaries.sh"
