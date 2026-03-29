#!/usr/bin/env bash
# 01-create-cluster.sh — Create Kind cluster
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.env"

KIND_DIR="$(dirname "$SCRIPT_DIR")"   # kind/ 디렉토리

# --- 기존 클러스터 확인 ---
if kind get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
  echo "[create] Cluster '$CLUSTER_NAME' already exists — skipping."
  echo "[create] To recreate: kind delete cluster --name $CLUSTER_NAME"
  exit 0
fi

LOCAL_IP=$(ipconfig getifaddr en0 2>/dev/null \
  || ip -4 route get 1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')
if [[ -z "$LOCAL_IP" ]]; then
  echo "[create] ERROR: Could not detect local IP. Set apiServerAddress in kind-4nodes.yaml manually."
  exit 1
fi

CLUSTER_CONFIG=$(mktemp /tmp/kind-config-XXXXXX.yaml)
sed "s/apiServerAddress:.*/apiServerAddress: ${LOCAL_IP}/" "$KIND_DIR/kind-4nodes.yaml" > "$CLUSTER_CONFIG"
echo "[create] apiServerAddress → $LOCAL_IP"

echo "[create] Creating Kind cluster '$CLUSTER_NAME' (image: $KIND_IMAGE) ..."
kind create cluster \
  --name "$CLUSTER_NAME" \
  --config "$CLUSTER_CONFIG" \
  --image "$KIND_IMAGE"
rm -f "$CLUSTER_CONFIG"

echo ""
echo "[create] Cluster '$CLUSTER_NAME' created."
kubectl get nodes
