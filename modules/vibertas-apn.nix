{ config, lib, pkgs, apnBinaryPath, natsClusterHost, natsClusterPort, nodeName, ... }:

{
  # APN Node — mesh participant, resource advertiser, inference executor
  systemd.services.vibertas-apn = {
    description = "Vibertas APN Node";
    wantedBy = [ "multi-user.target" ];
    after = [
      "network-online.target"
      "vibertas-identity-init.service"
    ];
    wants = [ "network-online.target" ];

    environment = {
      APN_NODE_NAME        = nodeName;
      APN_IDENTITY_PATH    = "/var/lib/vibertas/node_identity.json";
      APN_DATA_DIR         = "/var/lib/vibertas";
      APN_NATS_URL         = "nats://${natsClusterHost}:${toString natsClusterPort}";
      APN_LISTEN_PORT      = "8333";
      APN_OLLAMA_URL       = "http://127.0.0.1:11434";
      APN_LOG_LEVEL        = "info";
      RUST_LOG             = "info,apn=debug";
    };

    serviceConfig = {
      Type          = "simple";
      User          = "vibertas";
      ExecStart     = "${apnBinaryPath} --config /var/lib/vibertas/apn_config.toml";
      Restart       = "on-failure";
      RestartSec    = "5s";

      # Resource limits — leave headroom for Ollama
      MemoryMax     = "512M";
      CPUQuota      = "25%";

      # Security hardening
      NoNewPrivileges = true;
      PrivateTmp      = true;
      ProtectSystem   = "strict";
      ReadWritePaths  = [ "/var/lib/vibertas" "/opt/vibertas/data" ];
    };
  };

  # APN config file — written on deploy
  environment.etc."vibertas/apn_config.toml".text = ''
    [node]
    name = "${nodeName}"
    identity_path = "/var/lib/vibertas/node_identity.json"
    data_dir = "/var/lib/vibertas"

    [network]
    listen_port = 8333
    nats_url = "nats://${natsClusterHost}:${toString natsClusterPort}"

    [mesh]
    relay_url = "nats://nonlocal.info:4222"
    offline_first = true

    [inference]
    ollama_url = "http://127.0.0.1:11434"
    enabled = true

    [economics]
    heartbeat_interval_secs = 30
    vibe_per_heartbeat = 0.1
  '';

  networking.firewall.allowedTCPPorts = [ 8333 ];  # APN node API
}
