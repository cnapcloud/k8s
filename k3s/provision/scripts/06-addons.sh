#!/usr/bin/env bash
# 06-addons.sh — Install NFS StorageClass, MetalLB, Nginx Ingress
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

KUBECONFIG_PATH="$HOME/.kube/k3s-config"
export KUBECONFIG="$KUBECONFIG_PATH"

# ============================================================
# 1. NFS StorageClass
# ============================================================
echo "[addons] Installing NFS server provisioner ..."
helm repo add nfs-ganesha-server-and-external-provisioner \
  https://kubernetes-sigs.github.io/nfs-ganesha-server-and-external-provisioner/ --force-update
helm repo update

cat > /tmp/nfs-v4-values.yaml <<EOF
persistence:
  enabled: true
  storageClass: local-path
  size: 50Gi

storageClass:
  name: nfs
  defaultClass: true
  mountOptions:
    - nfsvers=4.1
    - hard
    - timeo=600
    - retrans=2
    - rsize=1048576
    - wsize=1048576
    - noatime
    - nodiratime

nodeSelector:
  node-role.kubernetes.io/control-plane: "true"

tolerations:
  - key: node-role.kubernetes.io/control-plane
    operator: Exists
    effect: NoSchedule
EOF

helm upgrade --install nfs-server \
  nfs-ganesha-server-and-external-provisioner/nfs-server-provisioner \
  --namespace kube-system \
  -f /tmp/nfs-v4-values.yaml \
  --wait

kubectl patch storageclass local-path \
  -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"false"}}}' 2>/dev/null || true

echo "[addons] NFS StorageClass installed."

# ============================================================
# 2. MetalLB
# ============================================================
echo "[addons] Installing MetalLB ..."
helm repo add metallb https://metallb.github.io/metallb --force-update
helm repo update

helm upgrade --install metallb metallb/metallb \
  --version 0.14.9 \
  --namespace metallb-system \
  --create-namespace \
  --wait

echo "[addons] Waiting for MetalLB pods ..."
kubectl rollout status deployment/metallb-controller -n metallb-system --timeout=120s

kubectl apply -f - <<EOF
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: ip-pool
  namespace: metallb-system
spec:
  addresses:
  - $METALLB_IP_RANGE
  autoAssign: true
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: l2-network
  namespace: metallb-system
spec:
  ipAddressPools:
    - ip-pool
  interfaces:
    - $METALLB_INTERFACE
EOF

echo "[addons] MetalLB installed."

# ============================================================
# 3. Nginx Ingress
# ============================================================
echo "[addons] Installing Nginx Ingress ..."
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx --force-update
helm repo update

cat > /tmp/nginx-values.yaml <<EOF
fullnameOverride: ingress-nginx

controller:
  replicaCount: 1
  progressDeadlineSeconds: 600
  service:
    type: LoadBalancer
  resources:
    requests:
      cpu: 100m
      memory: 90Mi
  admissionWebhooks:
    enabled: true
    certManager:
      enabled: false
  config:
    allow-snippet-annotations: "true"
    annotations-risk-level: "Critical"
  ingressClass: nginx
  ingressClassResource:
    name: nginx
    enabled: true
    default: true
  extraArgs:
    watch-ingress-without-class: "true"
EOF

helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --version 4.14.1 \
  --namespace ingress-nginx \
  --create-namespace \
  -f /tmp/nginx-values.yaml \
  --wait

echo "[addons] Nginx Ingress installed."

# ============================================================
# Done
# ============================================================
echo ""
echo "=== Addon Status ==="
kubectl get sc
echo ""
kubectl get pods -n metallb-system
echo ""
kubectl get svc -n ingress-nginx
echo ""
echo "All addons installed successfully."
