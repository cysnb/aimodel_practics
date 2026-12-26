#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
BASHRC="$HOME/.bashrc"

step_start "clean" "清理 nvm（${NVM_DIR}）、pyenv（${PYENV_ROOT}）及 ~/.bashrc 中的加载配置"

if [ "${FORCE:-0}" != "1" ]; then
  read -r -p "确认清理上述目录？[y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "已取消"; exit 0 ;;
  esac
fi

action "删除 nvm 与 pyenv 目录"
show_cmd "rm -rf ${NVM_DIR} ${PYENV_ROOT}"
rm -rf "$NVM_DIR" "$PYENV_ROOT"

if [ -f "$BASHRC" ]; then
  action "从 ${BASHRC} 中移除 nvm 与 pyenv 加载配置"
  tmp="$(mktemp)"
  awk '
    /# >>> nvm >>>/ { skip=1 }
    /# >>> pyenv >>>/ { skip=1 }
    /# >>> pyenv mirror >>>/ { skip=1 }
    skip && /# <<< nvm <<</ { skip=0; next }
    skip && /# <<< pyenv <<</ { skip=0; next }
    skip && /# <<< pyenv mirror <<</ { skip=0; next }
    !skip
  ' "$BASHRC" > "$tmp"
  mv "$tmp" "$BASHRC"
fi

step_ok
