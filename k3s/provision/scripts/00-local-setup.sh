#!/usr/bin/env bash
# 00-local-setup.sh — Install required local tools (k3sup, kubectl, helm)
set -euo pipefail

install_tool() {
  local name="$1"
  local check_cmd="$2"
  local install_mac="$3"
  local install_linux="$4"

  if command -v "$check_cmd" &>/dev/null; then
    echo "[local-setup] $name already installed: $(command -v $check_cmd)"
    return
  fi

  echo "[local-setup] Installing $name ..."
  if [[ "$OSTYPE" == "darwin"* ]]; then
    eval "$install_mac"
  else
    eval "$install_linux"
    mkdir -p "$HOME/.local/bin"
    export PATH="$HOME/.local/bin:$PATH"
  fi
  echo "[local-setup] $name installed."
}

# --- k3sup ---
install_tool "k3sup" "k3sup" \
  "brew install k3sup" \
  "curl -sLS https://get.k3sup.dev | sh && mv k3sup \$HOME/.local/bin/"

# --- kubectl ---
install_tool "kubectl" "kubectl" \
  "brew install kubectl" \
  "
    KUBECTL_VERSION=\$(curl -sL https://dl.k8s.io/release/stable.txt)
    curl -sLO \"https://dl.k8s.io/release/\${KUBECTL_VERSION}/bin/linux/amd64/kubectl\"
    chmod +x kubectl
    mv kubectl \$HOME/.local/bin/
  "

# --- helm ---
install_tool "helm" "helm" \
  "brew install helm" \
  "curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | HELM_INSTALL_DIR=\$HOME/.local/bin bash"

echo ""
echo "=== Local tools ==="
echo "k3sup  : $(k3sup version 2>/dev/null | head -1)"
echo "kubectl: $(kubectl version --client -o json 2>/dev/null | grep gitVersion | head -1 | tr -d ' \",')"
echo "helm   : $(helm version --short 2>/dev/null)"
echo ""
echo "Local setup complete."
