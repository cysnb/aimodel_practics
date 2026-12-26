#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/service-common.sh
source "$SCRIPT_DIR/service-common.sh"

PID_FILE="${PID_FILE:-run/server.pid}"
PORT="${PORT:-8001}"

step_start "status-server" "检查签子计数 HTTP 服务运行状态（端口 ${PORT}）"

if ! pid="$(read_live_pid "$PID_FILE")"; then
  if [ -f "$PID_FILE" ]; then
    echo "服务状态：未运行（pid=$(cat "$PID_FILE" 2>/dev/null || true) 已退出）"
  else
    echo "服务状态：未运行（无 PID 文件）"
  fi
  exit 1
fi

show_cmd "ps -o pid,ppid,etime,cmd -p ${pid}"
ps -o pid,ppid,etime,cmd -p "$pid" || true

show_cmd "curl -fsS http://127.0.0.1:${PORT}/health"
if health="$(curl -fsS --max-time 3 "http://127.0.0.1:${PORT}/health" 2>/dev/null)"; then
  printf '健康检查：%s\n' "$health"
else
  echo "健康检查：失败（进程存活但接口无响应，请查看 logs/server.log）" >&2
  exit 1
fi

child_count="$(pgrep -P "$pid" 2>/dev/null | wc -l | tr -d ' ' || true)"
printf '服务状态：运行中（master pid=%s，子进程数=%s）\n' "$pid" "${child_count:-0}"
step_ok
