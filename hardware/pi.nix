{ config, lib, pkgs, modulesPath, ... }:

# ── Raspberry Pi hardware profile (Pi 3B/3B+, Pi 4B, Pi 400, CM4) ──────────
#
# Uses the generic NixOS aarch64 SD image: mainline kernel + U-Boot +
# Raspberry Pi firmware. Everything is in cache.nixos.org, so building the
# image on an x86_64 workstation needs only light emulation, not a kernel
# compile.
#
# Pi 5 / CM5 is NOT covered by this profile — it needs the vendor kernel and
# boot firmware (nixos-raspberrypi flake). That will be hardware/pi5.nix.

{
  imports = [
    "${modulesPath}/installer/sd-card/sd-image-aarch64.nix"
  ];

  nixpkgs.hostPlatform = "aarch64-linux";

  # Brings in Broadcom Wi-Fi/Bluetooth firmware (brcmfmac) among others.
  hardware.enableRedistributableFirmware = true;

  image.baseName = lib.mkForce "vibertas-os-${config.system.nixos.release}-pi";
  sdImage.compressImage = true;    # result/sd-image/*.img.zst
  # Root partition auto-grows to fill the card on first boot (sd-image default).

  # The installer profile pulls in ZFS; we don't use it, and it pins kernels.
  boot.supportedFilesystems.zfs = lib.mkForce false;

  # Mount the FAT firmware partition read-only so first-boot provisioning can
  # read files the operator drops on it (SSH keys, Wi-Fi). sd-image declares
  # it `noauto`; we want it mounted on every boot.
  fileSystems."/boot/firmware".options = lib.mkForce [ "nofail" "ro" "umask=0022" ];

  # SD cards are slow and wear out — keep logs and swap in RAM.
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };
  services.journald.extraConfig = ''
    SystemMaxUse=200M
  '';
  # Serial + HDMI consoles are already set by sd-image-aarch64.nix.
}
