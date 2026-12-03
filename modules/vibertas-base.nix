{ config, lib, pkgs, nodeName, ... }:

# ── Vibertas base ───────────────────────────────────────────────────────────
# Hardware-agnostic. Every Vibertas node (Pi, Omega Forge/Bastion/Citadel,
# VM) imports this; hardware/*.nix supplies boot + disks, roles add services.

let
  release = "0.1.0-pi-alpha";

  # First-boot node identity. Independent of the APN binary: the node owns
  # an Ed25519 key from its first second of life; APN imports it later.
  identityInit = pkgs.writeShellScript "vibertas-identity-init" ''
    set -eu
    dir=/var/lib/vibertas/identity
    install -d -m 0700 -o vibertas -g vibertas "$dir"
    if [ ! -f "$dir/node_ed25519" ]; then
      ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" \
        -C "vibertas-node" -f "$dir/node_ed25519"
      pub=$(cut -d' ' -f2 "$dir/node_ed25519.pub")
      node_id=$(printf '%s' "$pub" | ${pkgs.coreutils}/bin/sha256sum | cut -c1-40)
      # This is the OS host identity. The APN identity and its secret claim
      # code belong to apn_node (see vibertas-apn.nix); a claim code derived
      # from the public node id would let anyone who sees the id claim it.
      ${pkgs.jq}/bin/jq -n \
        --arg node_id "$node_id" --arg public_key "$pub" \
        --arg created "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg release "${release}" \
        '{node_id:$node_id, key_type:"ed25519", public_key:$public_key,
          created_at:$created, os_release:$release}' \
        > "$dir/node.json"
      chown vibertas:vibertas "$dir"/*
      chmod 0600 "$dir/node_ed25519"
      chmod 0644 "$dir/node_ed25519.pub" "$dir/node.json"
      echo "Vibertas: new host identity $node_id"
    else
      echo "Vibertas: node identity present ($(${pkgs.jq}/bin/jq -r .node_id "$dir/node.json"))"
    fi
  '';

  # Operator drop-ins on the FAT boot partition (readable from any laptop):
  #   vibertas/authorized_keys   extra SSH public keys for user `vibertas`
  #   vibertas/wifi.env          SSID=... and PSK=...  (WPA2/WPA3-personal)
  provisionInit = pkgs.writeShellScript "vibertas-provision" ''
    set -eu
    src=/boot/firmware/vibertas
    install -d -m 0755 /var/lib/vibertas/ssh
    if [ -f "$src/authorized_keys" ]; then
      install -m 0644 "$src/authorized_keys" /var/lib/vibertas/ssh/authorized_keys
      echo "Vibertas: imported SSH keys from boot partition"
    fi
    if [ -f "$src/wifi.env" ]; then
      SSID=""; PSK=""
      # shellcheck disable=SC1090
      . "$src/wifi.env"
      if [ -n "$SSID" ] && ! ${pkgs.networkmanager}/bin/nmcli -t -f NAME connection show | grep -qx vibertas-wifi; then
        ${pkgs.networkmanager}/bin/nmcli connection add type wifi con-name vibertas-wifi \
          ssid "$SSID" wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PSK" \
          connection.autoconnect yes
        ${pkgs.networkmanager}/bin/nmcli connection up vibertas-wifi || true
        echo "Vibertas: Wi-Fi profile created for $SSID"
      fi
    fi
  '';

  # `vibertas-status` — one-screen node summary for the operator.
  statusCmd = pkgs.writeShellScriptBin "vibertas-status" ''
    id=/var/lib/vibertas/identity/node.json
    echo "Vibertas OS ${release}  —  $(hostname)"
    if [ -r "$id" ]; then
      echo "  host id     $(${pkgs.jq}/bin/jq -r .node_id "$id")"
    else
      echo "  host id     (not generated yet)"
    fi
    apn=/opt/vibertas/bin/apn_node
    if [ -x "$apn" ]; then
      apn_env="APN_DATA_DIR=/var/lib/vibertas/apn"
      if [ "$(id -un)" = vibertas ]; then
        echo "  apn         $(env $apn_env $apn status 2>&1 | tr '\n' ' ')"
        echo "  claim code  $(env $apn_env $apn claim-code 2>&1 | tail -1)"
      else
        echo "  apn         run as user vibertas to see node status and claim code"
      fi
    else
      echo "  apn         apn_node not installed in /opt/vibertas/bin"
    fi
    echo "  addresses   $(${pkgs.iproute2}/bin/ip -4 -br addr | grep -v '^lo' | ${pkgs.gawk}/bin/awk '{print $1"="$3}' | tr '\n' ' ')"
    echo "  uptime     $(uptime)"
    echo "  disk        $(df -h / | ${pkgs.gawk}/bin/awk 'NR==2{print $3" used / "$2}')"
    echo "  memory      $(free -h | ${pkgs.gawk}/bin/awk '/Mem:/{print $3" used / "$2}')"
  '';
in
{
  # ── Identity of the OS itself ─────────────────────────────────────────────
  system.nixos.distroName = "Vibertas OS";
  system.nixos.distroId = "vibertas";
  environment.etc."vibertas/release".text = release + "\n";

  # ── Networking ────────────────────────────────────────────────────────────
  networking = {
    hostName = lib.mkDefault nodeName;
    networkmanager.enable = true;   # Ethernet DHCP out of the box, Wi-Fi via drop-in
    # Mesh DNS (.apn/.mesh via local CoreDNS) arrives with the mesh role.
    # Until then use DHCP-provided resolvers.

    firewall = {
      enable = true;
      allowedTCPPorts = [ 22 ];      # roles open their own ports
      allowedUDPPorts = [ 5353 ];    # mDNS
    };
  };

  # mDNS — reachable as <hostname>.local without any DNS server
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    publish = {
      enable = true;
      addresses = true;
      workstation = true;
    };
  };

  # ── SSH: key-only ─────────────────────────────────────────────────────────
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
    # Keys dropped on the boot partition (see provisionInit)
    authorizedKeysFiles = [ "/var/lib/vibertas/ssh/authorized_keys" ];
  };

  users.mutableUsers = false;
  users.groups.vibertas = { };
  users.users.vibertas = {
    isNormalUser = true;
    group = "vibertas";
    extraGroups = [ "wheel" "networkmanager" ];
    # Keys baked into every image: keys/authorized_keys in this repo.
    openssh.authorizedKeys.keyFiles = [ ../keys/authorized_keys ];
  };
  security.sudo.wheelNeedsPassword = false;

  # ── Nix: flakes on, remote deploys from the workstation allowed ───────────
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "root" "@wheel" ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # ── Packages ──────────────────────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    statusCmd
    curl wget git htop jq sqlite vim
    natscli            # mesh debugging
    usbutils pciutils  # hardware inspection
  ];

  # ── State directories ─────────────────────────────────────────────────────
  systemd.tmpfiles.rules = [
    "d /var/lib/vibertas      0755 vibertas vibertas -"
    "d /var/lib/vibertas/ssh  0755 root     root     -"
    "d /opt/vibertas          0755 vibertas vibertas -"
    "d /opt/vibertas/bin      0755 vibertas vibertas -"
  ];

  # ── First boot ────────────────────────────────────────────────────────────
  systemd.services.vibertas-identity-init = {
    description = "Vibertas node identity (Ed25519)";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = identityInit;
      StandardOutput = "journal+console";
    };
  };

  systemd.services.vibertas-provision = {
    description = "Vibertas boot-partition provisioning (SSH keys, Wi-Fi)";
    wantedBy = [ "multi-user.target" ];
    after = [ "NetworkManager.service" "local-fs.target" ];
    wants = [ "NetworkManager.service" ];
    before = [ "sshd.service" ];
    unitConfig.ConditionPathIsDirectory = "/boot/firmware/vibertas";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = provisionInit;
      StandardOutput = "journal+console";
    };
  };

  # Console banner shows how to reach the node.
  services.getty.helpLine = lib.mkForce ''

    Vibertas OS ${release}   IP: \4   ssh vibertas@\n.local
    Run `vibertas-status` after login for node status and APN claim code.
  '';

  # ── Locale / Time ─────────────────────────────────────────────────────────
  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  system.stateVersion = "26.05";
}
