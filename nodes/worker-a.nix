{ config, lib, natsClusterHost, natsClusterPort, ... }:

# ── Vibertas Worker A ──────────────────────────────────────────────────────
# Hardware: Raspberry Pi 4B 8GB
# Role:     APN worker node, Ollama inference (medium model)
# Hostname: vibertas-worker-a

{
  networking = {
    hostName = "vibertas-worker-a";

    interfaces.eth0.ipv4.addresses = [{
      address      = "192.168.1.101";
      prefixLength = 24;
    }];
    defaultGateway = "192.168.1.1";
  };

  # NATS: client — connects to master as cluster seed
  services.nats.enable = false;  # workers don't run NATS server

  # Ollama: medium model — 8GB, faster responses than phi-3
  services.vibertas.ollama.model = "qwen2.5:1.5b";
}
