#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
NODE_VERSION="${NODE_VERSION:-26}"
PYTHON_VERSION="${PYTHON_VERSION:-3.13}"

step_start "status" "检查 nvm、pyenv、Node.js、Python 环境状态"

fail=0

printf '== 环境状态 ==\n'

if [ -s "$NVM_DIR/nvm.sh" ]; then
  printf 'nvm：已安装（%s）\n' "$NVM_DIR"
else
  printf 'nvm：未安装\n'
  fail=1
fi

if [ -x "$PYENV_ROOT/bin/pyenv" ]; then
  printf 'pyenv：已安装（%s）\n' "$PYENV_ROOT"
else
  printf 'pyenv：未安装\n'
  fail=1
fi

show_cmd "bash -lc 'node -v'"
node_ver="$(env -u SHELLOPTS -u BASHOPTS bash -lc 'node -v 2>/dev/null' || true)"
show_cmd "bash -lc 'python -V'"
python_ver="$(env -u SHELLOPTS -u BASHOPTS bash -lc 'python -V 2>&1' || true)"

printf 'Node.js：%s\n' "${node_ver:-未找到}"
printf 'Python：%s\n' "${python_ver:-未找到}"

show_cmd "npm config get registry"
printf 'npm 源：%s\n' "$(env -u SHELLOPTS -u BASHOPTS bash -lc 'npm config get registry 2>/dev/null' || true)"
show_cmd "pip config get global.index-url"
printf 'pip 源：%s\n' "$(env -u SHELLOPTS -u BASHOPTS bash -lc 'pip config get global.index-url 2>/dev/null' || true)"

case "$node_ver" in
  v"${NODE_VERSION}".*) ;;
  *) printf 'Node.js 版本不符合要求：需要 v%s.x\n' "$NODE_VERSION"; fail=1 ;;
esac

case "$python_ver" in
  "Python ${PYTHON_VERSION}".*) ;;
  *) printf 'Python 版本不符合要求：需要 %s.x\n' "$PYTHON_VERSION"; fail=1 ;;
esac

if [ "$fail" -ne 0 ]; then
  printf '结果：环境未就绪\n'
  exit 1
fi

printf '结果：环境就绪\n'
step_ok
