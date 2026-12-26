#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

VENV_DIR="${VENV_DIR:-$HOME/.venvs/yolo}"
DATA="${DATA:-data/skewers/data.yaml}"
BASE_MODEL="${BASE_MODEL:-yolo11n-obb.pt}"
EPOCHS="${EPOCHS:-100}"
IMGSZ="${IMGSZ:-1024}"
BATCH="${BATCH:-8}"
DEVICE="${DEVICE:-0}"
WORKERS="${WORKERS:-4}"
RUN_NAME="${RUN_NAME:-skewers-obb}"
PROJECT="${PROJECT:-runs/obb}"
MODEL_OUT="${MODEL_OUT:-models/skewers-obb.pt}"
EVAL_CONF="${EVAL_CONF:-0.25}"
YOLO_CONFIG_DIR="${YOLO_CONFIG_DIR:-$HOME/.config/Ultralytics}"

ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

step_start "train" "使用 ultralytics YOLO-OBB 训练签子计数模型（基础模型 ${BASE_MODEL}，epochs=${EPOCHS}，imgsz=${IMGSZ}，batch=${BATCH}，device=${DEVICE}）"

[ -x "$VENV_DIR/bin/python" ] || { echo "未找到虚拟环境：请先执行 make setup-yolo" >&2; exit 1; }
[ -f "$DATA" ] || { echo "未找到数据集配置：$DATA（请先执行 make dataset-prepare）" >&2; exit 1; }

action "校验数据集"
show_cmd "${VENV_DIR}/bin/python scripts/dataset.py check --out data/skewers"
"$VENV_DIR/bin/python" "$SCRIPT_DIR/dataset.py" check --out "$(dirname "$DATA")"

action "开始训练（日志同时写入 ${PROJECT}/${RUN_NAME}）"
export YOLO_CONFIG_DIR
show_cmd "${VENV_DIR}/bin/yolo obb train model=${BASE_MODEL} data=${DATA} epochs=${EPOCHS} imgsz=${IMGSZ} batch=${BATCH} device=${DEVICE} workers=${WORKERS} project=${PROJECT} name=${RUN_NAME} exist_ok=True"
"$VENV_DIR/bin/yolo" obb train \
  "model=${BASE_MODEL}" \
  "data=${DATA}" \
  "epochs=${EPOCHS}" \
  "imgsz=${IMGSZ}" \
  "batch=${BATCH}" \
  "device=${DEVICE}" \
  "workers=${WORKERS}" \
  "project=${PROJECT}" \
  "name=${RUN_NAME}" \
  exist_ok=True

best_weight="${PROJECT}/${RUN_NAME}/weights/best.pt"
[ -f "$best_weight" ] || { echo "训练未产出权重文件：$best_weight" >&2; exit 1; }

action "导出最佳权重到 ${MODEL_OUT}"
mkdir -p "$(dirname "$MODEL_OUT")"
run_cmd cp -f "$best_weight" "$MODEL_OUT"

action "在验证集上评估计数误差与 mAP（阈值 ${EVAL_CONF}）"
show_cmd "${VENV_DIR}/bin/python scripts/evaluate.py --model ${MODEL_OUT} --data ${DATA} --imgsz ${IMGSZ} --device ${DEVICE} --conf ${EVAL_CONF}"
"$VENV_DIR/bin/python" "$SCRIPT_DIR/evaluate.py" \
  --model "$MODEL_OUT" \
  --data "$DATA" \
  --imgsz "$IMGSZ" \
  --device "$DEVICE" \
  --conf "$EVAL_CONF"

printf '模型文件：%s\n' "$MODEL_OUT"
printf '启动服务示例：CONF_THRESHOLD=%s make serve\n' "$EVAL_CONF"

step_ok
