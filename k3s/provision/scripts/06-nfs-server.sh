#!/usr/bin/env bash
# 06-nfs-server.sh — Install a real kernel NFS server on NFS_SERVER_IP and export NFS_EXPORT_PATH
#   Replaces the in-cluster nfs-ganesha-server-and-external-provisioner (single-replica pod
#   pinned to the control-plane node, backed by local-path hostPath storage, with known
#   NFSv4.1 I/O issues). A kernel NFS server on the host is simpler and more reliable;
#   07-addons.sh connects to it via the NFS CSI driver.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"

CLIENT_IPS=("${MASTER_IPS[@]}" "${WORKER_IPS[@]}")

echo "[nfs-server] Target host: $NFS_SERVER_IP"
echo "[nfs-server] Export path: $NFS_EXPORT_PATH"
echo "[nfs-server] Allowed clients: ${CLIENT_IPS[*]}"

ssh $SSH_OPTS "$SSH_USER@$NFS_SERVER_IP" \
  "EXPORT_PATH='$NFS_EXPORT_PATH' CLIENT_IPS='${CLIENT_IPS[*]}' bash -s" <<'REMOTE'
set -euo pipefail

echo "[nfs-server] Installing nfs-kernel-server ..."
sudo apt-get update -qq
sudo apt-get install -y -qq nfs-kernel-server

echo "[nfs-server] Creating export directory: $EXPORT_PATH"
sudo mkdir -p "$EXPORT_PATH"
sudo chown nobody:nogroup "$EXPORT_PATH"
sudo chmod 0777 "$EXPORT_PATH"

EXPORT_OPTS=""
for ip in $CLIENT_IPS; do
  EXPORT_OPTS="$EXPORT_OPTS $ip(rw,sync,no_subtree_check,no_root_squash)"
done

sudo mkdir -p /etc/exports.d
echo "$EXPORT_PATH$EXPORT_OPTS" | sudo tee /etc/exports.d/k8s-nfs.exports > /dev/null

sudo exportfs -ra
sudo systemctl enable --now nfs-kernel-server
sudo systemctl restart nfs-kernel-server

echo "[nfs-server] Current exports:"
sudo exportfs -v
REMOTE

echo ""
echo "[nfs-server] NFS server ready at ${NFS_SERVER_IP}:${NFS_EXPORT_PATH}"
