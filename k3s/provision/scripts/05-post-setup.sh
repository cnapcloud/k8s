#!/usr/bin/env bash
# 05-post-setup.sh — kubeconfig fetch, master taint, cluster status check
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"
KUBECONFIG_PATH="$HOME/.kube/k3s-config"

# kubeconfig is already written by k3sup install (02-master-init.sh)
echo "[post-setup] Using kubeconfig: $KUBECONFIG_PATH"

export KUBECONFIG="$KUBECONFIG_PATH"

# --- wait for all nodes Ready ---
echo "[post-setup] Waiting for all nodes to be Ready ..."
for i in $(seq 1 40); do
  READY=$(kubectl get nodes --no-headers 2>/dev/null | grep -c " Ready " || true)
  TOTAL=6  # 3 masters + 3 workers
  echo "  Ready nodes: $READY / $TOTAL"
  if [ "$READY" -eq "$TOTAL" ]; then
    break
  fi
  sleep 10
done

# --- taint master nodes ---
echo "[post-setup] Tainting master nodes (NoSchedule) ..."
for node in "$MASTER01_NODE" "$MASTER02_NODE" "$MASTER03_NODE"; do
  kubectl taint nodes "$node" node-role.kubernetes.io/control-plane=:NoSchedule --overwrite 2>/dev/null || true
done

# --- etcd snapshot retention config ---
echo "[post-setup] Applying etcd snapshot retention config to all master nodes ..."
for ip in "$MASTER01_IP" "$MASTER02_IP" "$MASTER03_IP"; do
  ssh $SSH_OPTS "$SSH_USER@$ip" "ETCD_SNAPSHOT_RETENTION=$ETCD_SNAPSHOT_RETENTION bash -s" <<'REMOTE'
grep -q "etcd-snapshot-retention" /etc/rancher/k3s/config.yaml 2>/dev/null && {
  echo "[etcd-snapshot] already configured, skipping"
  exit 0
}
sudo tee -a /etc/rancher/k3s/config.yaml <<EOF

# etcd 스냅샷 보관 설정
etcd-snapshot-retention: ${ETCD_SNAPSHOT_RETENTION}
etcd-snapshot-schedule-cron: "0 */12 * * *"
EOF
sudo systemctl restart k3s
echo "[etcd-snapshot] config applied (retention=${ETCD_SNAPSHOT_RETENTION}), k3s restarted"
REMOTE
done

# --- status ---
echo ""
echo "=== Cluster Status ==="
kubectl get nodes -o wide
echo ""
echo "=== etcd members ==="
ssh $SSH_OPTS "$SSH_USER@$MASTER01_IP" "sudo k3s etcd-snapshot ls 2>/dev/null || echo '(use kubectl get nodes to verify)'"
