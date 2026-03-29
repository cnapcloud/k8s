#!/usr/bin/env bash
# 01-prereq.sh — Prerequisite setup on all nodes
#   - Disable swap
#   - Install required packages
#   - Load kernel modules required for K8s networking
#   - Apply sysctl tuning (production defaults from GKE/EKS/kubeadm)
#   - Limit journald log size
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../hosts.env"

SSH_OPTS="-i $SSH_KEY -o StrictHostKeyChecking=no -o ConnectTimeout=10"

ALL_NODES=("$MASTER01_IP")
[ -n "$MASTER02_IP" ] && ALL_NODES+=("$MASTER02_IP")
[ -n "$MASTER03_IP" ] && ALL_NODES+=("$MASTER03_IP")
[ -n "$WORKER01_IP" ] && ALL_NODES+=("$WORKER01_IP")
[ -n "$WORKER02_IP" ] && ALL_NODES+=("$WORKER02_IP")
[ -n "$WORKER03_IP" ] && ALL_NODES+=("$WORKER03_IP")

run_remote() {
  local ip="$1"
  local cmd="$2"
  ssh $SSH_OPTS "$SSH_USER@$ip" "$cmd"
}

setup_swap() {
  local ip="$1"
  echo ""
  echo "[swap] ===== $ip ====="

  echo "[swap] $ip → disable swap"
  run_remote "$ip" "sudo swapoff -a && sudo sed -i '/swap/s/^/#/' /etc/fstab"

  echo "[swap] $ip done"
}

setup_packages() {
  local ip="$1"
  echo ""
  echo "[packages] ===== $ip ====="

  echo "[packages] $ip → install packages"
  run_remote "$ip" "sudo apt-get update -qq && sudo apt-get install -y -qq nfs-common curl"

  echo "[packages] $ip done"
}

setup_kernel_modules() {
  local ip="$1"
  echo ""
  echo "[kernel] ===== $ip ====="

  echo "[kernel] $ip → load kernel modules"
  run_remote "$ip" "
    sudo modprobe br_netfilter
    sudo modprobe overlay
    sudo modprobe nf_conntrack
    sudo tee /etc/modules-load.d/k8s.conf > /dev/null <<'EOF'
br_netfilter
overlay
nf_conntrack
EOF
  "

  echo "[kernel] $ip done"
}

setup_sysctl() {
  local ip="$1"
  echo ""
  echo "[sysctl] ===== $ip ====="

  echo "[sysctl] $ip → apply sysctl (production defaults)"
  run_remote "$ip" "
    sudo tee /etc/sysctl.d/99-k8s-tune.conf > /dev/null <<'EOF'
# --- K8s networking (required) ---
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1

# --- Connection tracking (GKE/EKS default: 1M) ---
net.netfilter.nf_conntrack_max      = 1048576

# --- Socket backlog ---
net.core.somaxconn                  = 32768

# --- TCP TIME_WAIT reuse ---
net.ipv4.tcp_tw_reuse               = 1

# --- inotify (kubeadm recommended) ---
fs.inotify.max_user_watches         = 524288
fs.inotify.max_user_instances       = 8192
fs.inotify.max_queued_events        = 32768
EOF
    sudo sysctl -p /etc/sysctl.d/99-k8s-tune.conf
  "

  echo "[sysctl] $ip done"
}

setup_journald() {
  local ip="$1"
  echo ""
  echo "[journald] ===== $ip ====="

  echo "[journald] $ip → limit journald log (100M)"
  run_remote "$ip" "
    sudo mkdir -p /etc/systemd/journald.conf.d
    sudo tee /etc/systemd/journald.conf.d/99-k8s-limit.conf > /dev/null <<'EOF'
[Journal]
SystemMaxUse=100M
RuntimeMaxUse=100M
EOF
    sudo systemctl restart systemd-journald
  "

  echo "[journald] $ip done"
}

# --- Run all prerequisite steps per node ---
# Order: swap → packages → kernel modules → sysctl → journald
total=${#ALL_NODES[@]}
idx=0
for node in "${ALL_NODES[@]}"; do
  idx=$((idx + 1))
  echo ""
  echo "============================================================"
  echo " [$idx/$total] Node: $node — Starting prerequisite setup"
  echo "============================================================"
  setup_swap "$node"
  setup_packages "$node"
  setup_kernel_modules "$node"
  setup_sysctl "$node"
  setup_journald "$node"
  echo ""
  echo "[done] $node — all prerequisite steps complete."
done

echo ""
echo "All nodes: prerequisite setup complete."
