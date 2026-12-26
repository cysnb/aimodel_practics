#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
NVM_VERSION="${NVM_VERSION:-v0.40.3}"

step_start "install-nvm" "下载并安装 nvm ${NVM_VERSION} 到 ${NVM_DIR}，并在 ~/.bashrc 写入加载配置"

if [ -s "$NVM_DIR/nvm.sh" ]; then
  printf '已检测到 nvm：%s\n' "$NVM_DIR"
  step_skip
  exit 0
fi

action "使用官方安装脚本安装 nvm ${NVM_VERSION} 版本"
show_cmd "curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh | PROFILE=/dev/null bash"
mkdir -p "$NVM_DIR"
curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" \
  | PROFILE=/dev/null bash

[ -s "$NVM_DIR/nvm.sh" ] || { echo "nvm 安装失败：未找到 $NVM_DIR/nvm.sh" >&2; exit 1; }

BASHRC="$HOME/.bashrc"
touch "$BASHRC"
if ! grep -q '>>> nvm >>>' "$BASHRC"; then
  action "向 ${BASHRC} 写入 nvm 加载配置"
  cat >> "$BASHRC" <<'EOF'

# >>> nvm >>>
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
# <<< nvm <<<
EOF
else
  printf '已存在 nvm 加载配置，跳过写入：%s\n' "$BASHRC"
fi

step_ok
