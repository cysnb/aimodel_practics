#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/gpu-common.sh
source "$SCRIPT_DIR/gpu-common.sh"
# shellcheck source=scripts/python-common.sh
source "$SCRIPT_DIR/python-common.sh"

export PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
VLLM_PYTHON_VERSION="${VLLM_PYTHON_VERSION:-3.12}"
VENV_DIR="${VENV_DIR:-$HOME/.venvs/vllm}"
PIP_INDEX_URL="${PIP_INDEX_URL:-https://pypi.tuna.tsinghua.edu.cn/simple}"

step_start "install-vllm" "在独立 Python ${VLLM_PYTHON_VERSION} 虚拟环境（${VENV_DIR}）中安装 vLLM 与 modelscope，并检查 NVIDIA GPU 是否可用"

show_cmd "nvidia-smi"
if ! gpu_load_info; then
  echo "未检测到可用 NVIDIA GPU（nvidia-smi 不可用）：AWQ 模型需要 GPU 与 NVIDIA 驱动" >&2
  exit 1
fi
printf 'GPU：%s\n' "${GPU_INFO:-未知}"
if ! gpu_check_min_compute_cap 7.5; then
  echo "AWQ 量化需要 compute capability >= 7.5" >&2
  exit 1
fi

ensure_pyenv_python "$VLLM_PYTHON_VERSION"

skipped=0
if [ -x "$VENV_DIR/bin/vllm" ] && "$VENV_DIR/bin/vllm" --version >/dev/null 2>&1; then
  printf '已检测到 vLLM：%s\n' "$("$VENV_DIR/bin/vllm" --version 2>/dev/null || true)"
  skipped=1
else
  ensure_venv "$VENV_DIR" "$PYTHON_BASE_BIN" "$PIP_INDEX_URL"

  action "在虚拟环境中安装 vLLM 与 modelscope（pip 源 ${PIP_INDEX_URL}）"
  show_cmd "${VENV_DIR}/bin/pip install -i ${PIP_INDEX_URL} vllm modelscope"
  "$VENV_DIR/bin/pip" install -i "$PIP_INDEX_URL" vllm modelscope
fi

show_cmd "${VENV_DIR}/bin/vllm --version"
"$VENV_DIR/bin/vllm" --version
show_cmd "${VENV_DIR}/bin/python -c 'import modelscope'"
"$VENV_DIR/bin/python" -c 'import modelscope'

if [ "$skipped" = "1" ]; then
  step_skip
else
  step_ok
fi
