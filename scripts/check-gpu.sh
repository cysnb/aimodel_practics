#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/gpu-common.sh
source "$SCRIPT_DIR/gpu-common.sh"

step_start "check-gpu" "检查 NVIDIA GPU 驱动、CUDA 版本与显存"

if ! command -v nvidia-smi >/dev/null 2>&1; then
  echo "未找到 nvidia-smi：请确认服务器已安装 NVIDIA 驱动" >&2
  exit 1
fi
if ! gpu_available; then
  echo "nvidia-smi 执行失败：请确认 NVIDIA 驱动工作正常" >&2
  exit 1
fi

show_cmd "nvidia-smi --query-gpu=name,driver_version,memory.total,compute_cap --format=csv,noheader"
gpu_load_info
printf 'GPU 信息：\n%s\n' "$GPU_INFO"

show_cmd "nvidia-smi"
nvidia-smi

if [ -n "$GPU_CUDA_VERSION" ]; then
  printf '驱动支持的最高 CUDA 版本：%s\n' "$GPU_CUDA_VERSION"
else
  printf '未能解析 CUDA 版本，请查看上面的 nvidia-smi 输出\n'
fi

step_ok
