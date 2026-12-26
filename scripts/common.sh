#!/usr/bin/env bash
set -Eeuo pipefail

STEP_NAME=""
STEP_DESC=""
STEP_START=0

step_start() {
  STEP_NAME="$1"
  STEP_DESC="$2"
  STEP_START=$(date +%s)
  printf '\n==> %s\n' "$STEP_NAME"
  printf '将要做什么：%s\n' "$STEP_DESC"
}

action() {
  printf '现在开始：%s\n' "$*"
}

show_cmd() {
  printf '执行命令：%s\n' "$*"
}

run_cmd() {
  show_cmd "$*"
  "$@"
}

step_ok() {
  local elapsed=$(( $(date +%s) - STEP_START ))
  printf '状态：成功（耗时 %ss）\n' "$elapsed"
}

step_skip() {
  local elapsed=$(( $(date +%s) - STEP_START ))
  printf '状态：成功（已安装，跳过；耗时 %ss）\n' "$elapsed"
}

_on_error() {
  local code=$?
  local elapsed=$(( $(date +%s) - STEP_START ))
  printf '状态：失败（退出码 %d，耗时 %ss）\n' "$code" "$elapsed" >&2
  exit "$code"
}

trap '_on_error' ERR
