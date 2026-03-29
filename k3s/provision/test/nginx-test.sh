#!/usr/bin/env bash
# 07-deploy-nginx-test.sh — Deploy nginx test (NFS PVC + MetalLB LB + Ingress)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

export KUBECONFIG="$HOME/.kube/k3s-config"

echo "[nginx-test] Applying manifests ..."
kubectl apply -f "$SCRIPT_DIR/nginx-test.yaml"

echo "[nginx-test] Waiting for pods to be ready ..."
kubectl rollout status deployment/nginx -n default --timeout=120s

echo "[nginx-test] Writing index.html to NFS volume ..."
kubectl exec -n default deployment/nginx -- sh -c 'echo "<h1>Hello from NFS</h1>" > /usr/share/nginx/html/index.html'

LB_IP=$(kubectl get svc nginx-lb -n default -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
INGRESS_IP=$(kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

echo ""
echo "[nginx-test] Verifying ..."
curl -sf "http://$LB_IP" | grep -q "Hello" && echo "  [✓] LoadBalancer ($LB_IP) OK" || echo "  [✗] LoadBalancer failed"
INGRESS_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://$INGRESS_IP")
[ "$INGRESS_CODE" != "000" ] && echo "  [✓] Ingress controller ($INGRESS_IP) responding — HTTP $INGRESS_CODE (404 = no default backend, normal)" || echo "  [✗] Ingress controller not responding"
curl -sf -H "Host: nginx.$DOMAIN" "http://$INGRESS_IP" | grep -q "Hello" && echo "  [✓] Ingress routing (nginx.$DOMAIN) OK"

echo ""
echo "Done."
echo "  LoadBalancer : http://$LB_IP"
echo "  Ingress      : http://nginx.$DOMAIN  (via $INGRESS_IP)"
