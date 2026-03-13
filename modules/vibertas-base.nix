{ config, lib, pkgs, nodeName, ... }:

{
  # ── Boot ──────────────────────────────────────────────────────────────────
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;

  # ── Filesystem ────────────────────────────────────────────────────────────
  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  # ── Networking ────────────────────────────────────────────────────────────
  networking = {
    hostName = nodeName;

    # Mesh-first: prefer LAN, WAN is fallback only
    nameservers = [
      "127.0.0.1"    # local CoreDNS (.apn/.mesh resolution)
      "1.1.1.1"      # WAN fallback
    ];

    firewall = {
      enable = true;
      allowedTCPPorts = [
        22     # SSH
        3000   # Dashboard
        4222   # NATS client
        6222   # NATS cluster (inter-node)
        8333   # APN node API
        11434  # Ollama inference
      ];
      allowedUDPPorts = [
        5353   # mDNS
      ];
    };
  };

  # mDNS — nodes discover each other on LAN without DNS server
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    publish = {
      enable = true;
      addresses = true;
      workstation = true;
    };
  };

  # ── SSH ───────────────────────────────────────────────────────────────────
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Add your public key here — same key for all nodes
  users.users.vibertas = {
    isNormalUser = true;
    extraGroups = [ "wheel" "docker" ];
    openssh.authorizedKeys.keys = [
      # REPLACE with your actual SSH public key
      "ssh-ed25519 AAAA... your-key-here"
    ];
  };

  security.sudo.wheelNeedsPassword = false;

  # ── System Packages ───────────────────────────────────────────────────────
  environment.systemPackages = with pkgs; [
    curl
    wget
    git
    htop
    jq
    sqlite
    natscli   # nats CLI for debugging mesh
    vim
  ];

  # ── Vibertas Data Directory ───────────────────────────────────────────────
  systemd.tmpfiles.rules = [
    "d /opt/vibertas          0755 vibertas vibertas -"
    "d /opt/vibertas/bin      0755 vibertas vibertas -"
    "d /opt/vibertas/data     0755 vibertas vibertas -"
    "d /opt/vibertas/frontend 0755 vibertas vibertas -"
    "d /var/lib/vibertas      0755 vibertas vibertas -"
  ];

  # ── First-Boot Identity Generation ────────────────────────────────────────
  # Generates unique Ed25519 keypair on first boot if not present
  systemd.services.vibertas-identity-init = {
    description = "Vibertas Node Identity Initialization";
    wantedBy = [ "multi-user.target" ];
    before = [ "vibertas-apn.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "vibertas";
    };
    script = ''
      IDENTITY_FILE="/var/lib/vibertas/node_identity.json"
      if [ ! -f "$IDENTITY_FILE" ]; then
        echo "Generating new node identity for ${nodeName}..."
        # APN node generates its own identity on first run with --init flag
        /opt/vibertas/bin/apn_node --init --identity-path "$IDENTITY_FILE" || true
        echo "Node identity created."
      else
        echo "Node identity already exists, skipping."
      fi
    '';
  };

  # ── Locale / Time ─────────────────────────────────────────────────────────
  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  # ── Raspberry Pi 4 Hardware ───────────────────────────────────────────────
  hardware = {
    enableRedistributableFirmware = true;
    raspberry-pi."4".apply-overlays-dtmerge.enable = true;
  };

  # GPU memory split — give more to CPU for inference workloads
  hardware.raspberry-pi."4".fkms-3d.enable = false;

  system.stateVersion = "24.11";
}
