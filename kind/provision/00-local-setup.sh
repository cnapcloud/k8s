#!/usr/bin/env bash
# 00-local-setup.sh — Install required local tools (kind, kubectl, helm)
set -euo pipefail

ARCH=$(uname -m)
OS=$(uname -s | tr '[:upper:]' '[:lower:]')

# amd64 / arm64 정규화
case "$ARCH" in
  x86_64)  ARCH="amd64" ;;
  aarch64|arm64) ARCH="arm64" ;;
esac

LOCAL_BIN="$HOME/.local/bin"
mkdir -p "$LOCAL_BIN"
export PATH="$LOCAL_BIN:$PATH"

install_tool() {
  local name="$1"
  if command -v "$name" &>/dev/null; then
    echo "[local-setup] $name already installed: $(command -v $name)"
    return
  fi
  echo "[local-setup] Installing $name ..."
  "$2"   # install function
  echo "[local-setup] $name installed."
}

install_kind() {
  if [[ "$OS" == "darwin" ]]; then
    brew install kind
  else
    curl -sLo "$LOCAL_BIN/kind" \
      "https://github.com/kubernetes-sigs/kind/releases/latest/download/kind-linux-${ARCH}"
    chmod +x "$LOCAL_BIN/kind"
  fi
}

install_kubectl() {
  if [[ "$OS" == "darwin" ]]; then
    brew install kubectl
  else
    KUBECTL_VERSION=$(curl -sL https://dl.k8s.io/release/stable.txt)
    curl -sLo "$LOCAL_BIN/kubectl" \
      "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/${ARCH}/kubectl"
    chmod +x "$LOCAL_BIN/kubectl"
  fi
}

install_helm() {
  if [[ "$OS" == "darwin" ]]; then
    brew install helm
  else
    curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
      | HELM_INSTALL_DIR="$LOCAL_BIN" bash
  fi
}

install_tool "kind"    install_kind
install_tool "kubectl" install_kubectl
install_tool "helm"    install_helm

echo ""
echo "=== Local tools ==="
echo "kind   : $(kind version)"
echo "kubectl: $(kubectl version --client --short 2>/dev/null || kubectl version --client -o json 2>/dev/null | grep gitVersion | head -1)"
echo "helm   : $(helm version --short)"
echo ""
echo "Local setup complete."
