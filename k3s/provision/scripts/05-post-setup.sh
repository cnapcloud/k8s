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
ALL_NODES_COUNT=$((${#MASTER_IPS[@]} + ${#WORKER_IPS[@]}))
for i in $(seq 1 40); do
  READY=$(kubectl get nodes --no-headers 2>/dev/null | grep -c " Ready " || true)
  echo "  Ready nodes: $READY / $ALL_NODES_COUNT"
  if [ "$READY" -eq "$ALL_NODES_COUNT" ]; then
    break
  fi
  sleep 10
done

# --- taint master nodes ---
echo "[post-setup] Tainting master nodes (NoSchedule) ..."
for node in "${MASTER_NODES[@]}"; do
  kubectl taint nodes "$node" node-role.kubernetes.io/control-plane=:NoSchedule --overwrite 2>/dev/null || true
done

# --- etcd snapshot retention config ---
echo "[post-setup] Applying etcd snapshot retention config to all master nodes ..."
for ip in "${MASTER_IPS[@]}"; do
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

# --- keep local-path StorageClass non-default ---
# k3s re-applies its bundled local-storage manifest (is-default-class=true) on every
# start, so a one-time `kubectl patch` is lost after a restart. This unit re-patches
# the annotation each time k3s (re)starts, keeping local-path usable but not default.
echo "[post-setup] Installing local-path non-default unit on all master nodes ..."
for ip in "${MASTER_IPS[@]}"; do
  ssh $SSH_OPTS "$SSH_USER@$ip" "bash -s" <<'REMOTE'
sudo tee /usr/local/bin/k3s-local-path-nondefault.sh >/dev/null <<'EOF'
#!/usr/bin/env bash
# Patch repeatedly: the bundled addon may be re-applied some time after k3s is ready.
for _ in $(seq 1 12); do
  /usr/local/bin/k3s kubectl patch storageclass local-path \
    -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"false"}}}' \
    >/dev/null 2>&1 || true
  sleep 10
done
EOF
sudo chmod 755 /usr/local/bin/k3s-local-path-nondefault.sh

sudo tee /etc/systemd/system/k3s-local-path-nondefault.service >/dev/null <<'EOF'
[Unit]
Description=Keep k3s local-path StorageClass non-default
After=k3s.service
PartOf=k3s.service

[Service]
Type=oneshot
RemainAfterExit=yes
Environment=KUBECONFIG=/etc/rancher/k3s/k3s.yaml
ExecStart=/usr/local/bin/k3s-local-path-nondefault.sh

[Install]
WantedBy=k3s.service
EOF

sudo systemctl daemon-reload
sudo systemctl enable k3s-local-path-nondefault.service
sudo systemctl start --no-block k3s-local-path-nondefault.service
echo "[local-path] non-default unit installed"
REMOTE
done

# --- status ---
echo ""
echo "=== Cluster Status ==="
kubectl get nodes -o wide
echo ""
echo "=== etcd members ==="
ssh $SSH_OPTS "$SSH_USER@${MASTER_IPS[0]}" "sudo k3s etcd-snapshot ls 2>/dev/null || echo '(use kubectl get nodes to verify)'"
