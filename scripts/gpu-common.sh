#!/usr/bin/env bash
set -Eeuo pipefail

GPU_INFO=""
GPU_CUDA_VERSION=""

gpu_available() {
  command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1
}

gpu_load_info() {
  gpu_available || return 1
  GPU_INFO="$(nvidia-smi --query-gpu=name,driver_version,memory.total,compute_cap --format=csv,noheader 2>/dev/null || true)"
  GPU_CUDA_VERSION="$(nvidia-smi 2>/dev/null | grep -oE 'CUDA Version: [0-9]+\.[0-9]+' | head -1 | awk '{print $3}' || true)"
  return 0
}

gpu_check_min_compute_cap() {
  local min="${1:?缺少最小 compute capability 参数}"
  [ -n "${GPU_INFO:-}" ] || return 0
  local line cap
  while IFS= read -r line; do
    cap="$(printf '%s' "$line" | awk -F',' '{gsub(/ /, "", $4); print $4}')"
    if [ -n "$cap" ] && awk -v c="$cap" -v m="$min" 'BEGIN { exit !(c < m) }'; then
      echo "GPU compute capability ${cap} < ${min}：不满足要求" >&2
      return 1
    fi
  done <<< "$GPU_INFO"
  return 0
}
