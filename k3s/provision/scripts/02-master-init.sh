#!/usr/bin/env bash
# 02-master-init.sh — Initialize first master node via k3sup
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"

# --- k3sup install check ---
if ! command -v k3sup &>/dev/null; then
  echo "[master-init] k3sup not found. Installing ..."
  if command -v brew &>/dev/null; then
    brew install k3sup
  else
    curl -sLS https://get.k3sup.dev | sh
    mkdir -p "$HOME/.local/bin"
    mv k3sup "$HOME/.local/bin/"
    export PATH="$HOME/.local/bin:$PATH"
  fi
fi

# --- detect node RAM and set kubelet-args ---
RAM_GB=$(ssh $SSH_OPTS "$SSH_USER@${MASTER_IPS[0]}" \
  "grep MemTotal /proc/meminfo | awk '{print int(\$2/1024/1024)}'")
echo "[master-init] ${MASTER_IPS[0]} RAM: ${RAM_GB}GB"

LOG_ARGS="--kubelet-arg=container-log-max-size=10Mi \
    --kubelet-arg=container-log-max-files=3 \
    --kubelet-arg=image-gc-high-threshold=80 \
    --kubelet-arg=image-gc-low-threshold=70"

if [ "$RAM_GB" -le 8 ]; then
  KUBELET_ARGS="--kubelet-arg=kube-reserved=cpu=500m,memory=1Gi \
    --kubelet-arg=system-reserved=cpu=200m,memory=256Mi \
    --kubelet-arg=eviction-hard=memory.available<500Mi,nodefs.available<10%,imagefs.available<10%,nodefs.inodesFree<5% \
    $LOG_ARGS"
else
  KUBELET_ARGS="--kubelet-arg=kube-reserved=cpu=500m,memory=1Gi \
    --kubelet-arg=system-reserved=cpu=200m,memory=512Mi \
    --kubelet-arg=eviction-hard=memory.available<1Gi,nodefs.available<10%,imagefs.available<10%,nodefs.inodesFree<5% \
    $LOG_ARGS"
fi

echo "[master-init] Initializing master01 (${MASTER_IPS[0]}) ..."

K3S_ARGS="--disable=traefik --disable=servicelb --flannel-backend=vxlan \
  --flannel-iface=${FLANNEL_IFACE} \
  --etcd-expose-metrics \
  --tls-san=${API_SERVER_IP} \
  --node-taint node-role.kubernetes.io/control-plane=:NoSchedule \
  --kube-scheduler-arg=bind-address=0.0.0.0 \
  --kube-scheduler-arg=authorization-always-allow-paths=/metrics \
  --kube-controller-manager-arg=bind-address=0.0.0.0 \
  --kube-controller-manager-arg=authorization-always-allow-paths=/metrics \
  --kube-proxy-arg=metrics-bind-address=0.0.0.0:10249 \
  ${KUBELET_ARGS}"

k3sup install \
  --ip "${MASTER_IPS[0]}" \
  --user "$SSH_USER" \
  --ssh-key "$SSH_KEY" \
  --cluster \
  --k3s-extra-args "$K3S_ARGS" \
  ${K3S_VERSION:+--k3s-version "$K3S_VERSION"} \
  --local-path "$HOME/.kube/k3s-config" \
  --context k3s

KUBECONFIG="$HOME/.kube/k3s-config"

# k3sup returns once k3s process starts, but RBAC bootstrap is not yet complete.
# Wait until the node registers with the API server, then wait for Ready.
echo "[master-init] Waiting for ${MASTER_NODES[0]} to register..."
for i in $(seq 1 60); do
  kubectl --kubeconfig="$KUBECONFIG" get node "${MASTER_NODES[0]}" &>/dev/null && break
  sleep 3
done

echo "[master-init] Waiting for ${MASTER_NODES[0]} to be Ready..."
kubectl --kubeconfig="$KUBECONFIG" wait node/"${MASTER_NODES[0]}" \
  --for=condition=Ready --timeout=180s

echo ""
echo "master01 initialized. kubeconfig saved to ~/.kube/k3s-config"
echo "Run: export KUBECONFIG=\$HOME/.kube/k3s-config"
