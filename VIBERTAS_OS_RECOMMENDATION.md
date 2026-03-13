# Vibertas OS — Architecture Recommendation
**Date:** 2026-03-12
**Status:** Planning / Pre-Development

---

## Vision

Vibertas OS is not a general-purpose operating system. It is a **purpose-built sovereign node OS** that:

- Boots into an APN mesh participant automatically
- Prioritizes intranetwork (mesh) traffic before routing through the legacy web
- Runs the PCG Sovereign Stack (NATS, PCG server, SQLite, frontend serving, APN node)
- Manages itself declaratively — nodes update, recover, and reconfigure without manual intervention
- Runs on PCG-designed hardware devices as well as commodity hardware (Pi 4, x86_64)

---

## Recommended Foundation: NixOS

### Why NixOS

NixOS is a Linux distribution where the entire operating system — every package, service, configuration file, and kernel parameter — is declared as code and reproducibly built from that declaration.

**Key properties that align with Vibertas goals:**

- **Declarative** — the entire OS is a git repository. Every node's configuration is code.
- **Reproducible** — two nodes with the same config are functionally identical.
- **Atomic updates** — apply a new config, roll back instantly if health check fails.
- **Multi-architecture** — same config targets x86_64 and aarch64 (Pi 4, Jetson, custom boards).
- **Image generation** — produces SD card images, USB installers, cloud images from the same config.
- **OTA-ready** — nodes can pull new configurations and rebuild themselves over the mesh.

### Why Not the Alternatives

| Path | Verdict |
|------|---------|
| Build a distro from scratch (Yocto/Buildroot) | Months of work before anything boots. Right destination, wrong starting point. |
| Container-native OS (Talos/Flatcar) | Assumes Kubernetes/cloud-native patterns. Misaligned with NATS mesh architecture. |
| Standard Ubuntu/Debian minimal | Works short-term but no declarative guarantees, no atomic updates, no reproducibility. |

---

## Architecture

```
[Vibertas Device / Client Browser]
         │
         ▼
[Mesh Gateway (per-node)]
   • mDNS peer discovery
   • Mesh-first DNS resolver (.apn / .mesh TLD)
   • NATS service registry lookup
   • HTTP reverse proxy → local or peer node
         │
         ▼
[Service Registry — via NATS]
   apn.registry.announce
   apn.registry.heartbeat (15s)
   apn.routing.request
   apn.content.sync
         │
         ▼
[Content Store — mesh-replicated]
   • Frontend build artifacts
   • Static assets (content-addressed)
   • Replicated to all active nodes via NATS
         │
         ▼
[Legacy WAN Gateway]   ← only when mesh cannot serve
   • Cloudflare tunnel (existing)
   • Outbound only
```

---

## Development Stages

### Stage 1 — Vibertas Config (weeks)
Create a NixOS flake that declares:
- NATS server (mesh backbone)
- APN node binary
- PCG server binary
- Mesh DNS resolver (CoreDNS with `.apn` zone)
- Mesh HTTP gateway
- Systemd services wiring it all together
- Networking: mesh interfaces preferred, WAN as fallback

Test target: Raspberry Pi 4 (aarch64-linux) + VM (x86_64-linux)

```nix
# vibertas-node.nix — the entire node, declared
{
  vibertas.apn.enable = true;
  vibertas.apn.role = "provider";
  vibertas.mesh.offline-first = true;
  vibertas.stack.server.enable = true;
  vibertas.stack.nats.enable = true;
}
```

### Stage 2 — Hardware Image Pipeline
Use `nixos-generators` to produce:
- SD card images for ARM hardware (Pi 4, Pi 5, Jetson)
- USB installer images for x86_64 devices
- First-boot provisioning flow (mesh credentials, APN join)

### Stage 3 — OTA Updates via Mesh
- Nodes subscribe to `apn.updates.vibertas` on NATS
- New config version published → nodes pull and run `nixos-rebuild switch`
- Automatic rollback if post-update health check fails
- No manual intervention required

### Stage 4 — Vibertas Hardware
Once software stack is stable:
- Select SoC (Rockchip RK3588, Broadcom BCM2712, or custom)
- Define hardware target as a NixOS module (device tree, kernel modules, NPU drivers)
- Same software stack drops onto new hardware by adding a hardware target module

### Stage 5 — Vibertas Desktop (workstations)
- Minimal Wayland compositor (Hyprland or Sway)
- Mesh-aware browser configuration
- APN-native application launcher
- VIBE wallet integration at OS level

---

## Raspberry Pi 4 Test Plan

Hardware available: Raspberry Pi 4 units (quantity TBD, 4GB+ RAM preferred)

### Step 1 — Flash NixOS aarch64 minimal image
```bash
wget https://hydra.nixos.org/job/nixos/release-24.11/nixos.sd_image.aarch64-linux/latest/download/1
sudo dd if=nixos-*.img of=/dev/sdX bs=4M status=progress
```

### Step 2 — Cross-compile PCG stack for aarch64
```bash
rustup target add aarch64-unknown-linux-gnu
sudo apt install gcc-aarch64-linux-gnu
cd /home/pythia/pcg-cc-mcp
cargo build -p server --target aarch64-unknown-linux-gnu
```

### Step 3 — Write Vibertas NixOS flake
```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
  };

  outputs = { self, nixpkgs, nixos-hardware }: {
    nixosConfigurations.vibertas-node-01 = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        nixos-hardware.nixosModules.raspberry-pi-4
        ./modules/vibertas-base.nix
        ./nodes/node-01.nix
      ];
    };
  };
}
```

### Step 4 — Multi-node mesh test
- Node 1: runs PCG server, serves dashboard
- Node 2: routes requests to Node 1 via NATS service registry
- Kill Node 1: Node 2 detects via heartbeat failure, traffic fails over
- This is the first real mesh validation

---

## Key Insight

> Vibertas OS is not a kernel project — it is a configuration project.

The hard problems are not in the kernel. They are in ensuring every node has exactly the right software in exactly the right configuration, that nodes can update themselves safely over the mesh, that new hardware can be provisioned identically without manual work, and that any node's state can be fully audited at any time.

NixOS solves all of these. The "Vibertas" layer is a NixOS module set — a collection of `.nix` modules that express the PCG Sovereign Stack as first-class OS-level services. The stack runs on any compatible hardware by targeting it in the flake.

---

## Applications to Host on the Mesh

- PCG Dashboard (`dashboard.powerclubglobal.com`)
- Vibeland
- Client projects (Sirak Studios, etc.)
- APN marketplace
- Vibertas device management console

All served mesh-first. WAN only when the mesh cannot satisfy the request.

---

## Next Steps (when ready to begin)

1. Confirm Pi 4 hardware specs (RAM, SD card size)
2. Cross-compile PCG server for aarch64 — validates binaries work on target hardware
3. Flash NixOS minimal to one Pi 4 — validates boot
4. Write `vibertas-base.nix` module with NATS + PCG server + APN node as systemd services
5. Boot, SSH in, verify all services start
6. Add second Pi 4, test NATS cluster + service registry
7. Route dashboard traffic through the mesh between the two nodes
