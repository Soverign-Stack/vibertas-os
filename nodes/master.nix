{ config, lib, natsClusterHost, ... }:

# ── Vibertas Master Node ───────────────────────────────────────────────────
# Hardware: Raspberry Pi 4B 8GB
# Role:     NATS server, Pythia router, PCG Dashboard, Ollama (phi-3-mini)
# Hostname: vibertas-master
# Static IP: set your router to assign 192.168.1.100 to this Pi's MAC
#            OR update natsClusterHost in flake.nix to match your actual IP

{
  networking = {
    hostName = "vibertas-master";

    # Static IP recommended — workers need to find this node
    interfaces.eth0.ipv4.addresses = [{
      address      = "192.168.1.100";
      prefixLength = 24;
    }];
    defaultGateway = "192.168.1.1";
  };

  # NATS: this node IS the cluster seed
  # Workers route to nats://192.168.1.100:4222
  services.nats.settings.cluster.routes = [];  # seed node has no upstream routes

  # Ollama: largest model — 8GB has room for phi-3-mini (3.8B, ~4GB)
  services.vibertas.ollama.model = "phi3:mini";

  # Pythia inference router — TODO: enable when Pythia service module is built
  # services.vibertas.pythia.enable = true;
  # services.vibertas.pythia.role = "router";
}
