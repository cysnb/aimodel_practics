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
YOLO_PYTHON_VERSION="${YOLO_PYTHON_VERSION:-3.12}"
VENV_DIR="${VENV_DIR:-$HOME/.venvs/yolo}"
PYTHON_BUILD_MIRROR_URL="${PYTHON_BUILD_MIRROR_URL:-https://mirrors.tuna.tsinghua.edu.cn/python}"
PIP_INDEX_URL="${PIP_INDEX_URL:-https://pypi.tuna.tsinghua.edu.cn/simple}"

step_start "setup-yolo-python" "准备独立运行环境：Python ${YOLO_PYTHON_VERSION}（pyenv）与虚拟环境 ${VENV_DIR}"

ensure_pyenv_python "$YOLO_PYTHON_VERSION"
ensure_venv "$VENV_DIR" "$PYTHON_BASE_BIN" "$PIP_INDEX_URL"

step_ok

step_start "setup-yolo-torch" "检测 CUDA 版本并安装匹配的 PyTorch CUDA 版与 ultralytics / FastAPI 依赖"

torch_index_url="${TORCH_INDEX_URL:-}"
detected_cuda=""
if gpu_load_info; then
  detected_cuda="$GPU_CUDA_VERSION"
fi

if [ -z "$torch_index_url" ]; then
  if [ -z "$detected_cuda" ]; then
    printf '未检测到 NVIDIA GPU / CUDA 驱动，将安装 CPU 版 PyTorch\n'
    torch_index_url="https://download.pytorch.org/whl/cpu"
  else
    printf '驱动支持 CUDA：%s\n' "$detected_cuda"
    cuda_tag="$(printf '%s\n%s\n%s\n%s\n%s\n' 12.8 12.6 12.4 12.1 11.8 \
      | sort -V \
      | awk -v v="$detected_cuda" '$1 <= v { last=$1 } END { print last }')"
    case "$cuda_tag" in
      12.8) torch_index_url="https://download.pytorch.org/whl/cu128" ;;
      12.6) torch_index_url="https://download.pytorch.org/whl/cu126" ;;
      12.4) torch_index_url="https://download.pytorch.org/whl/cu124" ;;
      12.1) torch_index_url="https://download.pytorch.org/whl/cu121" ;;
      *) torch_index_url="https://download.pytorch.org/whl/cu118" ;;
    esac
  fi
fi
printf 'PyTorch 安装源：%s\n' "$torch_index_url"

action "安装 torch 与 torchvision"
show_cmd "${VENV_DIR}/bin/pip install torch torchvision --index-url ${torch_index_url}"
"$VENV_DIR/bin/pip" install torch torchvision --index-url "$torch_index_url"

action "安装 ultralytics、FastAPI、Uvicorn 等依赖（pip 源 ${PIP_INDEX_URL}）"
show_cmd "${VENV_DIR}/bin/pip install ultralytics fastapi 'uvicorn[standard]' python-multipart pillow pyyaml -i ${PIP_INDEX_URL}"
"$VENV_DIR/bin/pip" install ultralytics fastapi "uvicorn[standard]" python-multipart pillow pyyaml -i "$PIP_INDEX_URL"

action "验证安装结果"
show_cmd "${VENV_DIR}/bin/python -c '...'"
"$VENV_DIR/bin/python" - <<'PY'
import sys
import torch
import ultralytics
import fastapi
import uvicorn

print(f"Python: {sys.version.split()[0]}")
print(f"PyTorch: {torch.__version__} (CUDA 可用: {torch.cuda.is_available()})")
if torch.cuda.is_available():
    print(f"GPU: {torch.cuda.get_device_name(0)}")
print(f"ultralytics: {ultralytics.__version__}")
print(f"fastapi: {fastapi.__version__}")
print(f"uvicorn: {uvicorn.__version__}")
if not torch.cuda.is_available():
    print("提示：当前 PyTorch 无法使用 CUDA，训练将回落到 CPU；如服务器有 GPU，请检查驱动或通过 TORCH_INDEX_URL 指定安装源后重跑 make setup-yolo")
PY

step_ok
