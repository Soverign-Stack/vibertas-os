{
  description = "Vibertas OS — sovereign node operating system";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
  };

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;

      # node = base + hardware profile + roles + per-node overrides
      mkNode = { name, hardware, roles ? [ ], extra ? [ ], args ? { } }:
        lib.nixosSystem {
          specialArgs = {
            nodeName = name;
            natsClusterHost = "192.168.1.100";
            natsClusterPort = 4222;
            apnBinaryPath = "/opt/vibertas/bin/apn_node";
            dashboardBinaryPath = "/opt/vibertas/bin/server";
            dashboardFrontendPath = "/opt/vibertas/frontend/dist";
          } // args;
          modules = [ ./modules/vibertas-base.nix hardware ] ++ roles ++ extra;
        };

      roles = {
        nats = ./modules/vibertas-nats.nix;
        apn = ./modules/vibertas-apn.nix;
        ollama = ./modules/vibertas-ollama.nix;
        dashboard = ./modules/vibertas-dashboard.nix;
        tailscale = ./modules/vibertas-tailscale.nix;
      };
    in
    {
      nixosConfigurations = {

        # ── Generic distribution image ─────────────────────────────────────
        # Boots any Pi 3/4/400, gets DHCP, publishes vibertas.local, creates
        # its node identity. Configure further with nixos-rebuild afterwards.
        vibertas-pi = mkNode {
          name = "vibertas";
          hardware = ./hardware/pi.nix;
          roles = with roles; [ tailscale ];
        };

        # ── Pi running an APN node (first field pilot, Dec 2026) ───────────
        # Same as vibertas-pi plus the apn role. Switch a flashed Pi to it
        # with: sudo nixos-rebuild switch --flake .#vibertas-pi-apn
        # after copying apn_node to /opt/vibertas/bin.
        vibertas-pi-apn = mkNode {
          name = "vibertas";
          hardware = ./hardware/pi.nix;
          roles = with roles; [ tailscale apn ];
        };

        # ── March 2026 test-cluster layout (roles need APN/dashboard binaries
        #    in /opt/vibertas/bin; not yet packaged) ──────────────────────────
        vibertas-master = mkNode {
          name = "vibertas-master";
          hardware = ./hardware/pi.nix;
          roles = with roles; [ nats apn ollama dashboard ];
          extra = [ ./nodes/master.nix ];
        };
        vibertas-worker-a = mkNode {
          name = "vibertas-worker-a";
          hardware = ./hardware/pi.nix;
          roles = with roles; [ apn ollama ];
          extra = [ ./nodes/worker-a.nix ];
        };
        vibertas-worker-b = mkNode {
          name = "vibertas-worker-b";
          hardware = ./hardware/pi.nix;
          roles = with roles; [ apn ollama ];
          extra = [ ./nodes/worker-b.nix ];
        };
      };

      # nix build .#images.vibertas-pi  →  result/sd-image/vibertas-os-*.img.zst
      images = lib.mapAttrs
        (_: cfg: cfg.config.system.build.sdImage)
        self.nixosConfigurations;
    };
}
