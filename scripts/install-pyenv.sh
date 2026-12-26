#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

export PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
PYENV_VERSION="${PYENV_VERSION:-v2.9.1}"
PYENV_INSTALL_URL="https://github.com/pyenv/pyenv.git"
PYTHON_BUILD_MIRROR_URL="${PYTHON_BUILD_MIRROR_URL:-https://mirrors.tuna.tsinghua.edu.cn/python}"
APT_DEPS=(
  build-essential ca-certificates curl git
  libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev
  libncursesw5-dev xz-utils tk-dev libxml2-dev libxmlsec1-dev
  libffi-dev liblzma-dev libgdbm-dev uuid-dev
)

step_start "install-pyenv" "安装 Python 编译依赖与 git，克隆 pyenv ${PYENV_VERSION} 到 ${PYENV_ROOT}，配置国内下载源（${PYTHON_BUILD_MIRROR_URL}），并在 ~/.bashrc 写入加载配置"

if [ ! -d "$PYENV_ROOT/.git" ]; then
  export DEBIAN_FRONTEND=noninteractive
  action "使用 apt 更新软件包索引"
  run_cmd apt-get update -y

  action "使用 apt 安装 Python 编译依赖与 git"
  run_cmd apt-get install -y --no-install-recommends "${APT_DEPS[@]}"

  action "使用 git 克隆 pyenv ${PYENV_VERSION} 版本到 ${PYENV_ROOT}"
  show_cmd "git clone --depth 1 --branch ${PYENV_VERSION} ${PYENV_INSTALL_URL} ${PYENV_ROOT}"
  mkdir -p "$(dirname "$PYENV_ROOT")"
  git clone --depth 1 --branch "$PYENV_VERSION" "$PYENV_INSTALL_URL" "$PYENV_ROOT"
else
  printf '已检测到 pyenv 仓库：%s\n' "$PYENV_ROOT"
  current_tag="$(git -C "$PYENV_ROOT" describe --tags --exact-match 2>/dev/null || true)"
  if [ "$current_tag" = "$PYENV_VERSION" ]; then
    printf 'pyenv 已是目标版本：%s\n' "$PYENV_VERSION"
  else
    action "将 pyenv 切换到 ${PYENV_VERSION} 版本"
    show_cmd "git -C ${PYENV_ROOT} fetch --tags --depth 1 origin ${PYENV_VERSION}"
    git -C "$PYENV_ROOT" fetch --tags --depth 1 origin "$PYENV_VERSION" >/dev/null 2>&1 || true
    show_cmd "git -C ${PYENV_ROOT} checkout ${PYENV_VERSION}"
    git -C "$PYENV_ROOT" checkout "$PYENV_VERSION" >/dev/null 2>&1 || true
  fi
fi

[ -x "$PYENV_ROOT/bin/pyenv" ] || { echo "pyenv 安装失败：未找到 $PYENV_ROOT/bin/pyenv" >&2; exit 1; }

BASHRC="$HOME/.bashrc"
touch "$BASHRC"
if ! grep -q '>>> pyenv >>>' "$BASHRC"; then
  action "向 ${BASHRC} 写入 pyenv 加载配置"
  cat >> "$BASHRC" <<'EOF'

# >>> pyenv >>>
export PYENV_ROOT="$HOME/.pyenv"
[[ -d "$PYENV_ROOT/bin" ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"
# <<< pyenv <<<
EOF
else
  printf '已存在 pyenv 加载配置，跳过写入：%s\n' "$BASHRC"
fi

if ! grep -q '>>> pyenv mirror >>>' "$BASHRC"; then
  action "向 ${BASHRC} 写入 pyenv 国内下载源配置（${PYTHON_BUILD_MIRROR_URL}）"
  cat >> "$BASHRC" <<EOF

# >>> pyenv mirror >>>
export PYTHON_BUILD_MIRROR_URL="${PYTHON_BUILD_MIRROR_URL}"
export PYTHON_BUILD_MIRROR_URL_SKIP_CHECKSUM=1
# <<< pyenv mirror <<<
EOF
else
  printf '已存在 pyenv 国内下载源配置，跳过写入：%s\n' "$BASHRC"
fi

step_ok
