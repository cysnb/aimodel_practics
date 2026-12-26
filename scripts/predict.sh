#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

VENV_DIR="${VENV_DIR:-$HOME/.venvs/yolo}"
MODEL="${MODEL:-models/skewers-obb.pt}"
IMG="${IMG:-}"
CONF="${CONF:-0.25}"
IMGSZ="${IMGSZ:-1024}"
DEVICE="${DEVICE:-0}"
SAVE="${SAVE:-}"

step_start "predict" "使用模型 ${MODEL} 对指定图片做离线计数推理"

[ -x "$VENV_DIR/bin/python" ] || { echo "未找到虚拟环境：请先执行 make setup-yolo" >&2; exit 1; }
[ -n "$IMG" ] || { echo "请通过 IMG=/path/to/image.jpg 指定待识别图片或目录" >&2; exit 1; }
[ -e "$IMG" ] || { echo "输入路径不存在：$IMG" >&2; exit 1; }

action "执行离线推理（置信度阈值 ${CONF}）"
show_cmd "${VENV_DIR}/bin/python scripts/infer.py --model ${MODEL} --source ${IMG} --conf ${CONF} --imgsz ${IMGSZ} --device ${DEVICE} ${SAVE:+--save ${SAVE}}"
"$VENV_DIR/bin/python" "$SCRIPT_DIR/infer.py" \
  --model "$MODEL" \
  --source "$IMG" \
  --conf "$CONF" \
  --imgsz "$IMGSZ" \
  --device "$DEVICE" \
  ${SAVE:+--save "$SAVE"}

step_ok
