#!/usr/bin/env bash
# 04-worker-join.sh — Join worker nodes via k3sup
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"

WORKERS=()
[ -n "$WORKER01_IP" ] && WORKERS+=("$WORKER01_IP")
[ -n "$WORKER02_IP" ] && WORKERS+=("$WORKER02_IP")
[ -n "$WORKER03_IP" ] && WORKERS+=("$WORKER03_IP")

if [ ${#WORKERS[@]} -eq 0 ]; then
  echo "[worker-join] No worker nodes defined — skipping."
  exit 0
fi

for ip in "${WORKERS[@]}"; do
  RAM_GB=$(ssh $SSH_OPTS "$SSH_USER@$ip" \
    "grep MemTotal /proc/meminfo | awk '{print int(\$2/1024/1024)}'")
  echo "[worker-join] $ip RAM: ${RAM_GB}GB"

  LOG_ARGS="--kubelet-arg=container-log-max-size=10Mi \
      --kubelet-arg=container-log-max-files=3 \
      --kubelet-arg=image-gc-high-threshold=80 \
      --kubelet-arg=image-gc-low-threshold=70"

  KUBE_PROXY_ARGS="--kube-proxy-arg=metrics-bind-address=0.0.0.0:10249"

  if [ "$RAM_GB" -le 8 ]; then
    KUBELET_ARGS="--kubelet-arg=kube-reserved=cpu=200m,memory=256Mi \
      --kubelet-arg=system-reserved=cpu=200m,memory=256Mi \
      --kubelet-arg=eviction-hard=memory.available\<500Mi,nodefs.available\<10%,imagefs.available\<10%,nodefs.inodesFree\<5% \
      $LOG_ARGS"
  else
    KUBELET_ARGS="--kubelet-arg=kube-reserved=cpu=200m,memory=256Mi \
      --kubelet-arg=system-reserved=cpu=200m,memory=512Mi \
      --kubelet-arg=eviction-hard=memory.available\<1Gi,nodefs.available\<10%,imagefs.available\<10%,nodefs.inodesFree\<5% \
      $LOG_ARGS"
  fi

  echo "[worker-join] Joining $ip ..."

  k3sup join \
    --ip "$ip" \
    --user "$SSH_USER" \
    --ssh-key "$SSH_KEY" \
    --server-ip "$API_SERVER_IP" \
    --server-user "$SSH_USER" \
    --k3s-extra-args "$KUBE_PROXY_ARGS $KUBELET_ARGS" \
    ${K3S_VERSION:+--k3s-version "$K3S_VERSION"}

  echo "[worker-join] $ip joined."
done

echo ""
echo "All worker nodes joined."
