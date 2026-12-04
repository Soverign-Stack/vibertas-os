# Vibertas OS

Sovereign node OS for the Omega line, built on NixOS 26.05. Every node is
`base + hardware profile + roles`. Nodes differ only in their Ed25519 identity.

```
modules/vibertas-base.nix    any hardware: SSH (key-only), mDNS, NetworkManager,
                             firewall, node identity, boot-partition provisioning
hardware/pi.nix              Pi 3B/3B+, 4B, 400, CM4 (generic aarch64 SD image)
modules/vibertas-*.nix       roles: nats, apn, ollama (cpu|rocm|vulkan), dashboard
nodes/*.nix                  per-node overrides (March test-cluster layout)
keys/authorized_keys         SSH keys baked into every image
```

Planned hardware profiles: `pi5.nix` (Pi 5 / CM5, vendor kernel) and
`amd-x86.nix` (Forge / Bastion / Citadel, ROCm).

## Flash from any computer (Mac / Windows / Linux)

Tested target: Raspberry Pi 4B 8GB.

1. Download `vibertas-os-*-pi.img.xz` from the repo's
   [Releases](https://github.com/Soverign-Stack/vibertas-os/releases). GitHub builds it
   on every `v*` tag (`.github/workflows/build-image.yml`).
2. Open Raspberry Pi Imager → **Choose OS → Use custom** → pick the `.img.xz`
   → choose the SD card → **Next**. When it offers OS customisation, choose
   **No**: those settings are for Raspberry Pi OS, and Vibertas ignores them.
   balenaEtcher works too.
3. Optional: take the card out and put it back in. A drive called `FIRMWARE`
   appears. Make a folder `vibertas` on it and add:
   - `authorized_keys`: the SSH public key of the computer you'll log in from
     (e.g. the contents of `~/.ssh/id_ed25519.pub`). Not needed from the PCG
     workstation, whose key is already baked in.
   - `wifi.env`: two lines, `SSID=YourNetwork` and `PSK=YourPassword`. Skip
     this if the Pi is on Ethernet.
4. Card in the Pi, Ethernet (or the Wi-Fi above), power on. Give it 1–2 minutes
   on first boot, then `ssh vibertas@vibertas.local`. If `.local` doesn't
   resolve (Windows sometimes), use the IP from your router or the HDMI screen.

## Build and flash a Pi from this workstation

```bash
./scripts/setup-builder.sh            # once, needs sudo: aarch64 emulation for Nix
./scripts/build-image.sh              # → out/vibertas-pi.img.zst
./scripts/flash-node.sh /dev/sdX --wifi        # --wifi is optional; --keys FILE adds SSH keys
```

First boot: the root partition grows, the node creates
`/var/lib/vibertas/identity/{node_ed25519,node.json}` and publishes `vibertas.local`.

```bash
ssh -i ~/.ssh/vibertas_ed25519 vibertas@vibertas.local
vibertas-status                       # node id, claim code, addresses
```

No-rebuild setup: put these on the FAT boot partition, under `vibertas/`:
- `authorized_keys`: extra SSH public keys
- `wifi.env`: `SSID=...` and `PSK=...`

## Join the tailnet (remote management)

The `vibertas-pi` config includes Tailscale. A node flashed from an older image
picks it up by rebuilding itself straight from GitHub (run on the Pi):

```bash
sudo nixos-rebuild switch --flake github:Soverign-Stack/vibertas-os#vibertas-pi
sudo tailscale up            # open the printed URL and approve the node
```

After that the node is reachable from any machine on the tailnet.

## Configure a running node

Edit the flake, then:

```bash
./scripts/deploy.sh vibertas-pi vibertas.local
```

The Pi builds its own config and switches atomically. Roll back with
`sudo nixos-rebuild switch --rollback`, or pick the previous generation at boot.

## Not built yet

- `apn_node` and the Dashboard `server` are not Nix packages. The roles expect
  them in `/opt/vibertas/bin` (`scripts/deploy-binaries.sh`, from March).
- Claim-code enrolment into a Dashboard org.
- Over-the-air updates over NATS, and mesh DNS (`.apn`).
