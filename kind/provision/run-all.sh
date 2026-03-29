#!/usr/bin/env bash
# run-all.sh — Full Kind cluster provisioning (runs 00 ~ 03 in order)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "============================================================"
echo " Kind Cluster Provisioning"
echo " Edit config.env before running this script."
echo "============================================================"
echo ""

read -rp "config.env configured? Press Enter to continue (Ctrl+C to cancel) ..."

export PATH="$HOME/.local/bin:$PATH"

STEPS=(
  "00-local-setup.sh"
  "01-create-cluster.sh"
  "02-post-setup.sh"
  "03-addons.sh"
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
echo " Kind cluster provisioning complete."
echo " Run: kubectl get nodes"
echo "============================================================"
