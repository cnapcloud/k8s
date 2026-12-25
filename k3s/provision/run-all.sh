#!/usr/bin/env bash
# run-all.sh — Full K3S cluster provisioning (runs 01 ~ 06 in order)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "============================================================"
echo " K3S Cluster Provisioning"
echo "============================================================"
echo ""

# --- Select configuration ---
PS3="Select configuration: "
options=("standalone" "ha")
select opt in "${options[@]}"; do
  case $opt in
    "standalone")
      echo "Using standalone configuration (hosts-sta.env)"
      cp "$SCRIPT_DIR/hosts-sta.env" "$SCRIPT_DIR/hosts.env"
      break
      ;;
    "ha")
      echo "Using HA configuration (hosts-ha.env)"
      cp "$SCRIPT_DIR/hosts-ha.env" "$SCRIPT_DIR/hosts.env"
      break
      ;;
    *) echo "Invalid option $REPLY";;
  esac
done

echo ""
read -rp "hosts.env configured? Press Enter to continue (Ctrl+C to cancel) ..."

STEPS=(
  "scripts/00-local-setup.sh"
  "scripts/01-prereq.sh"
  "scripts/02-master-init.sh"
  "scripts/03-master-join.sh"
  "scripts/04-worker-join.sh"
  "scripts/05-post-setup.sh"
  "scripts/06-nfs-server.sh"
  "scripts/07-addons.sh"
)

for step in "${STEPS[@]}"; do
  echo ""
  echo "------------------------------------------------------------"
  echo " Running: $step"
  echo "------------------------------------------------------------"
  bash "$SCRIPT_DIR/$step"
done

echo ""
echo "============================================================"
echo " Cluster provisioning complete."
echo " kubeconfig: $HOME/.kube/k3s-config"
echo " Run: export KUBECONFIG=\$HOME/.kube/k3s-config"
echo "============================================================"
