#!/usr/bin/env bash
# 02-post-setup.sh — Node labels, auto-restart, CoreDNS, Harbor hosts
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.env"

# --- node labels & taints ---
echo "[post-setup] Adding node labels and taints ..."
for node in $(kubectl get nodes -o name | sed 's|node/||'); do
  kubectl label node "$node" node-role.kubernetes.io/system=true --overwrite
  if kubectl get node "$node" -o jsonpath='{.metadata.labels.node-role\.kubernetes\.io/control-plane}' 2>/dev/null | grep -q .; then
    kubectl label node "$node" ingress-ready=true --overwrite
  else
    kubectl label node "$node" node-role.kubernetes.io/platform=true --overwrite
  fi
done
kubectl get nodes --show-labels

# --- auto-restart on reboot ---
echo "[post-setup] Setting Docker containers to restart unless-stopped ..."
docker ps -a --filter "name=^${CLUSTER_NAME}-" --format "{{.Names}}" \
  | xargs -r -n1 docker update --restart unless-stopped

# --- NFS client in all kind nodes ---
echo "[post-setup] Installing nfs-common in all kind nodes ..."
for node in $(kind get nodes --name "$CLUSTER_NAME"); do
  echo "  → $node"
  docker exec "$node" bash -c "apt-get update -qq && apt-get install -y -qq nfs-common"
done

# --- Harbor /etc/hosts (optional) ---
if [ -n "$HARBOR_IP" ]; then
  echo "[post-setup] Registering $HARBOR_HOST ($HARBOR_IP) in worker /etc/hosts ..."
  for node in $(kind get nodes --name "$CLUSTER_NAME"); do
    docker exec "$node" sh -c \
      "grep -q '$HARBOR_HOST' /etc/hosts || echo '$HARBOR_IP $HARBOR_HOST' >> /etc/hosts"
    echo "  → $node done"
  done
fi

# --- CoreDNS: forward to public DNS ---
echo "[post-setup] Patching CoreDNS to forward to $DNS_SERVERS ..."
COREFILE=$(kubectl -n kube-system get cm coredns -o jsonpath='{.data.Corefile}')
NEW_COREFILE=$(printf '%s' "$COREFILE" | python3 -c "
import sys, re
c = sys.stdin.read()
# forward 블록 전체 교체 (중괄호 유무 모두 처리)
c = re.sub(r'forward \. \S+(\s*\{[^}]*\})?', 'forward . $DNS_SERVERS', c, flags=re.DOTALL)
# 고아 max_concurrent 줄 제거 (이전 sed 패치 잔재)
c = re.sub(r'[ \t]*max_concurrent[^\n]*\n', '', c)
sys.stdout.write(c)
")
PATCH="{\"data\":{\"Corefile\":$(printf '%s' "$NEW_COREFILE" | python3 -c 'import sys,json; print(json.dumps(sys.stdin.read()))')}}"
kubectl -n kube-system patch cm coredns --type=merge -p "$PATCH"
kubectl -n kube-system rollout restart deployment coredns
kubectl -n kube-system rollout status deployment coredns --timeout=60s

echo ""
echo "Post-setup complete."
