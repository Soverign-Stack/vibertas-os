#!/usr/bin/env bash
# deploy.sh — push a configuration change to a running Vibertas node.
# The node builds its own closure (native aarch64, no emulation needed here)
# and switches atomically; the previous generation stays in the boot menu.
#
# Usage: ./scripts/deploy.sh [node-config] [host]
#   ./scripts/deploy.sh                          # vibertas-pi → vibertas.local
#   ./scripts/deploy.sh vibertas-pi 192.168.1.57
set -euo pipefail

NODE="${1:-vibertas-pi}"
HOST="${2:-vibertas.local}"
FLAKE_DIR="$(cd "$(dirname "$0")/.." && pwd)"

export NIX_SSHOPTS="-i $HOME/.ssh/vibertas_ed25519 -o StrictHostKeyChecking=accept-new"

nix run nixpkgs#nixos-rebuild -- switch \
  --flake "$FLAKE_DIR#$NODE" \
  --target-host "vibertas@$HOST" \
  --build-host "vibertas@$HOST" \
  --sudo

ssh $NIX_SSHOPTS "vibertas@$HOST" vibertas-status
