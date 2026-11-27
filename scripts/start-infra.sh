#!/usr/bin/env bash
# 启动本地开发依赖：MySQL 8（F 盘绿色版）+ Redis 7（WSL Ubuntu-24.04）
# 注意：WSL2 虚拟机在无进程时会自动休眠，导致 Redis 端口探测失败，这里用保活进程兜住。
set -u

MYSQL_HOME="F:/dev/mysql-8.0.28-winx64"
MYSQL_INI="$MYSQL_HOME/my.ini"
DB_NAME="imer_dispatch"
WSL_DISTRO="Ubuntu-24.04"

port_open() { (echo > /dev/tcp/127.0.0.1/$1) 2>/dev/null; }

echo "==> 1. 检查 MySQL 3306"
if port_open 3306; then
  echo "    MySQL 已在运行"
else
  echo "    启动 MySQL..."
  "$MYSQL_HOME/bin/mysqld.exe" --defaults-file="$MYSQL_INI" >/dev/null 2>&1 &
  for i in $(seq 1 20); do
    sleep 1
    if port_open 3306; then echo "    MySQL 启动成功"; break; fi
  done
fi

echo "==> 2. 确保数据库 $DB_NAME 存在"
"$MYSQL_HOME/bin/mysql.exe" -uroot -p123456 -e \
  "CREATE DATABASE IF NOT EXISTS $DB_NAME DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" 2>/dev/null \
  && echo "    数据库就绪" || echo "    数据库检查失败（检查 root 密码）"

echo "==> 3. WSL 保活 + Redis"
wsl -d "$WSL_DISTRO" -u root -- bash -lc \
  "pgrep -f 'sleep 100000' >/dev/null || (nohup sleep 100000 >/dev/null 2>&1 &)" >/dev/null 2>&1
wsl -d "$WSL_DISTRO" -u root -- bash -lc \
  "redis-cli ping >/dev/null 2>&1 || (service redis-server start >/dev/null 2>&1; sleep 1; redis-cli ping >/dev/null 2>&1)" >/dev/null 2>&1

for i in $(seq 1 10); do
  if port_open 6379; then echo "    Redis 就绪（127.0.0.1:6379）"; break; fi
  sleep 1
done
port_open 6379 || echo "    Redis 启动失败，请检查 WSL: wsl -d $WSL_DISTRO -u root -- service redis-server status"

echo "==> 完成。MySQL=3306 DB=$DB_NAME  Redis=6379"
