#!/bin/bash
# Multipass VM 관리 스크립트
# 사용법: ./multipass-launch.sh <command> [VM 이름들...]

set -euo pipefail

# ── 설정 ──────────────────────────────────────────
CPUS=1
MEMORY=4G
DISK=20G
IMAGE=22.04
SSH_PUB_KEY="$HOME/.ssh/id_ed25519.pub"
DEFAULT_NAMES=(master-1 master-2 master-3 worker-1 worker-2 worker-3)
# ──────────────────────────────────────────────────

usage() {
  cat <<EOF
사용법: $(basename "$0") <command> [VM 이름...]

Commands:
  create [이름...]   VM 생성 + SSH 키 배포 (이름 생략 시 기본 6대)
  delete [이름...]   VM 삭제 (이름 생략 시 기본 6대)
  list               VM 목록 확인

예시:
  $(basename "$0") create
  $(basename "$0") create master-1 master-2
  $(basename "$0") delete
  $(basename "$0") delete worker-1
EOF
  exit 1
}

cmd_create() {
  local NAMES=("$@")
  [ ${#NAMES[@]} -eq 0 ] && NAMES=("${DEFAULT_NAMES[@]}")

  echo "▶ VM 생성 시작 (CPUs: ${CPUS}, Memory: ${MEMORY}, Disk: ${DISK})"
  echo "  대상: ${NAMES[*]}"
  echo ""

  local PIDS=()
  local FAILED=()

  for NAME in "${NAMES[@]}"; do
    echo "  [→] ${NAME} 생성 중..."
    multipass launch "${IMAGE}" \
      --name "${NAME}" \
      --cpus "${CPUS}" \
      --memory "${MEMORY}" \
      --disk "${DISK}" &
    PIDS+=($!)
  done

  echo ""
  echo "⏳ 모든 VM 완료 대기 중..."

  for i in "${!PIDS[@]}"; do
    if wait "${PIDS[$i]}"; then
      echo "  [✓] ${NAMES[$i]} 완료"
    else
      echo "  [✗] ${NAMES[$i]} 실패"
      FAILED+=("${NAMES[$i]}")
    fi
  done

  if [ ${#FAILED[@]} -ne 0 ]; then
    echo "⚠️  실패한 VM: ${FAILED[*]}"
    exit 1
  fi

  echo ""
  echo "── SSH 키 배포 ──────────────────────────────"
  local PUB_KEY
  PUB_KEY=$(cat "${SSH_PUB_KEY}")
  for NAME in "${NAMES[@]}"; do
    multipass exec "${NAME}" -- bash -c "mkdir -p ~/.ssh && echo '${PUB_KEY}' >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
    echo "  [✓] ${NAME} SSH 키 배포 완료"
  done

  echo ""
  echo "── VM 목록 ──────────────────────────────────"
  multipass list
}

cmd_delete() {
  local NAMES=("$@")
  [ ${#NAMES[@]} -eq 0 ] && NAMES=("${DEFAULT_NAMES[@]}")

  echo "▶ VM 삭제: ${NAMES[*]}"
  for NAME in "${NAMES[@]}"; do
    multipass delete "${NAME}" 2>/dev/null && echo "  [✓] ${NAME} 삭제" || echo "  [-] ${NAME} 없음"
  done
  multipass purge
  echo ""
  echo "── VM 목록 ──────────────────────────────────"
  multipass list
}

# ── 진입점 ───────────────────────────────────────
COMMAND="${1:-}"
[ -z "$COMMAND" ] && usage
shift

case "$COMMAND" in
  create) cmd_create "$@" ;;
  delete) cmd_delete "$@" ;;
  list)   multipass list ;;
  *)      usage ;;
esac
