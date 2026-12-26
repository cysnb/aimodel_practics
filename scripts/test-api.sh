#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/common.sh
source "$SCRIPT_DIR/common.sh"

ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

IMG="${IMG:-}"
N="${N:-8}"
URL="${URL:-http://127.0.0.1:8001}"
API_KEY="${API_KEY:-}"
THRESHOLD="${THRESHOLD:-}"

step_start "test-api" "并发上传 ${N} 次图片到 ${URL}/predict 验证服务并发能力"

if [ -z "$IMG" ]; then
  IMG="$(find data/skewers/images/val data/skewers/raw -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) 2>/dev/null | sort | head -1 || true)"
fi
[ -n "$IMG" ] && [ -f "$IMG" ] || { echo "错误：未找到测试图片，请通过 IMG=/path/to.jpg 指定" >&2; exit 1; }
printf '测试图片：%s\n并发数：%s\n接口：%s/predict\n' "$IMG" "$N" "$URL"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

predict_url="${URL}/predict"
if [ -n "$THRESHOLD" ]; then
  predict_url="${predict_url}?threshold=${THRESHOLD}"
fi
seq 1 "$N" | xargs -P "$N" -I{} bash -c '
  idx="$1"
  img="$2"
  tmp="$3"
  url="$4"
  api_key="$5"
  args=(-sS --max-time 60 -o "${tmp}/${idx}.json" -w "%{http_code}" -F "file=@${img}" "${url}")
  if [ -n "$api_key" ]; then
    args+=(-H "X-API-Key: ${api_key}")
  fi
  code="$(curl "${args[@]}" || echo "000")"
  printf "%s" "$code" > "${tmp}/${idx}.status"
' _ {} "$IMG" "$tmp_dir" "$predict_url" "$API_KEY"

ok_count=0
fail_count=0
printf '各请求 HTTP 状态：'
for i in $(seq 1 "$N"); do
  code="$(cat "${tmp_dir}/${i}.status" 2>/dev/null || echo "000")"
  printf '%s ' "$code"
  if [ "$code" = "200" ]; then
    ok_count=$((ok_count + 1))
  else
    fail_count=$((fail_count + 1))
  fi
done
printf '\n成功：%s，失败：%s\n' "$ok_count" "$fail_count"

printf '首个响应示例：\n'
cat "${tmp_dir}/1.json" 2>/dev/null | head -c 1200 || true
printf '\n'

if [ "$fail_count" -ne 0 ]; then
  echo "并发测试失败：存在非 200 响应" >&2
  exit 1
fi

step_ok
