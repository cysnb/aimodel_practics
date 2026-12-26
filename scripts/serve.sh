#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/service-common.sh
source "$SCRIPT_DIR/service-common.sh"

ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

MODEL="${MODEL:-models/skewers-obb.pt}"
HOST="${HOST:-0.0.0.0}"
PORT="${PORT:-8001}"
WORKERS="${WORKERS:-2}"
CONF_THRESHOLD="${CONF_THRESHOLD:-0.25}"
IMGSZ="${IMGSZ:-1024}"
DEVICE="${DEVICE:-0}"
API_KEY="${API_KEY:-}"
MAX_UPLOAD_MB="${MAX_UPLOAD_MB:-10}"
PID_FILE="${PID_FILE:-run/server.pid}"
LOG_FILE="${LOG_FILE:-logs/server.log}"

step_start "serve" "后台启动签子计数 HTTP 服务（${HOST}:${PORT}，workers=${WORKERS}，模型 ${MODEL}，阈值 ${CONF_THRESHOLD}）"

VENV_DIR="${VENV_DIR:-$HOME/.venvs/yolo}"
[ -x "$VENV_DIR/bin/python" ] || { echo "未找到虚拟环境：请先执行 make setup-yolo" >&2; exit 1; }
if [ ! -f "$MODEL" ]; then
  if [ "$MODEL" = "models/skewers-obb.pt" ]; then
    echo "模型文件不存在：$MODEL（请先执行 make train，或通过 MODEL=... 指定已有模型）" >&2
    exit 1
  fi
  echo "模型文件不存在：$MODEL" >&2
  exit 1
fi
if old_pid="$(read_live_pid "$PID_FILE")"; then
  echo "服务已在运行（pid ${old_pid}）：如需重启请先执行 make stop-server" >&2
  exit 1
fi
rm -f "$PID_FILE"

mkdir -p "$(dirname "$PID_FILE")" "$(dirname "$LOG_FILE")"

action "启动 Uvicorn 多 worker 服务"
export MODEL_PATH="$MODEL" CONF_THRESHOLD IMGSZ DEVICE API_KEY MAX_UPLOAD_MB OMP_NUM_THREADS=1
show_cmd "MODEL_PATH=${MODEL} CONF_THRESHOLD=${CONF_THRESHOLD} IMGSZ=${IMGSZ} DEVICE=${DEVICE} WORKERS=${WORKERS} ${VENV_DIR}/bin/python -m uvicorn app.yolo_server:app --host ${HOST} --port ${PORT} --workers ${WORKERS}"

if command -v setsid >/dev/null 2>&1; then
  setsid nohup "$VENV_DIR/bin/python" -m uvicorn app.yolo_server:app \
    --host "$HOST" --port "$PORT" --workers "$WORKERS" --log-level info \
    >>"$LOG_FILE" 2>&1 &
else
  nohup "$VENV_DIR/bin/python" -m uvicorn app.yolo_server:app \
    --host "$HOST" --port "$PORT" --workers "$WORKERS" --log-level info \
    >>"$LOG_FILE" 2>&1 &
fi
server_pid=$!
echo "$server_pid" > "$PID_FILE"
printf '服务进程 pid=%s，日志：%s\n' "$server_pid" "$LOG_FILE"

action "等待服务健康检查通过"
health_url="http://127.0.0.1:${PORT}/health"
if ! wait_http_ready "$health_url" "$server_pid" 90; then
  echo "服务启动失败，最近日志：" >&2
  tail -n 40 "$LOG_FILE" >&2 || true
  echo "$server_pid" > "$PID_FILE"
  stop_pidfile_process "$PID_FILE" 5 >/dev/null 2>&1 || true
  echo "启动服务失败" >&2
  exit 1
fi

printf '服务已就绪：%s\n' "$health_url"
printf '调用示例：curl -F "file=@test.jpg" http://127.0.0.1:%s/predict\n' "$PORT"
printf '并发测试：make test-api IMG=test.jpg N=8\n'
if [ -n "$API_KEY" ]; then
  printf '已启用 API Key 校验：请求头需携带 X-API-Key\n'
else
  printf '未设置 API_KEY，接口不鉴权（公网部署建议通过环境变量 API_KEY 开启校验）\n'
fi

step_ok
