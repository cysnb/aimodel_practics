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
VLLM_PORT="${VLLM_PORT:-8000}"
VLLM_API_KEY="${VLLM_API_KEY:-}"

step_start "status-vllm" "检查 vLLM 运行状态与 OpenAI 兼容接口（http://127.0.0.1:${VLLM_PORT}/v1/models）"

printf '== vLLM 状态 ==\n'

if [ -x "$VENV_DIR/bin/vllm" ]; then
  printf 'vLLM：已安装（%s，%s）\n' "$("$VENV_DIR/bin/vllm" --version 2>/dev/null || echo 未知版本)" "$VENV_DIR"
else
  printf 'vLLM：未安装\n'
fi

running=0
if pid="$(read_live_pid "$PID_FILE")"; then
  printf '进程：运行中（PID %s）\n' "$pid"
  running=1
elif [ -f "$PID_FILE" ]; then
  printf '进程：未运行（PID 文件残留：%s）\n' "$PID_FILE"
else
  printf '进程：未运行\n'
fi

curl_auth=()
if [ -n "$VLLM_API_KEY" ]; then
  curl_auth=(-H "Authorization: Bearer ${VLLM_API_KEY}")
fi

healthy=0
show_cmd "curl -fsS http://127.0.0.1:${VLLM_PORT}/v1/models"
if models_json="$(curl -fsS --max-time 5 "${curl_auth[@]}" "http://127.0.0.1:${VLLM_PORT}/v1/models" 2>/dev/null)"; then
  healthy=1
  printf '接口：可用\n%s\n' "$models_json"
else
  printf '接口：不可用（http://127.0.0.1:%s/v1/models）\n' "$VLLM_PORT"
fi

if [ -f "$LOG_FILE" ]; then
  printf '最近日志（%s）：\n' "$LOG_FILE"
  tail -n 10 "$LOG_FILE" || true
else
  printf '日志：未找到 %s\n' "$LOG_FILE"
fi

if [ "$running" = "1" ] && [ "$healthy" = "1" ]; then
  printf '结果：vLLM 就绪\n'
  step_ok
else
  echo "结果：vLLM 未就绪" >&2
  exit 1
fi
