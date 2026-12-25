#!/usr/bin/env bash
# 07-addons.sh — Install NFS CSI driver + StorageClass, MetalLB, Nginx Ingress, Metrics Proxy
#   The backing NFS server itself is provisioned by 06-nfs-server.sh.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

KUBECONFIG_PATH="$HOME/.kube/k3s-config"
export KUBECONFIG="$KUBECONFIG_PATH"

# ============================================================
# 1. NFS CSI Driver + StorageClass
# ============================================================
echo "[addons] Installing NFS CSI driver ..."
helm repo add csi-driver-nfs \
  https://raw.githubusercontent.com/kubernetes-csi/csi-driver-nfs/master/charts --force-update
helm repo update

helm upgrade --install csi-driver-nfs csi-driver-nfs/csi-driver-nfs \
  --version 4.13.1 \
  --namespace kube-system \
  --wait

kubectl apply -f - <<EOF
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: nfs
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: nfs.csi.k8s.io
parameters:
  server: $NFS_SERVER_IP
  share: $NFS_EXPORT_PATH
  subDir: \${pvc.metadata.namespace}-\${pvc.metadata.name}
reclaimPolicy: Delete
volumeBindingMode: Immediate
mountOptions:
  - nfsvers=4.1
  - hard
  - timeo=600
  - retrans=2
  - rsize=1048576
  - wsize=1048576
  - noatime
  - nodiratime
EOF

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
# 4. Metrics Proxy (etcd / kube-controller-manager / kube-scheduler / kube-proxy)
#    k3s는 이 컴포넌트들의 메트릭을 호스트 프로세스가 직접 서빙하므로,
#    Prometheus가 Pod 기준으로 스크랩할 수 있도록 socat으로 포워딩하는 더미 Pod를 올린다.
# ============================================================
echo "[addons] Installing metrics proxies (etcd/kube-controller/kube-scheduler/kube-proxy) ..."
kubectl apply -f "$SCRIPT_DIR/../../metrics-proxy/"

echo "[addons] Metrics proxies installed."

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
kubectl get deploy,ds -n kube-system | grep -i proxy
echo ""
echo "All addons installed successfully."
