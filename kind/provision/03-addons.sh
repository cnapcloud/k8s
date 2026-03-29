#!/usr/bin/env bash
# 03-addons.sh — Nginx Ingress, NFS StorageClass
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.env"

FAILED=()

run_addon() {
  local name="$1"
  local func="$2"
  echo ""
  echo "============================================================"
  echo " Installing: $name"
  echo "============================================================"
  if $func 2>&1; then
    echo "[addons] $name installed."
  else
    echo "[addons] ERROR: $name failed (exit $?)."
    FAILED+=("$name")
  fi
}

# ============================================================
# 1. Nginx Ingress Controller (Kind 전용)
# ============================================================
cleanup_nginx() {
  echo "[addons] Cleaning up ingress-nginx ..."
  helm uninstall ingress-nginx -n ingress-nginx 2>/dev/null || true
  kubectl delete validatingwebhookconfigurations ingress-nginx-admission --ignore-not-found 2>/dev/null || true
  kubectl delete ingressclass nginx --ignore-not-found 2>/dev/null || true
  # namespace 동기 삭제 (완전히 삭제될 때까지 대기)
  kubectl delete namespace ingress-nginx --ignore-not-found --timeout=120s 2>/dev/null || true
}

install_nginx() {
  cleanup_nginx
  helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx --force-update
  helm repo update
  helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
    --namespace ingress-nginx --create-namespace \
    --version 4.9.0 \
    -f "$SCRIPT_DIR/nginx-values.yaml"
  kubectl -n ingress-nginx rollout status deployment ingress-nginx-controller --timeout=300s
}

# ============================================================
# 2. NFS StorageClass
# ============================================================
cleanup_nfs() {
  echo "[addons] Cleaning up nfs-server ..."
  helm uninstall nfs-server -n kube-system 2>/dev/null || true
}

install_nfs() {
  cleanup_nfs
  helm repo add nfs-ganesha-server-and-external-provisioner \
    https://kubernetes-sigs.github.io/nfs-ganesha-server-and-external-provisioner/ --force-update
  helm repo update
  helm upgrade --install nfs-server \
    nfs-ganesha-server-and-external-provisioner/nfs-server-provisioner \
    --namespace kube-system \
    -f "$SCRIPT_DIR/nfs-values.yaml" \
    --wait
  kubectl patch storageclass standard \
    -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"false"}}}' 2>/dev/null || true
}

run_addon "Nginx Ingress Controller" install_nginx
run_addon "NFS StorageClass" install_nfs

# ============================================================
# Done
# ============================================================
echo ""
echo "=== Addon Status ==="
kubectl get sc
echo ""
kubectl get pods -n ingress-nginx
echo ""

if [ ${#FAILED[@]} -eq 0 ]; then
  echo "All addons installed successfully."
else
  echo "============================================================"
  echo " WARNING: The following addons FAILED:"
  for name in "${FAILED[@]}"; do
    echo "  - $name"
  done
  echo " Re-run 03-addons.sh or install manually."
  echo "============================================================"
  exit 1
fi
