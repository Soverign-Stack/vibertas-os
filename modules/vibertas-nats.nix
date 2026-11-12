{ config, lib, pkgs, ... }:

{
  # NATS server — mesh backbone
  # Only runs on the master node
  services.nats = {
    enable = true;
    settings = {
      # Server identity
      server_name = lib.mkForce config.networking.hostName;
      host = "0.0.0.0";
      port = 4222;

      # JetStream — persistent messaging for VIBE settlement records
      jetstream = {
        enabled = true;
        store_dir = "/var/lib/nats/jetstream";
        max_memory_store = 536870912;   # 512MB
        max_file_store   = 5368709120; # 5GB
      };

      # Cluster config for multi-node NATS
      cluster = {
        name = "vibertas-mesh";
        host = "0.0.0.0";
        port = 6222;
        # Routes populated per-node in nodes/worker-*.nix
      };

      # Logging
      logtime = true;
      max_payload = 8388608; # 8MB — allows inference response payloads
    };
  };

  systemd.services.nats = {
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
  };

  # JetStream data dir
  systemd.tmpfiles.rules = [
    "d /var/lib/nats            0755 nats nats -"
    "d /var/lib/nats/jetstream  0755 nats nats -"
  ];

  networking.firewall.allowedTCPPorts = [ 4222 6222 ];  # NATS client + cluster
}
