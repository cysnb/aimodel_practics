#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

export PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
PYTHON_VERSION="${PYTHON_VERSION:-3.13}"

step_start "install-python" "通过 pyenv 安装 Python ${PYTHON_VERSION} 最新版本并设为全局版本"

[ -x "$PYENV_ROOT/bin/pyenv" ] || { echo "未找到 pyenv：请先执行 make init-pyenv" >&2; exit 1; }
export PATH="$PYENV_ROOT/bin:$PATH"
show_cmd "eval \"\$(pyenv init -)\""
eval "$(pyenv init -)"

latest_installed() {
  pyenv versions --bare 2>/dev/null \
    | grep -E "^${PYTHON_VERSION}\.[0-9]+$" \
    | sort -V \
    | tail -1 || true
}

show_cmd "pyenv versions --bare"
target="$(latest_installed)"
if [ -n "$target" ]; then
  printf '已检测到 Python：%s\n' "$target"
  action "使用 pyenv 将 Python 全局版本设为 ${target}"
  run_cmd pyenv global "$target"
  printf 'Python 版本：%s（已安装，跳过安装）\n' "$target"
  step_skip
  exit 0
fi

action "使用 pyenv 安装 Python ${PYTHON_VERSION} 版本"
show_cmd "pyenv install ${PYTHON_VERSION}"
pyenv install "$PYTHON_VERSION"

show_cmd "pyenv versions --bare"
target="$(latest_installed)"
[ -n "$target" ] || { echo "Python 安装失败：未找到 ${PYTHON_VERSION}.x" >&2; exit 1; }

action "使用 pyenv 将 Python 全局版本设为 ${target}"
run_cmd pyenv global "$target"

show_cmd "${PYENV_ROOT}/versions/${target}/bin/python -V"
py_ver="$("$PYENV_ROOT/versions/$target/bin/python" -V 2>&1)"
printf 'Python 版本：%s\n' "$py_ver"
case "$py_ver" in
  "Python ${PYTHON_VERSION}."*) ;;
  *) echo "Python 版本不符合预期：$py_ver" >&2; exit 1 ;;
esac

step_ok
