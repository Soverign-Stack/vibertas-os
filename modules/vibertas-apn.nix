{ config, lib, pkgs, apnBinaryPath, nodeName, ... }:

# APN node role. Runs the apn_node binary from apn-core
# (rust/alpha-protocol-core, `cargo zigbuild --release --bin apn_node
#  --target aarch64-unknown-linux-musl`), copied to apnBinaryPath.
#
# apn_node owns the node's APN identity (Ed25519 + recovery phrase) and its
# secret claim code, both kept in APN_DATA_DIR. Read the claim code with
#   sudo -u vibertas APN_DATA_DIR=/var/lib/vibertas/apn apn_node claim-code
# or simply `vibertas-status`.
#
# Relay settings and credentials are NOT baked into the image. Put them in
# /var/lib/vibertas/apn/relay.env (mode 0600, owner vibertas):
#   APN_RELAY_URL=tls://nonlocal.info:4222
#   APN_RELAY_CREDS=/var/lib/vibertas/apn/relay.creds
# Without that file the node uses apn_node's default relay.
let
  dataDir = "/var/lib/vibertas/apn";
in
{
  systemd.tmpfiles.rules = [
    "d ${dataDir} 0700 vibertas vibertas -"
  ];

  systemd.services.vibertas-apn = {
    description = "Vibertas APN Node";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    # The binary is copied in after flashing; don't crash-loop before then.
    unitConfig.ConditionPathExists = apnBinaryPath;

    environment = {
      APN_NODE_NAME = nodeName;
      APN_DATA_DIR = dataDir;
      APN_LOG = "info";
    };

    serviceConfig = {
      Type = "simple";
      User = "vibertas";
      Group = "vibertas";
      EnvironmentFile = "-${dataDir}/relay.env";
      ExecStart = "${apnBinaryPath} run --capabilities relay,compute,storage";
      Restart = "on-failure";
      RestartSec = "10s";

      MemoryMax = "256M";
      CPUQuota = "25%";

      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ReadWritePaths = [ dataDir ];
    };
  };

  # apn_node only makes outbound connections to the relay; no ports to open.
}
