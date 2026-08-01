#!/usr/bin/env bash
# 04-worker-join.sh — Join worker nodes via k3sup
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"

if [ ${#WORKER_IPS[@]} -eq 0 ]; then
  echo "[worker-join] No worker nodes defined — skipping."
  exit 0
fi

for ip in "${WORKER_IPS[@]}"; do
  RAM_GB=$(ssh $SSH_OPTS "$SSH_USER@$ip" \
    "grep MemTotal /proc/meminfo | awk '{print int(\$2/1024/1024)}'")
  echo "[worker-join] $ip RAM: ${RAM_GB}GB"

  if [ "$RAM_GB" -le 8 ]; then
    EVICTION_MEMORY="500Mi"
    SYSTEM_RESERVED="memory=256Mi"
  else
    EVICTION_MEMORY="1Gi"
    SYSTEM_RESERVED="memory=512Mi"
  fi

  # eviction-hard 값의 '<' 가 k3sup 원격 실행 시 shell redirection으로 해석되는 것을
  # 방지하기 위해 kubelet config 파일로 분리해서 전달한다.
  echo "[worker-join] $ip → writing kubelet config"
  ssh $SSH_OPTS "$SSH_USER@$ip" "sudo mkdir -p /etc/rancher/k3s && sudo tee /etc/rancher/k3s/kubelet.config > /dev/null <<'EOF'
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
evictionHard:
  memory.available: \"${EVICTION_MEMORY}\"
  nodefs.available: \"10%\"
  imagefs.available: \"10%\"
  nodefs.inodesFree: \"5%\"
containerLogMaxSize: \"10Mi\"
containerLogMaxFiles: 3
imageGCHighThresholdPercent: 80
imageGCLowThresholdPercent: 70
EOF"

  K3S_ARGS="--flannel-iface=${FLANNEL_IFACE} \
    --kube-proxy-arg=metrics-bind-address=0.0.0.0:10249 \
    --kubelet-arg=kube-reserved=cpu=200m,memory=256Mi \
    --kubelet-arg=system-reserved=cpu=200m,${SYSTEM_RESERVED} \
    --kubelet-arg=config=/etc/rancher/k3s/kubelet.config"

  echo "[worker-join] Joining $ip ..."

  k3sup join \
    --ip "$ip" \
    --user "$SSH_USER" \
    --ssh-key "$SSH_KEY" \
    --server-ip "$API_SERVER_IP" \
    --server-user "$SSH_USER" \
    --k3s-extra-args "$K3S_ARGS" \
    ${K3S_VERSION:+--k3s-version "$K3S_VERSION"}

  echo "[worker-join] $ip joined."
done

echo ""
echo "All worker nodes joined."
