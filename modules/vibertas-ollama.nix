{ config, lib, pkgs, ... }:

# Ollama inference service
# Model is configured per-node in nodes/*.nix via
#   services.vibertas.ollama.model = "qwen2.5:0.5b";

{
  options.services.vibertas.ollama = {
    model = lib.mkOption {
      type = lib.types.str;
      default = "qwen2.5:0.5b";
      description = "Ollama model to pull and serve on this node";
    };
    accel = lib.mkOption {
      type = lib.types.enum [ "cpu" "rocm" "vulkan" ];
      default = "cpu";
      description = "cpu = Pi / no GPU; rocm = Omega AMD Radeon/Instinct; vulkan = fallback GPU path";
    };
  };

  config = {
    services.ollama = {
      enable = true;
      host = "127.0.0.1";  # LAN access via APN proxy only — not exposed directly
      port = 11434;
      home = "/var/lib/ollama";

      package = {
        cpu = pkgs.ollama-cpu;
        rocm = pkgs.ollama-rocm;
        vulkan = pkgs.ollama-vulkan;
      }.${config.services.vibertas.ollama.accel};
    };

    # Pull the configured model after Ollama starts
    systemd.services.vibertas-ollama-pull = {
      description = "Pull Vibertas Ollama Model";
      wantedBy = [ "multi-user.target" ];
      after = [ "ollama.service" ];
      requires = [ "ollama.service" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "ollama";
        ExecStart = "${pkgs.ollama}/bin/ollama pull ${config.services.vibertas.ollama.model}";
        TimeoutStartSec = "600";  # 10 min — model download on first boot
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };
  };
}
