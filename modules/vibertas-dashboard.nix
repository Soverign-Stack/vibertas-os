{ config, lib, pkgs, dashboardBinaryPath, dashboardFrontendPath, ... }:

{
  # PCG Dashboard — only runs on master node
  systemd.services.vibertas-dashboard = {
    description = "Vibertas PCG Dashboard";
    wantedBy = [ "multi-user.target" ];
    after = [
      "network-online.target"
      "vibertas-apn.service"
      "nats.service"
    ];
    wants = [ "network-online.target" ];

    environment = {
      HOST                = "0.0.0.0";
      PORT                = "3000";
      DATABASE_URL        = "sqlite:///var/lib/vibertas/db.sqlite";
      FRONTEND_DIST_PATH  = dashboardFrontendPath;
      NATS_URL            = "nats://127.0.0.1:4222";
      RUST_LOG            = "info,server=debug";
      # JWT and API keys loaded from /etc/vibertas/dashboard.env
    };

    serviceConfig = {
      Type          = "simple";
      User          = "vibertas";
      EnvironmentFile = "/etc/vibertas/dashboard.env";
      ExecStart     = dashboardBinaryPath;
      Restart       = "on-failure";
      RestartSec    = "5s";

      # Security
      NoNewPrivileges = true;
      PrivateTmp      = true;
      ProtectSystem   = "strict";
      ReadWritePaths  = [ "/var/lib/vibertas" ];
    };
  };

  # Secrets file — populate with actual values after deploy
  # Contains: JWT_SECRET, ANTHROPIC_API_KEY, etc.
  environment.etc."vibertas/dashboard.env" = {
    mode = "0600";
    text = ''
      # Populate these after first boot
      # scp your .env values here or use: nixos-rebuild with secrets manager
      JWT_SECRET=change-me-on-first-boot
      ADMIN_PASSWORD=change-me-on-first-boot
      ANTHROPIC_API_KEY=
      NORA_LLM_MODEL=claude-sonnet-4-20250514
    '';
  };

  networking.firewall.allowedTCPPorts = [ 3000 ];  # Dashboard
}
