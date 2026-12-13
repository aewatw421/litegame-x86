# 轻游戏 LiteGame 1.0.8（x86-64）Docker 镜像

由 fnOS 应用包 `lite.game_1.0.8_x86.fpk` 提取载荷（`app/server/server` + `app/ui/`）封装而成，**未改动任何二进制**。

## 已发布到 GitHub 镜像托管（ghcr.io）

| 项 | 值 |
|---|---|
| 镜像 | `ghcr.io/aewatw421/litegame-x86` |
| 标签 | `1.0.8`、`latest` |
| 架构 | linux/amd64 |
| 大小 | 94.1 MB（3 层：alpine 3.3 MB + 应用 90.7 MB + 入口修补 <1 KB） |
| 可见性 | **public**（免登录可拉） |
| 源码 / 构建上下文 | https://github.com/aewatw421/litegame-x86 |
| 包页面 | https://github.com/users/aewatw421/packages/container/package/litegame-x86 |

```bash
docker pull ghcr.io/aewatw421/litegame-x86:1.0.8
docker run -d --name litegame -p 8666:8666 -v litegame-data:/data \
  -e ADMIN_USERNAME=admin -e ADMIN_PASSWORD='强口令' -e JWT_SECRET='32位随机串' \
  --restart unless-stopped ghcr.io/aewatw421/litegame-x86:1.0.8
```

匿名拉取已验证：`GET /token` 未带任何凭据即返回 token，`tags/list` 与 `manifests/1.0.8` 均 200，config 可匿名取回。

> 打包机没有 docker 守护进程，推送是直接走 Registry V2 协议完成的：`POST blobs/uploads/` 拿会话 → `PUT` 上传每个 blob（config + 两层 rootfs）→ `PUT manifests/1.0.8`。推送后回读 config 与 layer0 首 1 MB，sha256 与本地逐字节一致。

## 交付物

| 文件 | 大小 | 说明 |
|---|---|---|
| `litegame-x86-1.0.8.docker.tar` | 94 MB | `docker load` 直接可用的镜像包（含 alpine 3.20.10 基础层） |
| `litegame-x86/Dockerfile` | — | 等价的可复现构建脚本 |
| `litegame-x86/docker-compose.yml` | — | 一键起容器 |
| `litegame-x86/entrypoint.sh` | — | 容器入口（建目录 → exec 后端） |

镜像标签：`litegame/litegame-x86:1.0.8`、`litegame/litegame-x86:latest`
架构：`linux/amd64`　大小：解压后约 131 MB，打包后 94 MB

## 用法

```bash
docker load -i litegame-x86-1.0.8.docker.tar

docker run -d --name litegame \
  -p 8666:8666 \
  -v litegame-data:/data \
  -e ADMIN_USERNAME=admin \
  -e ADMIN_PASSWORD='换成你的强口令' \
  -e JWT_SECRET='换成 32 位以上随机串' \
  --restart unless-stopped \
  litegame/litegame-x86:1.0.8
```

打开 `http://<宿主机IP>:8666`。

或者用 compose：

```bash
cd litegame-x86 && docker compose up -d
```

## 容器布局

```
/app/server/server     Go 后端（ELF x86-64，14 MB，静态链接无 CGO）
/app/ui/               前端（103 MB：React + EmulatorJS 核心 WASM 74 MB + Ruffle Flash 28 MB）
/app/entrypoint.sh     入口脚本
/data/                 持久化卷（sqlite + jwt.secret + uploads/images/logs/games）
```

⚠️ **目录结构不能改**：程序用相对路径 `../ui` 取前端资源，所以 `server` 与 `ui` 必须同级，`WORKDIR` 必须是 `/app/server`。

## 环境变量

| 变量 | 默认 | 说明 |
|---|---|---|
| `PORT` | `8666` | 监听端口 |
| `DATA_DIR` | `/data` | 数据根目录（建卷挂这里） |
| `DB_PATH` | `/data/litegame.sqlite` | SQLite 路径 |
| `ADMIN_USERNAME` / `ADMIN_PASSWORD` | 无 | 首次启动建管理员；不设则用程序内置默认 `admin/admin123` |
| `JWT_SECRET` | 空 | 留空则首次启动生成随机串并写 `/data/jwt.secret` |
| `AUTH_COOKIE_NAME` | `litegame_token` | Cookie 名 |
| `ENABLE_COOP_COEP` | `1` | 模拟器需要 SharedArrayBuffer，保持开启 |
| `GIN_MODE` | `release` | Gin 运行模式 |
| `TZ` | `Asia/Shanghai` | 时区 |

