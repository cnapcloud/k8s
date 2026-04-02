#!/usr/bin/env bash
# 03-master-join.sh — Join master02, master03 via k3sup
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"

ADDITIONAL_MASTERS=()
[ -n "$MASTER02_IP" ] && ADDITIONAL_MASTERS+=("$MASTER02_IP")
[ -n "$MASTER03_IP" ] && ADDITIONAL_MASTERS+=("$MASTER03_IP")

if [ ${#ADDITIONAL_MASTERS[@]} -eq 0 ]; then
  echo "[master-join] Single master mode — skipping."
  exit 0
fi

for ip in "${ADDITIONAL_MASTERS[@]}"; do
  # --- detect node RAM ---
  RAM_GB=$(ssh $SSH_OPTS "$SSH_USER@$ip" \
    "grep MemTotal /proc/meminfo | awk '{print int(\$2/1024/1024)}'")
  echo "[master-join] $ip RAM: ${RAM_GB}GB"

  LOG_ARGS="--kubelet-arg=container-log-max-size=10Mi \
      --kubelet-arg=container-log-max-files=3 \
      --kubelet-arg=image-gc-high-threshold=80 \
      --kubelet-arg=image-gc-low-threshold=70"

  if [ "$RAM_GB" -le 8 ]; then
    KUBELET_ARGS="--kubelet-arg=kube-reserved=cpu=500m,memory=1Gi \
      --kubelet-arg=system-reserved=cpu=200m,memory=256Mi \
      --kubelet-arg=eviction-hard=memory.available\<500Mi,nodefs.available\<10%,imagefs.available\<10%,nodefs.inodesFree\<5% \
      $LOG_ARGS"
  else
    KUBELET_ARGS="--kubelet-arg=kube-reserved=cpu=500m,memory=1Gi \
      --kubelet-arg=system-reserved=cpu=200m,memory=512Mi \
      --kubelet-arg=eviction-hard=memory.available\<1Gi,nodefs.available\<10%,imagefs.available\<10%,nodefs.inodesFree\<5% \
      $LOG_ARGS"
  fi

  echo "[master-join] Joining $ip as server node ..."

  k3sup join \
    --ip "$ip" \
    --user "$SSH_USER" \
    --ssh-key "$SSH_KEY" \
    --server-ip "$API_SERVER_IP" \
    --server-user "$SSH_USER" \
    --server \
    --k3s-extra-args "--disable=traefik --disable=servicelb --flannel-backend=vxlan \
      --etcd-expose-metrics \
      --node-taint node-role.kubernetes.io/control-plane=:NoSchedule \
      --kube-scheduler-arg=bind-address=0.0.0.0 \
      --kube-scheduler-arg=authorization-always-allow-paths=/metrics \
      --kube-controller-manager-arg=bind-address=0.0.0.0 \
      --kube-controller-manager-arg=authorization-always-allow-paths=/metrics \
      --kube-proxy-arg=metrics-bind-address=0.0.0.0:10249 \
      $KUBELET_ARGS" \
    ${K3S_VERSION:+--k3s-version "$K3S_VERSION"}

  echo "[master-join] $ip joined."
done

echo ""
echo "All master nodes joined. etcd is now a 3-member HA cluster."
