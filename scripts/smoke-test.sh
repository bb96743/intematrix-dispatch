#!/usr/bin/env bash
# 部署冒烟：对任意一套已部署环境按验收顺序跑一遍（默认 http://127.0.0.1）
#   用法：bash scripts/smoke-test.sh [BASE_URL] [ADMIN_USER] [ADMIN_PASS]
#   示例：bash scripts/smoke-test.sh http://127.0.0.1 admin Admin@123
set -uo pipefail

BASE="${1:-http://127.0.0.1}"
USER_NAME="${2:-admin}"
USER_PASS="${3:-Admin@123}"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf '  \033[32m✓\033[0m %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf '  \033[31m✗\033[0m %s —— %s\n' "$1" "$2"; }

# check <描述> <期望> <实际>
check() {
  if [ "$2" = "$3" ]; then pass "$1（$3）"; else fail "$1" "期望 $2，实际 $3"; fi
}

code() { curl -sS -o /dev/null -m 15 -w '%{http_code}' "$@"; }
header() {
  local name="$1"
  shift
  curl -sS -o /dev/null -m 15 -D - "$@" | tr -d '\r' | grep -i "^$name:" | head -1 | cut -d' ' -f2-
}

echo "== 部署冒烟：$BASE =="

echo "[1/6] 静态资源与 SPA"
check "首页 200" 200 "$(code "$BASE/")"
check "index.html 200" 200 "$(code "$BASE/index.html")"
ASSET=$(curl -sS -m 15 "$BASE/index.html" | grep -o '/assets/[^"]*\.js' | head -1)
if [ -n "$ASSET" ]; then
  check "首个 chunk 200" 200 "$(code "$BASE$ASSET")"
  check "chunk 长缓存" "max-age=31536000" "$(header cache-control "$BASE$ASSET")"
  check "chunk gzip" "gzip" "$(header content-encoding -H 'Accept-Encoding: gzip' "$BASE$ASSET")"
else
  fail "首页引用 chunk" "index.html 中未找到 /assets/*.js"
fi
check "X-Content-Type-Options" "nosniff" "$(header x-content-type-options "$BASE/")"

echo "[2/6] 登录与鉴权"
LOGIN=$(curl -sS -m 15 -X POST "$BASE/api/auth/admin/login" \
  -H 'Content-Type: application/json' \
  -d "{\"username\":\"$USER_NAME\",\"password\":\"$USER_PASS\"}")
TOKEN=$(printf '%s' "$LOGIN" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
if [ -n "$TOKEN" ]; then pass "登录拿到 token"; else fail "登录" "$(printf '%s' "$LOGIN" | head -c 160)"; fi
check "未带 token 应 2001" "2001" \
  "$(curl -sS -m 15 "$BASE/api/admin/stats/overview" | sed -n 's/.*"code":\([0-9]*\).*/\1/p')"

echo "[3/6] 业务接口"
if [ -n "$TOKEN" ]; then
  AUTH="Authorization: Bearer $TOKEN"
  check "统计总览 code=0" "0" \
    "$(curl -sS -m 15 -H "$AUTH" "$BASE/api/admin/stats/overview" | sed -n 's/.*"code":\([0-9]*\).*/\1/p')"
  check "工单分页 code=0" "0" \
    "$(curl -sS -m 15 -H "$AUTH" "$BASE/api/admin/orders?page=1&size=1" | sed -n 's/.*"code":\([0-9]*\).*/\1/p')"
  check "师傅列表 code=0" "0" \
    "$(curl -sS -m 15 -H "$AUTH" "$BASE/api/admin/technicians?page=1&size=1" | sed -n 's/.*"code":\([0-9]*\).*/\1/p')"
fi

echo "[4/6] 留证文件"
IMG=""
if [ -n "$TOKEN" ]; then
  ORDER_IDS=$(curl -sS -m 15 -H "Authorization: Bearer $TOKEN" "$BASE/api/admin/orders?page=1&size=20" \
    | grep -o '"id":"[0-9]*"' | sed 's/.*:"//;s/"//' | head -20)
  for oid in $ORDER_IDS; do
    IMG=$(curl -sS -m 15 -H "Authorization: Bearer $TOKEN" "$BASE/api/admin/orders/$oid/evidence" \
      | grep -o '"url":"[^"]*"' | sed 's/"url":"//;s/"$//' | grep '/files/' | head -1)
    [ -n "$IMG" ] && break
  done
fi
if [ -n "$IMG" ]; then
  check "留证图片 200" 200 "$(code "$BASE$IMG")"
  check "留证图片 7 天缓存" "max-age=604800" "$(header cache-control "$BASE$IMG")"
  check "不存在文件 404" 404 "$(code "$BASE/files/__not_exist__.png")"
else
  echo "  · 当前库内暂无留证图片，跳过（非失败）"
  check "不存在文件 404" 404 "$(code "$BASE/files/__not_exist__.png")"
fi

echo "[5/6] APK 下载"
check "下载目录 200" 200 "$(code "$BASE/download/")"

echo "[6/6] 结果"
echo "  通过 $PASS 项，失败 $FAIL 项"
[ "$FAIL" -eq 0 ] || exit 1
