#!/usr/bin/env bash
set -Eeuo pipefail

PYTHON_TARGET=""
PYTHON_BASE_BIN=""

ensure_pyenv_python() {
  local python_version="${1:?缺少 Python 版本}"
  local mirror="${PYTHON_BUILD_MIRROR_URL:-https://mirrors.tuna.tsinghua.edu.cn/python}"

  [ -x "$PYENV_ROOT/bin/pyenv" ] || { echo "未找到 pyenv：请先执行 make init-pyenv" >&2; return 1; }
  export PATH="$PYENV_ROOT/bin:$PATH"
  show_cmd "eval \"\$(pyenv init -)\""
  eval "$(pyenv init -)"

  find_latest() {
    pyenv versions --bare 2>/dev/null \
      | grep -E "^${python_version//./\\.}\.[0-9]+$" \
      | sort -V \
      | tail -1 || true
  }

  show_cmd "pyenv versions --bare"
  PYTHON_TARGET="$(find_latest)"
  if [ -n "$PYTHON_TARGET" ]; then
    printf '已检测到 Python：%s\n' "$PYTHON_TARGET"
  else
    action "使用 pyenv 安装 Python ${python_version}（下载源 ${mirror}）"
    show_cmd "PYTHON_BUILD_MIRROR_URL=${mirror} PYTHON_BUILD_MIRROR_URL_SKIP_CHECKSUM=1 pyenv install ${python_version}"
    PYTHON_BUILD_MIRROR_URL="$mirror" \
    PYTHON_BUILD_MIRROR_URL_SKIP_CHECKSUM=1 \
      pyenv install "$python_version"
    PYTHON_TARGET="$(find_latest)"
    [ -n "$PYTHON_TARGET" ] || { echo "Python 安装失败：未找到 ${python_version}.x" >&2; return 1; }
  fi

  PYTHON_BASE_BIN="$PYENV_ROOT/versions/$PYTHON_TARGET/bin/python"
  [ -x "$PYTHON_BASE_BIN" ] || { echo "未找到 Python 解释器：$PYTHON_BASE_BIN" >&2; return 1; }
  printf '使用 Python：%s（%s）\n' "$PYTHON_TARGET" "$("$PYTHON_BASE_BIN" -V 2>&1)"
}

ensure_venv() {
  local venv_dir="${1:?缺少虚拟环境目录}"
  local base_python="${2:?缺少 Python 解释器}"
  local pip_index="${3:-https://pypi.tuna.tsinghua.edu.cn/simple}"

  if [ ! -x "$venv_dir/bin/python" ]; then
    action "创建虚拟环境 ${venv_dir}（${PYTHON_TARGET:-$base_python}）"
    mkdir -p "$(dirname "$venv_dir")"
    show_cmd "$base_python -m venv ${venv_dir}"
    "$base_python" -m venv "$venv_dir"
  else
    printf '虚拟环境已存在：%s\n' "$venv_dir"
  fi

  show_cmd "${venv_dir}/bin/pip install --upgrade pip -i ${pip_index}"
  "$venv_dir/bin/pip" install --upgrade pip -i "$pip_index" >/dev/null
}
