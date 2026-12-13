#!/bin/sh
set -e
: "${PORT:=8666}"
: "${DATA_DIR:=/data}"
: "${DB_PATH:=${DATA_DIR}/litegame.sqlite}"
: "${GIN_MODE:=release}"
export PORT DATA_DIR DB_PATH GIN_MODE
mkdir -p "$DATA_DIR"/uploads "$DATA_DIR"/images "$DATA_DIR"/logs "$DATA_DIR"/games
echo "[entrypoint] port=$PORT data_dir=$DATA_DIR db=$DB_PATH user=$(id -u):$(id -g)"
cd /app/server
exec ./server
