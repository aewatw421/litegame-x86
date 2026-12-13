#!/bin/sh
set -e
: "${PORT:=8666}"
: "${DATA_DIR:=/data}"
: "${DB_PATH:=${DATA_DIR}/litegame.sqlite}"
: "${GIN_MODE:=release}"
export PORT DATA_DIR DB_PATH GIN_MODE
umask 022

mkdir -p "$DATA_DIR" "$DATA_DIR/uploads" "$DATA_DIR/images" "$DATA_DIR/logs" "$DATA_DIR/games" 2>/dev/null || true

# 卷可能是 root 属主（k8s topolvm / NAS bind mount），以 root 启动时修正属主
if [ "$(id -u)" = "0" ]; then
  chown -R "${PUID:-1000}:${PGID:-1000}" "$DATA_DIR" 2>/dev/null || true
fi

# 前置检查：不可写就立刻报清楚，不要等 sqlite 抛 "out of memory"
if ! ( : > "$DATA_DIR/.wtest" ) 2>/dev/null; then
  echo "[entrypoint] FATAL: 数据目录不可写  DATA_DIR=$DATA_DIR  uid=$(id -u) gid=$(id -g)" >&2
  ls -ld "$DATA_DIR" >&2 || true
  echo "[entrypoint] k8s/ compose 解决办法：securityContext.fsGroup: ${PUID:-1000}，或让容器以 root 运行（本镜像默认 root）。" >&2
  exit 1
fi
rm -f "$DATA_DIR/.wtest"

echo "[entrypoint] uid=$(id -u) gid=$(id -g) port=$PORT data=$DATA_DIR db=$DB_PATH"
cd /app/server
exec ./server
