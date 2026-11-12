#!/usr/bin/env bash
# flash-node.sh — write a Vibertas image to an SD card / USB drive, then
# optionally drop Wi-Fi credentials and extra SSH keys on its boot partition.
#
# Usage: ./scripts/flash-node.sh <device> [--node vibertas-pi] [--wifi] [--keys FILE]
#   ./scripts/flash-node.sh /dev/sdb
#   ./scripts/flash-node.sh /dev/mmcblk0 --wifi --keys ~/.ssh/id_ed25519.pub
set -euo pipefail

DEVICE=""; NODE="vibertas-pi"; WIFI=0; KEYS=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --node) NODE="$2"; shift 2 ;;
    --wifi) WIFI=1; shift ;;
    --keys) KEYS="$2"; shift 2 ;;
    /dev/*) DEVICE="$1"; shift ;;
    *) echo "Unknown argument: $1" >&2; exit 1 ;;
  esac
done

FLAKE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IMG="$FLAKE_DIR/out/$NODE.img.zst"

[[ -n "$DEVICE" ]] || { echo "Usage: $0 /dev/sdX [--node NAME] [--wifi] [--keys FILE]"; lsblk -d -o NAME,SIZE,RM,TRAN,MODEL; exit 1; }
[[ -b "$DEVICE" ]] || { echo "ERROR: $DEVICE is not a block device" >&2; exit 1; }
[[ -e "$IMG" ]] || { echo "ERROR: $IMG missing — run ./scripts/build-image.sh $NODE" >&2; exit 1; }
[[ -z "$KEYS" || -f "$KEYS" ]] || { echo "ERROR: keys file $KEYS not found" >&2; exit 1; }

# ── Safety: refuse the system disk and anything mounted ─────────────────────
DEVNAME=$(basename "$DEVICE")
ROOT_DISK=$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" 2>/dev/null || true)
if [[ "$DEVNAME" == "$ROOT_DISK" ]]; then
  echo "ERROR: $DEVICE holds the running system. Aborting." >&2; exit 1
fi
if lsblk -no MOUNTPOINT "$DEVICE" | grep -q '[^[:space:]]'; then
  echo "$DEVICE has mounted partitions:"; lsblk -o NAME,MOUNTPOINT "$DEVICE"
  read -rp "Unmount them and continue? [y/N] " a; [[ "$a" =~ ^[yY]$ ]] || exit 1
  lsblk -lno NAME,MOUNTPOINT "$DEVICE" | awk '$2!=""{print "/dev/"$1}' | xargs -r sudo umount
fi

lsblk -d -o NAME,SIZE,RM,TRAN,MODEL "$DEVICE"
[[ "$(lsblk -dno RM "$DEVICE")" == "1" ]] || echo "WARNING: $DEVICE is not flagged removable."
read -rp "ERASE $DEVICE and write $NODE? Type the device name ($DEVNAME) to confirm: " a
[[ "$a" == "$DEVNAME" ]] || { echo "Aborted."; exit 1; }

# Ask for Wi-Fi before the long write so the operator can walk away.
if [[ $WIFI -eq 1 ]]; then
  read -rp "Wi-Fi SSID: " SSID
  read -rsp "Wi-Fi password: " PSK; echo
fi

echo "== Writing image"
zstdcat "$(readlink -f "$IMG")" | sudo dd of="$DEVICE" bs=4M status=progress conv=fsync oflag=direct
sync

# ── Boot-partition drop-ins ─────────────────────────────────────────────────
if [[ $WIFI -eq 1 || -n "$KEYS" ]]; then
  sudo partprobe "$DEVICE" 2>/dev/null || true; sleep 2
  case "$DEVNAME" in mmcblk*|nvme*|loop*) P1="${DEVICE}p1" ;; *) P1="${DEVICE}1" ;; esac
  MNT=$(mktemp -d)
  sudo mount "$P1" "$MNT"
  sudo mkdir -p "$MNT/vibertas"
  if [[ $WIFI -eq 1 ]]; then
    printf 'SSID=%q\nPSK=%q\n' "$SSID" "$PSK" | sudo tee "$MNT/vibertas/wifi.env" >/dev/null
    echo "   wifi.env written for $SSID"
  fi
  if [[ -n "$KEYS" ]]; then
    sudo cp "$KEYS" "$MNT/vibertas/authorized_keys"
    echo "   extra SSH keys written"
  fi
  sudo umount "$MNT"; rmdir "$MNT"
fi

echo
echo "== Done. Put the card in the Pi, connect Ethernet (or the Wi-Fi above), power on."
echo "   First boot grows the root partition and creates the node identity (~1–2 min)."
echo "   Then:  ssh -i ~/.ssh/vibertas_ed25519 vibertas@vibertas.local"
echo "          vibertas-status"
