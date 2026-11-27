# 部署说明（Docker Compose + Nginx）

四个容器组成一套完整环境，对外只暴露 Nginx 的 80 端口：

```
浏览器 ──▶ nginx:80 ──┬─ /           管理后台静态资源（admin/dist）
                      ├─ /api/       反代 backend:8080
                      ├─ /files/     上传的照片、签名（只读挂载）
                      └─ /download/  师傅端 APK（release/ 目录）
                           │
                     backend:8080 ──┬─ mysql:3306（首次启动自动建表 + 种子数据）
                                     └─ redis:6379
```

## 一、前置条件

| 项 | 要求 |
|---|---|
| Docker | 20.10+，需启用 Docker Desktop / dockerd |
| 内存 | 建议 ≥ 4 GB（MySQL + JVM + Nginx） |
| 磁盘 | 镜像与数据卷约 1.5 GB |
| 端口 | 80（可用 `HTTP_PORT` 改） |

## 二、首次部署

```bash
cd deploy
cp .env.example .env          # 改掉两个口令，JWT_SECRET 至少 32 字符
# 生成随机密钥：openssl rand -base64 48

# 1) 先构建管理后台（Nginx 直接挂载这个目录）
cd ../admin && pnpm install && pnpm build && cd ../deploy

# 2) 起全栈（首次会编译后端镜像，耗时几分钟）
docker compose up -d --build

# 3) 看状态，等 backend 变 healthy
docker compose ps
docker compose logs -f backend
```

访问 `http://localhost/`，用 `admin / Admin@123` 登录。上线后请立即在「权限管理 → 账号」里改掉默认密码。

## 三、环境变量（deploy/.env）

| 变量 | 必填 | 说明 |
|---|---|---|
| `MYSQL_ROOT_PASSWORD` | 是 | MySQL root 口令，后端共用；缺失时 compose 直接报错退出 |
| `JWT_SECRET` | 是 | JWT 签名密钥，≥32 字符；换掉会让所有已登录端失效 |
| `HTTP_PORT` | 否 | Nginx 映射端口，默认 80 |
| `JAVA_OPTS` | 否 | 后端 JVM 参数，默认 `-XX:MaxRAMPercentage=75` |

`.env` 已在 `.gitignore` 中忽略，`backend/src/main/resources/application.yml` 里只有开发默认值。

## 四、目录与数据卷

| 挂载 | 容器内 | 用途 |
|---|---|---|
| `../backend/src/main/resources/db/schema.sql` | `/docker-entrypoint-initdb.d/01-schema.sql` | 建库建表（25 张表） |
| `../backend/src/main/resources/db/data.sql` | `/docker-entrypoint-initdb.d/02-data.sql` | 种子数据（账号/师傅/配件/10 条工单） |
| `../admin/dist` | `/usr/share/nginx/html` | 管理后台静态文件 |
| `../release` | `/data/release` | APK 下载目录 |
| `./seed-uploads` | `/seed`（`upload-seed` 一次性容器只读） | 示例留证照片，首次启动灌入上传卷 |
| `mysql-data` 卷 | `/var/lib/mysql` | 数据库文件 |
| `redis-data` 卷 | `/data` | Redis AOF |
| `upload-data` 卷 | `/app/data/uploads`（后端写）<br>`/data/uploads`（Nginx 只读） | 留证照片与签名 |

> **初始化脚本只挂 01/02 两个文件**。`db/` 下的 `2026xxxx_*.sql` 是存量库升级脚本，挂进 initdb 会因执行顺序（按文件名排序）在建表前跑而失败。

## 五、常用运维命令

```bash
docker compose ps                     # 状态
docker compose logs -f --tail=200 backend
docker compose restart backend        # 改完 .env 后重启
docker compose up -d --build backend  # 后端代码更新后重建
docker compose down                   # 停止（保留数据卷）
docker compose down -v                # 停止并清空数据（重新初始化）
bash ../scripts/smoke-test.sh http://127.0.0.1   # 15 项部署自检
bash ../scripts/reset-demo.sh         # 复位演示数据（会清卷，仅演示环境用）
```

数据库备份：

```bash
docker compose exec mysql sh -c 'mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" --single-transaction imer_dispatch' > backup-$(date +%F).sql
```

上传文件备份：`docker run --rm -v deploy_upload-data:/data -v "$PWD":/backup alpine tar czf /backup/uploads.tgz -C /data .`

## 六、发布师傅端 APK

```bash
cd app
flutter build apk --release --split-per-abi   # 需先配好 android/key.properties
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk ../release/
```

下载地址 `http://<host>/download/app-arm64-v8a-release.apk`。

## 七、上线检查清单

- [ ] `.env` 已改掉 `MYSQL_ROOT_PASSWORD`、`JWT_SECRET`
- [ ] `docker compose ps` 中 mysql / redis 为 healthy，backend 已监听
- [ ] `http://<host>/` 能打开登录页，登录后刷新 `/#/orders` 仍停在该页（后台用 hash 路由）
- [ ] 登录后看板有数据（说明种子数据与接口都通）
- [ ] 上传一张留证照片，`http://<host>/files/<路径>` 能直接访问
- [ ] `http://<host>/download/` 能列出 APK
- [ ] 管理后台已改掉 `admin` 默认密码（登录后点右上角「账号 → 修改密码」，改完会自动跳登录页）

## 八、常见问题

| 现象 | 原因与处理 |
|---|---|
| `compose` 报 `MYSQL_ROOT_PASSWORD` 未设置 | 忘了 `cp .env.example .env`，或 `.env` 不在 `deploy/` 下 |
| backend 启动即退出，日志报 `Access denied` | `.env` 改过密码但 `mysql-data` 卷是旧密码初始化的；开发环境可 `down -v` 重建 |
| backend 报 `Communications link failure` | MySQL 还没 healthy；`depends_on` 已加健康检查，仍失败看 `docker compose logs mysql` |
| 页面 404 / 白屏 | 没执行 `pnpm build`，`admin/dist` 为空；或 Nginx 挂载路径不对 |
| 刷新页面后菜单丢到首页 | 后台用 hash 路由，地址应是 `/#/orders`；若被反代改写了 `#` 之后的片段，检查是否有中间层强转路径 |
| 图片 404 | 后端 `UPLOAD_DIR` 与 Nginx `/data/uploads` 不是同一个卷 |
| 80 端口被占用 | `.env` 里 `HTTP_PORT=8088`，改后访问 `http://localhost:8088` |
| 后端镜像构建卡在下载依赖 | 容器内已配阿里云 Maven 镜像（`deploy/maven-settings.xml`）；公司网络需放行 `maven.aliyun.com` |

## 九、生产环境补充

- **HTTPS**：在宿主机或外层网关做 TLS 终止，`nginx.conf` 保持 HTTP 80；若直接在容器内配证书，把 443 端口与证书目录加进 compose 的 nginx 服务。
- **反向代理头**：Nginx 已透传 `X-Forwarded-For/Proto`，后端取真实 IP 时按此解析。
- **日志**：四个服务均限制 `json-file` 大小（10~20 MB × 3），避免容器日志撑满磁盘。
- **时区**：容器统一 `Asia/Shanghai`，MySQL `--default-time-zone=+08:00`，与后端 Jackson 一致。
