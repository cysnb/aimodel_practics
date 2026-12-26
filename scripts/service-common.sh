#!/usr/bin/env bash
set -Eeuo pipefail

read_live_pid() {
  local pid_file="$1" pid
  [ -f "$pid_file" ] || return 1
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [ -n "$pid" ] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  printf '%s' "$pid"
}

stop_pidfile_process() {
  local pid_file="$1" grace_seconds="${2:-15}" pid
  if [ ! -f "$pid_file" ]; then
    printf '未找到 PID 文件：%s（服务可能未运行）\n' "$pid_file"
    return 0
  fi

  pid="$(cat "$pid_file" 2>/dev/null || true)"
  if [ -z "$pid" ] || ! kill -0 "$pid" 2>/dev/null; then
    printf '进程不存在（pid=%s），清理 PID 文件\n' "${pid:-空}"
    rm -f "$pid_file"
    return 0
  fi

  action "发送 SIGTERM 停止进程（pid=${pid}）"
  kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true

  local waited=0
  while [ "$waited" -lt "$grace_seconds" ]; do
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
    waited=$((waited + 1))
  done

  if kill -0 "$pid" 2>/dev/null; then
    action "进程 ${grace_seconds}s 内未退出，发送 SIGKILL"
    kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
  fi

  rm -f "$pid_file"
  printf '已停止进程（pid=%s）\n' "$pid"
}

wait_http_ready() {
  local url="$1" pid="$2" timeout_seconds="$3"
  shift 3
  local deadline=$(( $(date +%s) + timeout_seconds ))
  while [ "$(date +%s)" -lt "$deadline" ]; do
    if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
      return 1
    fi
    if curl -fsS --max-time 3 "$@" "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  return 1
}
