#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/service-common.sh
source "$SCRIPT_DIR/service-common.sh"

VENV_DIR="${VENV_DIR:-$HOME/.venvs/vllm}"
RUN_DIR="${VLLM_RUN_DIR:-$HOME/vllm}"
PID_FILE="$RUN_DIR/run.pid"
LOG_FILE="$RUN_DIR/vllm.log"

MODEL="${MODEL:-Qwen/Qwen3-4B-AWQ}"
SERVED_MODEL_NAME="${SERVED_MODEL_NAME:-qwen3-4b-awq}"
VLLM_HOST="${VLLM_HOST:-0.0.0.0}"
VLLM_PORT="${VLLM_PORT:-8000}"
MAX_MODEL_LEN="${MAX_MODEL_LEN:-32768}"
GPU_MEMORY_UTILIZATION="${GPU_MEMORY_UTILIZATION:-0.9}"
VLLM_API_KEY="${VLLM_API_KEY:-}"
VLLM_WAIT_SECONDS="${VLLM_WAIT_SECONDS:-900}"
VLLM_USE_MODELSCOPE="${VLLM_USE_MODELSCOPE:-true}"
ENABLE_TOOL_CALL="${ENABLE_TOOL_CALL:-1}"
TOOL_CALL_PARSER="${TOOL_CALL_PARSER:-hermes}"

step_start "serve-vllm" "以 vLLM 启动 ${MODEL}（对外模型名 ${SERVED_MODEL_NAME}），监听 ${VLLM_HOST}:${VLLM_PORT}，提供 OpenAI 兼容接口"

[ -x "$VENV_DIR/bin/vllm" ] || { echo "未找到 vLLM：请先执行 make install-vllm" >&2; exit 1; }

mkdir -p "$RUN_DIR"

if old_pid="$(read_live_pid "$PID_FILE")"; then
  printf 'vLLM 已在运行（PID %s），跳过启动\n' "$old_pid"
  step_skip
  exit 0
fi
rm -f "$PID_FILE"

if [ -z "$VLLM_API_KEY" ]; then
  action "未设置 VLLM_API_KEY：将以无鉴权方式启动（公网访问有风险，建议设置该环境变量）"
fi

args=(
  serve "$MODEL"
  --served-model-name "$SERVED_MODEL_NAME"
  --host "$VLLM_HOST"
  --port "$VLLM_PORT"
  --max-model-len "$MAX_MODEL_LEN"
  --gpu-memory-utilization "$GPU_MEMORY_UTILIZATION"
)
if [ -n "$VLLM_API_KEY" ]; then
  args+=(--api-key "$VLLM_API_KEY")
fi
if [ "$ENABLE_TOOL_CALL" = "1" ]; then
  args+=(--enable-auto-tool-choice --tool-call-parser "$TOOL_CALL_PARSER")
fi

action "后台启动 vLLM，日志写入 ${LOG_FILE}"
show_cmd "VLLM_USE_MODELSCOPE=${VLLM_USE_MODELSCOPE} ${VENV_DIR}/bin/vllm ${args[*]} >> ${LOG_FILE} 2>&1 &"
VLLM_USE_MODELSCOPE="$VLLM_USE_MODELSCOPE" \
  nohup "$VENV_DIR/bin/vllm" "${args[@]}" >> "$LOG_FILE" 2>&1 &
pid=$!
echo "$pid" > "$PID_FILE"
printf '已启动 vLLM（PID %s）\n' "$pid"

curl_auth=()
if [ -n "$VLLM_API_KEY" ]; then
  curl_auth=(-H "Authorization: Bearer ${VLLM_API_KEY}")
fi

action "等待服务就绪（最多 ${VLLM_WAIT_SECONDS}s）：curl http://127.0.0.1:${VLLM_PORT}/v1/models"
if ! wait_http_ready "http://127.0.0.1:${VLLM_PORT}/v1/models" "$pid" "$VLLM_WAIT_SECONDS" "${curl_auth[@]}"; then
  if kill -0 "$pid" 2>/dev/null; then
    echo "等待服务就绪超时（${VLLM_WAIT_SECONDS}s）。最近日志：" >&2
  else
    echo "vLLM 进程已退出，启动失败。最近日志：" >&2
    rm -f "$PID_FILE"
  fi
  tail -n 50 "$LOG_FILE" >&2 || true
  exit 1
fi

show_cmd "curl -fsS ${curl_auth[*]:-} http://127.0.0.1:${VLLM_PORT}/v1/models"
curl -fsS "${curl_auth[@]}" "http://127.0.0.1:${VLLM_PORT}/v1/models"
printf '\n'
printf 'OpenAI 兼容接口：http://127.0.0.1:%s/v1\n' "$VLLM_PORT"
printf '模型名：%s\n' "$SERVED_MODEL_NAME"
step_ok
