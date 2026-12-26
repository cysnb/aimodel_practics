#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

VENV_DIR="${VENV_DIR:-$HOME/.venvs/yolo}"

step_start "dataset" "使用 ${VENV_DIR} 中的 Python 运行数据集工具：$*"

[ -x "$VENV_DIR/bin/python" ] || { echo "未找到虚拟环境：请先执行 make setup-yolo" >&2; exit 1; }

action "执行 dataset.py $*"
show_cmd "${VENV_DIR}/bin/python scripts/dataset.py $*"
"$VENV_DIR/bin/python" "$SCRIPT_DIR/dataset.py" "$@"

step_ok
