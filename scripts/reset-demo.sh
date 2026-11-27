#!/usr/bin/env bash
# 复位演示数据：清空数据卷后重新初始化，回到「10 条工单 / 20 名师傅 / 示例留证照片」的初始状态。
#
# 用途：录屏前、演示翻车后、交付前验收，都从这里回到同一个起点。
# 注意：会删除 mysql-data / redis-data / upload-data 三个卷，只适用于演示环境。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_DIR="$(cd "$SCRIPT_DIR/../deploy" && pwd)"
BASE_URL="${BASE_URL:-http://127.0.0.1}"
TIMEOUT="${TIMEOUT:-180}"

cd "$DEPLOY_DIR"

if [ ! -f .env ]; then
  echo "[!] 缺少 deploy/.env，先执行：cp .env.example .env 并填写口令"
  exit 1
fi

echo "[1/4] 停止并清空数据卷（mysql-data / redis-data / upload-data）"
docker compose down -v

echo "[2/4] 重新拉起全栈（MySQL 首次初始化 25 张表 + 种子数据）"
docker compose up -d

echo "[3/4] 等待 backend 变 healthy（最多 ${TIMEOUT}s）"
elapsed=0
while [ "$elapsed" -lt "$TIMEOUT" ]; do
  status="$(docker inspect -f '{{.State.Health.Status}}' dispatch-backend 2>/dev/null || echo starting)"
  if [ "$status" = "healthy" ]; then
    echo "      backend healthy（${elapsed}s）"
    break
  fi
  sleep 3
  elapsed=$((elapsed + 3))
done
if [ "$elapsed" -ge "$TIMEOUT" ]; then
  echo "[!] backend 在 ${TIMEOUT}s 内未变 healthy，查看：docker compose logs --tail=80 backend"
  exit 1
fi

echo "[4/4] 冒烟自检"
if [ -x "$SCRIPT_DIR/smoke-test.sh" ]; then
  bash "$SCRIPT_DIR/smoke-test.sh" "$BASE_URL" admin 'Admin@123'
else
  curl -sS -o /dev/null -w "首页 %{http_code}\n" "$BASE_URL/"
fi

echo
echo "演示数据已复位：$BASE_URL/  （admin / Admin@123）"
