#!/usr/bin/env bash
# deploy-binaries.sh
# Copies cross-compiled APN + Dashboard binaries to Vibertas nodes
# Run from: /home/pythia/pcg-cc-mcp after building for aarch64

set -euo pipefail

NODES=(
  "vibertas@192.168.1.100"   # master
  "vibertas@192.168.1.101"   # worker-a
  "vibertas@192.168.1.102"   # worker-b
)

BINARY_DIR="/home/pythia/pcg-cc-mcp/target/aarch64-unknown-linux-gnu/debug"
FRONTEND_DIR="/home/pythia/pcg-cc-mcp/frontend/dist"

echo "=== Vibertas Binary Deploy ==="

# ── Step 1: Build for aarch64 ─────────────────────────────────────────────
echo ""
echo "Building aarch64 binaries..."
cd /home/pythia/pcg-cc-mcp
rustup target add aarch64-unknown-linux-gnu 2>/dev/null || true
touch crates/db/src/lib.rs
cargo build -p server --target aarch64-unknown-linux-gnu
# cargo build -p apn_node --target aarch64-unknown-linux-gnu  # uncomment when apn_node is its own crate

# ── Step 2: Deploy to each node ───────────────────────────────────────────
for NODE in "${NODES[@]}"; do
  echo ""
  echo "→ Deploying to $NODE..."

  # Create dirs
  ssh "$NODE" "mkdir -p /opt/vibertas/bin /opt/vibertas/frontend/dist"

  # Copy server binary
  scp "$BINARY_DIR/server" "$NODE:/opt/vibertas/bin/server"

  # Copy APN node binary (when built separately)
  # scp "$BINARY_DIR/apn_node" "$NODE:/opt/vibertas/bin/apn_node"

  echo "  ✓ Binaries copied"
done

# ── Step 3: Deploy frontend to master only ────────────────────────────────
MASTER="${NODES[0]}"
echo ""
echo "→ Deploying frontend dist to $MASTER..."
rsync -az --delete "$FRONTEND_DIR/" "$MASTER:/opt/vibertas/frontend/dist/"
echo "  ✓ Frontend copied"

# ── Step 4: Restart services ──────────────────────────────────────────────
echo ""
echo "→ Restarting services..."
for NODE in "${NODES[@]}"; do
  ssh "$NODE" "sudo systemctl restart vibertas-apn.service || true"
done
ssh "$MASTER" "sudo systemctl restart vibertas-dashboard.service || true"

echo ""
echo "=== Deploy complete ==="
echo "Dashboard: http://192.168.1.100:3000"
echo "NATS:      nats://192.168.1.100:4222"
echo ""
echo "Check logs:"
echo "  ssh vibertas@192.168.1.100 'journalctl -u vibertas-dashboard -f'"
echo "  ssh vibertas@192.168.1.100 'journalctl -u vibertas-apn -f'"
