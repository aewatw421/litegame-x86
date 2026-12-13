#!/bin/sh
# LiteGame 容器入口 v3
#  - 端口固定 8666（忽略平台注入的 PORT，防探针打错端口）
#  - 数据目录不可写时回退 /tmp，保证容器能起来
#  - 启动自检 + 诊断信息全打进 stdout（pod logs 里一眼看到死因）
#  - 前台 exec 服务：信号、退出码直通，k8s 能看到真实 Exit Code
set -u
umask 022

if [ -n "${PORT:-}" ] && [ "${PORT}" != "8666" ]; then
  echo "[entrypoint] 忽略环境里的 PORT=$PORT，仍用 8666（要改请设 APP_PORT）"
fi
PORT="${APP_PORT:-8666}"
GIN_MODE="${GIN_MODE:-release}"
export PORT GIN_MODE
# 自检不走代理
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY all_proxy ALL_PROXY 2>/dev/null || true

DATA_DIR="${DATA_DIR:-/data}"
DB_PATH="${DB_PATH:-$DATA_DIR/litegame.sqlite}"

mkdata() { mkdir -p "$1" "$1/uploads" "$1/images" "$1/logs" "$1/games" 2>/dev/null || true; }
writable() { ( : > "$1/.wtest" ) 2>/dev/null && rm -f "$1/.wtest" 2>/dev/null; }

[ "$(id -u)" = "0" ] && mkdata "$DATA_DIR" && chown -R "${PUID:-1000}:${PGID:-1000}" "$DATA_DIR" 2>/dev/null || true
mkdata "$DATA_DIR"

if ! writable "$DATA_DIR"; then
  echo "[entrypoint] WARN: $DATA_DIR 不可写 → 回退 /tmp/litegame-data（数据不持久）"
  ls -ld "$DATA_DIR" 2>&1 | sed 's/^/[entrypoint]   /'
  DATA_DIR=/tmp/litegame-data
  DB_PATH="$DATA_DIR/litegame.sqlite"
  mkdata "$DATA_DIR"
fi
export DATA_DIR DB_PATH

MLIM=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || cat /sys/fs/cgroup/memory/memory.limit_in_bytes 2>/dev/null || echo unknown)
echo "[entrypoint] uid=$(id -u) gid=$(id -g) PORT=$PORT DATA_DIR=$DATA_DIR DB=$DB_PATH mem_limit=$MLIM"
ls -ld "$DATA_DIR" 2>&1 | sed 's/^/[entrypoint]   /'
df -h "$DATA_DIR" 2>/dev/null | tail -1 | sed 's/^/[entrypoint]   /'
grep -E 'MemTotal|MemAvailable' /proc/meminfo 2>/dev/null | sed 's/^/[entrypoint]   /'

cd /app/server || { echo "[entrypoint] FATAL: /app/server 不存在"; exit 1; }
[ -x ./server ] || { echo "[entrypoint] FATAL: /app/server/server 不存在或不可执行"; ls -l | sed 's/^/[entrypoint]   /'; exit 1; }

(
  i=0
  while [ "$i" -lt 20 ]; do
    sleep 0.5
    if wget -q -T 1 -O /dev/null "http://127.0.0.1:$PORT/" 2>/dev/null; then
      echo "[entrypoint] 自检 OK：0.0.0.0:$PORT 已响应"; exit 0
    fi
    i=$((i+1))
  done
  echo "[entrypoint] 自检 FAIL：10s 内 $PORT 未响应"
) &

exec ./server
