#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=scripts/service-common.sh
source "$SCRIPT_DIR/service-common.sh"

PID_FILE="${PID_FILE:-run/server.pid}"

step_start "stop-server" "停止签子计数 HTTP 服务（PID 文件 ${PID_FILE}）"

stop_pidfile_process "$PID_FILE" 15

step_ok
