# 轻游戏 LiteGame 1.0.8 (x86-64) —— 单镜像封装
# 后端: Go 1.26 静态编译（无 CGO 依赖）  前端: React + EmulatorJS + Ruffle 静态资源
FROM alpine:3.20

# 运行期只需要时区与 CA（若将来接外部 HTTPS 服务）
RUN apk add --no-cache ca-certificates tzdata \
 && addgroup -g 1000 litegame \
 && adduser -D -u 1000 -G litegame -h /app -s /sbin/nologin litegame \
 && mkdir -p /data \
 && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
 && echo "Asia/Shanghai" > /etc/timezone

# 目录结构必须保持 server 与 ui 同级：程序用 ../ui 取前端资源
COPY --chown=1000:1000 server/server  /app/server/server
COPY --chown=1000:1000 ui            /app/ui
COPY --chown=1000:1000 entrypoint.sh /app/entrypoint.sh
RUN chmod 0755 /app/server/server /app/entrypoint.sh

ENV PORT=8666 \
    GIN_MODE=release \
    DATA_DIR=/data \
    DB_PATH=/data/litegame.sqlite \
    ENABLE_COOP_COEP=1 \
    AUTH_COOKIE_NAME=litegame_token \
    TZ=Asia/Shanghai

WORKDIR /app/server
VOLUME ["/data"]
EXPOSE 8666
# 默认以 root 启动：k8s PVC / NAS bind mount 常是 root 属主，非 root 会写不进去（sqlite 直接崩）
# 入口脚本会在 root 下自动 chown 数据目录；想跑非 root 就用 fsGroup: 1000 挂卷，再自己加 USER 1000:1000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8666/ || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]
