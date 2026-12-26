#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/service-common.sh
source "$SCRIPT_DIR/service-common.sh"

RUN_DIR="${VLLM_RUN_DIR:-$HOME/vllm}"
PID_FILE="$RUN_DIR/run.pid"

step_start "stop-vllm" "停止由 make serve-vllm 启动的 vLLM 进程（PID 文件 ${PID_FILE}）"

stop_pidfile_process "$PID_FILE" 20

step_ok
