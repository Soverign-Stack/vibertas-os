{ config, lib, pkgs, ... }:

# ── Tailscale role ──────────────────────────────────────────────────────────
# Lets the operator reach a node from anywhere on their tailnet without
# opening ports. No key is baked in: on the node, run
#   sudo tailscale up --ssh=false
# and open the printed login URL. SSH stays key-only (OpenSSH, not Tailscale SSH).

{
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };

  networking.firewall = {
    trustedInterfaces = [ "tailscale0" ];
    allowedUDPPorts = [ config.services.tailscale.port ];
  };

  environment.systemPackages = [ pkgs.tailscale ];
}
