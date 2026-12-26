#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
NODE_VERSION="${NODE_VERSION:-26}"

step_start "install-node" "通过 nvm 安装 Node.js ${NODE_VERSION} 并设为默认版本"

[ -s "$NVM_DIR/nvm.sh" ] || { echo "未找到 nvm：请先执行 make init-nvm" >&2; exit 1; }
show_cmd "source ${NVM_DIR}/nvm.sh"
# shellcheck disable=SC1091
source "$NVM_DIR/nvm.sh"

show_cmd "nvm version ${NODE_VERSION}"
installed="$(nvm version "$NODE_VERSION" 2>/dev/null || true)"
if [ -n "$installed" ] && [ "$installed" != "N/A" ] && [ "$installed" != "none" ]; then
  printf '已检测到 Node.js：%s\n' "$installed"
  run_cmd nvm alias default "$installed" >/dev/null
  step_skip
  exit 0
fi

action "使用 nvm 安装 Node.js ${NODE_VERSION} 版本"
run_cmd nvm install "$NODE_VERSION"

show_cmd "nvm version ${NODE_VERSION}"
resolved="$(nvm version "$NODE_VERSION")"
run_cmd nvm alias default "$resolved" >/dev/null
run_cmd nvm use "$resolved" >/dev/null

show_cmd "node -v"
node_ver="$(node -v)"
printf 'Node.js 版本：%s\n' "$node_ver"
case "$node_ver" in
  v"${NODE_VERSION}."*) ;;
  *) echo "Node.js 版本不符合预期：$node_ver" >&2; exit 1 ;;
esac

step_ok
