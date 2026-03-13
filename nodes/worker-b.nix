{ config, lib, natsClusterHost, natsClusterPort, ... }:

# ── Vibertas Worker B ──────────────────────────────────────────────────────
# Hardware: Raspberry Pi 4B 4GB
# Role:     APN worker node, Ollama inference (smallest model)
# Hostname: vibertas-worker-b

{
  networking = {
    hostName = "vibertas-worker-b";

    interfaces.eth0.ipv4.addresses = [{
      address      = "192.168.1.102";
      prefixLength = 24;
    }];
    defaultGateway = "192.168.1.1";
  };

  # NATS: client only
  services.nats.enable = false;

  # Ollama: smallest model — must stay under ~2.5GB RAM to leave room for OS
  services.vibertas.ollama.model = "qwen2.5:0.5b";
}
