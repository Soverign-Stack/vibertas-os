#!/usr/bin/env bash
# setup-builder.sh — one-time: let this x86_64 workstation build aarch64 images.
# Installs QEMU user-mode emulation and tells the Nix daemon it may build
# aarch64-linux derivations. Almost everything is downloaded from
# cache.nixos.org; only small config files are built under emulation.
#
# Needs sudo. Safe to re-run.
set -euo pipefail

if [[ "$(uname -m)" == "aarch64" ]]; then
  echo "Already on aarch64 — nothing to do."; exit 0
fi

echo "== Installing qemu-user-static + binfmt-support"
sudo apt-get update -qq
sudo apt-get install -y qemu-user-static binfmt-support

if [[ ! -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]]; then
  sudo update-binfmts --enable qemu-aarch64
fi
grep -q '^flags:.*F' /proc/sys/fs/binfmt_misc/qemu-aarch64 \
  || echo "WARNING: qemu-aarch64 binfmt lacks the F flag; Nix sandbox builds may fail."

CONF=/etc/nix/nix.conf
if ! grep -q '^extra-platforms.*aarch64-linux' "$CONF"; then
  echo "== Adding aarch64-linux to $CONF"
  echo 'extra-platforms = aarch64-linux' | sudo tee -a "$CONF" >/dev/null
fi

echo "== Restarting nix-daemon"
sudo systemctl restart nix-daemon

echo "== Test: run an aarch64 binary through Nix"
nix build --no-link --print-out-paths --system aarch64-linux nixpkgs#hello >/dev/null \
  && echo "OK — aarch64 builds work."
