#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

export PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
PYTHON_VERSION="${PYTHON_VERSION:-3.13}"
PYTHON_BUILD_MIRROR_URL="${PYTHON_BUILD_MIRROR_URL:-https://mirrors.tuna.tsinghua.edu.cn/python}"
PIP_INDEX_URL="${PIP_INDEX_URL:-https://pypi.tuna.tsinghua.edu.cn/simple}"

step_start "install-python" "通过 pyenv 安装 Python ${PYTHON_VERSION} 最新版本（下载源 ${PYTHON_BUILD_MIRROR_URL}），设为全局版本，并将 pip 源配置为国内源（${PIP_INDEX_URL}）"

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
  skipped=1
else
  action "使用 pyenv 安装 Python ${PYTHON_VERSION} 版本（下载源 ${PYTHON_BUILD_MIRROR_URL}）"
  show_cmd "PYTHON_BUILD_MIRROR_URL=${PYTHON_BUILD_MIRROR_URL} PYTHON_BUILD_MIRROR_URL_SKIP_CHECKSUM=1 pyenv install ${PYTHON_VERSION}"
  PYTHON_BUILD_MIRROR_URL="$PYTHON_BUILD_MIRROR_URL" \
  PYTHON_BUILD_MIRROR_URL_SKIP_CHECKSUM=1 \
    pyenv install "$PYTHON_VERSION"

  show_cmd "pyenv versions --bare"
  target="$(latest_installed)"
  [ -n "$target" ] || { echo "Python 安装失败：未找到 ${PYTHON_VERSION}.x" >&2; exit 1; }

  action "使用 pyenv 将 Python 全局版本设为 ${target}"
  run_cmd pyenv global "$target"
  skipped=0
fi

show_cmd "${PYENV_ROOT}/versions/${target}/bin/python -V"
py_ver="$("$PYENV_ROOT/versions/$target/bin/python" -V 2>&1)"
printf 'Python 版本：%s\n' "$py_ver"
case "$py_ver" in
  "Python ${PYTHON_VERSION}."*) ;;
  *) echo "Python 版本不符合预期：$py_ver" >&2; exit 1 ;;
esac

PIP_BIN="$PYENV_ROOT/versions/$target/bin/pip"
[ -x "$PIP_BIN" ] || { echo "未找到 pip：$PIP_BIN" >&2; exit 1; }
action "使用 pip 配置国内源（${PIP_INDEX_URL}）"
run_cmd "$PIP_BIN" config set global.index-url "$PIP_INDEX_URL"
show_cmd "${PIP_BIN} config get global.index-url"
configured_index="$("$PIP_BIN" config get global.index-url)"
printf 'pip 当前源：%s\n' "$configured_index"
[ "$configured_index" = "$PIP_INDEX_URL" ] || {
  echo "pip 源配置不符合预期：$configured_index" >&2
  exit 1
}

if [ "$skipped" = "1" ]; then
  step_skip
else
  step_ok
fi
