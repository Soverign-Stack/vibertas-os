{
  description = "Vibertas OS — Sovereign Node Operating System v1";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
  };

  outputs = { self, nixpkgs, nixos-hardware }:
    let
      # Shared specialArgs passed to every node
      sharedArgs = {
        # NATS cluster address — master node's LAN IP
        # Update this to your actual master Pi IP after first boot
        natsClusterHost = "192.168.1.100";
        natsClusterPort = 4222;

        # APN binary path — deployed separately via scripts/deploy-binaries.sh
        apnBinaryPath = "/opt/vibertas/bin/apn_node";
        dashboardBinaryPath = "/opt/vibertas/bin/server";
        dashboardFrontendPath = "/opt/vibertas/frontend/dist";
      };
    in
    {
      # ── Node Configurations ────────────────────────────────────────────────

      nixosConfigurations = {

        # Master node — Pi 4B 8GB
        # Runs: NATS server, Pythia router, Dashboard, Ollama (phi-3-mini)
        vibertas-master = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = sharedArgs // { nodeName = "vibertas-master"; };
          modules = [
            nixos-hardware.nixosModules.raspberry-pi-4
            ./modules/vibertas-base.nix
            ./modules/vibertas-nats.nix
            ./modules/vibertas-apn.nix
            ./modules/vibertas-ollama.nix
            ./modules/vibertas-dashboard.nix
            ./nodes/master.nix
          ];
        };

        # Worker A — Pi 4B 8GB
        # Runs: APN worker, Ollama (qwen2.5:1.5b)
        vibertas-worker-a = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = sharedArgs // { nodeName = "vibertas-worker-a"; };
          modules = [
            nixos-hardware.nixosModules.raspberry-pi-4
            ./modules/vibertas-base.nix
            ./modules/vibertas-apn.nix
            ./modules/vibertas-ollama.nix
            ./nodes/worker-a.nix
          ];
        };

        # Worker B — Pi 4B 4GB
        # Runs: APN worker, Ollama (qwen2.5:0.5b — fits in 4GB)
        vibertas-worker-b = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = sharedArgs // { nodeName = "vibertas-worker-b"; };
          modules = [
            nixos-hardware.nixosModules.raspberry-pi-4
            ./modules/vibertas-base.nix
            ./modules/vibertas-apn.nix
            ./modules/vibertas-ollama.nix
            ./nodes/worker-b.nix
          ];
        };

      };

      # ── SD Card Image Builds ───────────────────────────────────────────────
      # Run: nix build .#images.vibertas-master
      # Produces: result/sd-image/nixos-*.img.zst
      images = nixpkgs.lib.mapAttrs
        (name: cfg: cfg.config.system.build.sdImage)
        self.nixosConfigurations;

    };
}