## 与 fpk 原版的差异

| 项 | 原版（fnOS） | 本镜像 |
|---|---|---|
| 进程管理 | `cmd/main` bash 脚本 + nohup + `fuser -k` 杀端口 | systemd-free，PID 1 就是入口脚本；`exec` 后端接管信号 |
| 运行身份 | 由 `config/privilege` 决定（可 root） | **默认 root**（容器内），`/data` 属主自动修正为 1000 |
| 数据目录 | `${TRIM_DATA_SHARE_PATHS}/LiteGame` | `/data` 卷 |
| 配置注入 | `wizard_*` 环境变量 | 标准 `ENV`，同名变量兼容 |
| 端口 | `APP_PORT` | `PORT` |

## 已做的验证（构建机内实测）

在 x86-64 宿主上直接从镜像 rootfs 启动二进制，`DATA_DIR` 指向临时目录：

```
2026/12/13 05:01:38 Generated JWT secret at /tmp/lgdata/jwt.secret
2026/12/13 05:01:38 [Admin] Creating initial admin user: admin
2026/12/13 05:01:38 Database initialized successfully at /tmp/lgdata/litegame.sqlite
2026/12/13 05:01:38 Starting server on :18666

GET  /                                  -> 200  1263 B
GET  /assets/index-*.js                 -> 200  495,749 B
GET  /emulator/emulatorjs.html          -> 200  86,682 B
GET  /api/public/version                -> 200  {"version":"1.0.8"}
POST /api/auth/login  {admin,test1234}  -> 200  返回 JWT
```

docker-save 包结构校验：manifest 层数 = config.diff_ids 层数 = 2，两层 diff_id 与未压缩 tar 的 sha256 逐一对上。

## 已知事项

1. **默认口令**：程序内置 `admin/admin123`，且安装向导会重置管理员密码。容器方式请务必要设 `ADMIN_PASSWORD` 与 `JWT_SECRET`。
2. **登录无速率限制、CORS 反射任意 Origin**（逆向报告 §11），不要直接暴露到公网。
3. **`/data` 的属主**：镜像里已把 `/data` 建成 `1000:1000`，用**命名卷**时会继承该属主；如果用 **bind mount** 到宿主机目录，需自行 `chown 1000:1000`。
4. 本地 `/workspace/litegame/lite.game_1.0.8_x86.fpk` 只有 39.8 MB（原始包 91.98 MB，本地为截断副本），但 `app/server/server` 与 `app/ui/` 是从完整包中提取的，与逆向报告记录的 14,692,514 B 一致。

## 校验值

```
274daab9b27216ecd1614a82aa723b53faacf1268ade65c9c0496d6f7e619a57  litegame-x86-1.0.8.docker.tar
```

## 部署到 Kubernetes / kompose 平台（如 cloady.com）

镜像里 `/data` 是 VOLUME，平台给的 PVC 通常挂成 `root:root 0755`。**旧版镜像写死 `USER 1000`，会因为写不进 `/data` 直接退出**，表现为 pod 里 `Container started` 之后立刻 `Back-off restarting failed container` + `Readiness probe failed: connect: connection refused`。

当前镜像（`latest`，含 `entrypoint.sh` 第 3 层）已改成：

- 默认 **root** 启动（config 里不再有 `User`）；
- 入口脚本启动前先 `mkdir -p` 各子目录、`chown -R ${PUID:-1000}:${PGID:-1000} /data`；
- 写不进去时**立刻打印明确错误并退出**，而不是让 sqlite 抛 `unable to open database file: out of memory (14)`。

k8s/kompose 最小可用清单：

```yaml
containers:
  - name: litegame-x86
    image: ghcr.io/aewatw421/litegame-x86:latest
    ports: [{ containerPort: 8666 }]
    env:
      - { name: PORT, value: "8666" }
      - { name: DATA_DIR, value: /data }
      - { name: ADMIN_USERNAME, value: admin }
      - { name: ADMIN_PASSWORD, value: 换掉 }
    readinessProbe:
      httpGet: { path: /, port: 8666 }
      initialDelaySeconds: 5
      periodSeconds: 10
    volumeMounts: [{ name: data, mountPath: /data }]
volumes:
  - name: data
    persistentVolumeClaim: { claimName: data }
```

如果坚持用非 root（`USER 1000`）跑，必须加：

```yaml
securityContext:
  fsGroup: 1000
  runAsUser: 1000
```

换了镜像后平台可能命中本地缓存，记得让节点重新拉取（`imagePullPolicy: Always` 或删掉旧 pod）。
