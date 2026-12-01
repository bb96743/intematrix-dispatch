# 上门维修派工系统（Dispatch System）

净水器 / 家电上门安装维修的派工与过程留证系统，覆盖"派单 → 接单 → 到场打卡 → 拍照留证 → 客户签字 → 收费 → 提成结算 → 回访投诉"全链路。

## 演示（打开即看）

**5 分钟完整操作录屏** · 1920×1080 · 303 秒 · 28 MB。点击封面可跳转到仓库内的视频页在线播放（也可直接下载）：

[![点击封面播放完整演示](assets/demo/cover.png)](assets/demo/demo.mp4)

**动态预览**（GIF，打开即可看到派工推荐的五维打分与一键派单；完整版请点上方封面）：

![派工推荐动态演示](assets/demo/demo-preview.gif)

<details>
<summary>浏览器内联播放器（若上方视频不可播放，请展开）</summary>

<video src="https://raw.githubusercontent.com/bb96743/intematrix-dispatch/main/assets/demo/demo.mp4" poster="https://raw.githubusercontent.com/bb96743/intematrix-dispatch/main/assets/demo/cover.png" controls preload="metadata" width="720">你的浏览器不支持内联播放，请点击上方封面或「在线播放」链接。</video>

[▶ 在线播放](assets/demo/demo.mp4) ｜ [下载 MP4](https://raw.githubusercontent.com/bb96743/intematrix-dispatch/main/assets/demo/demo.mp4)

</details>

**视频章节**：开场 → 后台登录/工单池 → 派工推荐与改派留痕 → App 接单出发 → 到场打卡（异常拦截 → 后台放行 → 开始服务）→ 水印照片与客户签名 → 配件与收费 → 后台审核完工 → 结算生成/导出/申诉 → 回访与投诉 → 统计看板。分镜与口播稿见 `docs/14-演示与录屏脚本.md`。

### 后台截图

| 统计看板 | 派工台 · 推荐 Top3 |
|:---:|:---:|
| ![统计看板](assets/demo/01-dashboard.png) | ![派工台推荐 Top3](assets/demo/02-dispatch-top3.png) |

| 打卡与留证审核 | 结算管理 |
|:---:|:---:|
| ![打卡与留证审核](assets/demo/03-checkin-evidence.png) | ![结算管理](assets/demo/04-settlement.png) |

### 师傅端截图

| 工单列表 | 完工时间轴 |
|:---:|:---:|
| ![工单列表](assets/demo/05-app-orders.png) | ![完工时间轴](assets/demo/06-app-timeline.png) |

手写签名留证（二次贝塞尔平滑后导出透明 PNG，连同客户姓名 / IP / UA / 设备号落库）：

![手写签名留证](assets/demo/07-app-signature.png)

---

- 服务端：Java 17 + Spring Boot 3.3 + MyBatis-Plus + MySQL 8 + Redis 7（`backend/`）
- 管理后台：React 18 + TypeScript + Vite + Ant Design 5（`admin/`）
- 师傅端：Flutter 3（Android，`app/`）
- 部署：Nginx + Docker Compose（`deploy/`）
- 文档：`docs/01-任务分析与开发计划.md`、`02-数据模型设计.md`、`03-接口清单.md`、`04-环境准备报告.md`、`05-变更说明-App端留证采集.md`、`06-评审问答预演-App留证.md`、`07-M4结算方案.md`（含 §10 前端交付与联调记录）、`08-M4回访投诉实现说明.md`、`09-M5统计看板实现说明.md`、`10-M5师傅管理实现说明.md`、`11-M5权限管理实现说明.md`、`12-M6-App打包与发布说明.md`、`13-M7部署与联调说明.md`、`14-演示与录屏脚本.md`

## 一、本机开发环境（已验证）

| 组件 | 版本 | 路径 / 地址 |
|---|---|---|
| JDK | Temurin 17.0.21.1 | `F:/dev/jdk-17.0.21.1+2` |
| Maven | 3.9.9（本地库 `F:/dev/maven-repo`，阿里云镜像） | `F:/dev/apache-maven-3.9.9` |
| Node / pnpm | 22.22.2 / 12.21.0 | 全局 |
| MySQL | 8.0.28（端口 3306，库 `imer_dispatch`） | `F:/dev/mysql-8.0.28-winx64` |
| Redis | 7.0.15（WSL Ubuntu-24.04，端口 6379） | `wsl -d Ubuntu-24.04` |
| Flutter | 3.50.1 / Dart 3.14.0 | `F:/dev/flutter` |
| Android SDK | platform-tools + android-36 + build-tools 36.0.0 | `F:/dev/android-sdk` |

### 一键准备

```bash
# 1) 启动 MySQL 与 Redis，并确保数据库存在
bash scripts/start-infra.sh

# 2) 注入工具链（新开终端都要执行一次）
source scripts/dev-env.sh      # Git Bash
# 或 cmd: scripts\dev-env.bat
```

## 二、本地运行

### 服务端

```bash
source scripts/dev-env.sh
cd backend
mvn spring-boot:run
# 默认 http://localhost:8080 ，数据库/Redis 连接见 src/main/resources/application.yml
# 敏感项用环境变量覆盖：MYSQL_PASSWORD / REDIS_HOST / JWT_SECRET / UPLOAD_DIR
```

### 管理后台

```bash
cd admin
pnpm install
pnpm dev        # http://localhost:5173 ，/api 代理到 8080
pnpm build      # 产物 dist/，交给 Nginx
```

**页面（13 个菜单页 + 登录页，无占位菜单）**

| 菜单 | 能力 |
|---|---|
| 工单池 | 多条件筛选、详情抽屉（留证照片 / 签名 / 收费 / 打卡 / 流转时间轴） |
| 派工台 | 待派 / 待接 / 已派三档队列、推荐 Top3 分项打分、一键派单、改派必填原因 |
| 师傅管理 | 师傅档案（区域 / 技能 / 在岗 / 结算方式 / 在手单量）；新增时同步创建师傅端账号，工号留空自动生成；在岗开关即时影响派工；可重置登录密码、停用账号 |
| 打卡与留证 | 异常打卡审核（通过 / 驳回必填意见），通过后才能「开始服务」 |
| 配件管理 | 台账与低库存预警、领用 / 核销 / 退库三单审核、库存流水、期初与流水对账 |
| 结算管理 | 按月试算（按规则预演，不下账）、生成、明细抽屉、申诉处理、单条调整、确认锁定、导出 Excel |
| 提成规则 | 规则列表与生效状态；新增规则（范围 / 按单或按项目 / 比例或固定额 / 生效期 / 优先级）；只增不改，仅支持启停 |
| 回访管理 | 完工自动生成 T+1 任务、定时补建；到期筛选、评分与回访记录录入、低分提示、转投诉；提交后工单变「已回访」 |
| 投诉管理 | 人工登记 / 回访转入；投诉详情与追加式处理记录；逐级受理、解决、关闭，可跳转完整工单留证 |
| 统计看板 | 今日新增 / 待派 / 进行中 / 今日完成 / 异常打卡 / 本月已收款六项概览；近 7/14/30 天新建与完成趋势；师傅排行（完成单量、准时率、评分、营收，可切月份）；收入结构（上门费 / 材料费占比 + 城市分布） |
| 账号管理 | 后台账号分页与角色筛选；新增时同事务建账号并绑角色；启停开关、重置密码；当前登录账号受保护（不能停用自己） |
| 角色权限 | 角色列表（账号数 / 权限数）与权限树勾选；菜单与按钮独立授权；超管只读；改权限即时清缓存生效；内置角色不可删 |
| 系统配置 | 打卡阈值、派工权重、回访延迟、结算口径等 13 项参数就地修改，改完即时生效，无需重启 |

> 顶部「账号」菜单可自助修改密码（校验原密码 + 8-32 位含字母数字），改完当前登录立即失效并跳登录页。

### 师傅端

```bash
source scripts/dev-env.sh
cd app
flutter pub get
flutter run                       # 真机/模拟器调试
flutter build apk --release       # 通用包（签名配置见 app/android/key.properties.example）
flutter build apk --release --split-per-abi   # 分架构包，arm64 约 18.8MB
flutter test                      # 25 个用例：登录、工单流转、打卡、照片水印/签名/收费留证、领料、核销、单据详情、收入与申诉、导航拨号、我的、修改密码
```

**登录与服务地址**

- 演示账号 `T002 / Tech@123`（`T001`~`T020` 任一工号均可）。
- 登录页「服务器设置」里填 PC 端服务地址：docker 部署只有 nginx 的 **80 端口**对外，所以模拟器填 `http://10.0.2.2`、真机填 `http://<电脑局域网IP>`（如 `http://192.168.1.8`），不要带 `:8080`；只有「直接跑 jar」的开发模式才需要在地址里补 `:8080`。打 APK 时可用 `--dart-define=API_BASE=http://192.168.1.8` 把地址预置进去。
- 已开启 `usesCleartextTraffic`，内网 HTTP 直连可用。
- 服务地址与登录 token 存在设备本地（原生 SharedPreferences），杀进程重开**无需重新登录**，换账号也不用重输 IP；退出登录会清 token，密码从不落盘。
- 正式包不预填演示账号，只有 debug 包预填 `T002 / Tech@123`。

**打包与签名**

- keystore 放在 `app/android/keystore/dispatch-release.jks`，密码等四项写在 `app/android/key.properties`（已 gitignore，仓库只有 `.example`）；CI 可用 `DISPATCH_STORE_PASSWORD` / `DISPATCH_KEY_PASSWORD` 覆盖。
- 缺密钥时 release 构建会直接中断，不会悄悄产出 debug 签名的包。
- 校验：`apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk`，证书 `CN=InteMatrix Dispatch`，SHA-256 `754eae…03f5`。
- 细节见 `docs/12-M6-App打包与发布说明.md`。

**页面结构（M4 + M5 已交付）**

| Tab | 能力 |
|---|---|
| 工单 | 待接单 / 进行中 / 已完成三档队列，卡片直接给主操作（接单、出发、到场打卡、去完工）；详情页含五段步骤条、客户与地址（一键拨号 / 一键导航，失败自动复制地址）、费用、完工留证（照片墙 / 客户签名 / 收费登记三个入口与缺口清单）、流转时间轴；接单 / 拒单（必填原因）/ 出发（二次确认）/ 开始服务（服务端强校验打卡） |
| 领料 | 领用 / 核销 / 退库三档切换；按名称编码搜索、分类筛选；购物车数量受「仓库库存」或「本人已领未核销」约束；提交前核对明细、核销挂单、填备注 |
| 我的单据 | 按状态筛选、下拉刷新、单据详情（明细、合计、审核人、驳回原因） |
| 收入 | 按月切换结算单；应发提成 / 状态徽标 / 工单数与待处理申诉；逐单明细（基数 × 费率、调整留痕）；未确认的单可对有异议的明细提申诉 |
| 我的 | 工号/评分/在手工单、收入入口、服务地址与版本号、退出登录（服务端 token 立即拉黑，本地缓存一并清理） |

**到场打卡**

- 定位不引第三方插件：`MainActivity` 用系统 `LocationManager`（GPS + 网络双 provider）取一次实时定位，经 MethodChannel 返回经纬度、精度、是否模拟定位。
- 权限被拒、定位关闭、15 秒超时都会自动展开「手动录入」，手动坐标以 `deviceId=manual` 上报，客服后台可据此核验。
- 偏差、精度、模拟定位三重判定全部在服务端做，异常打卡需客服审核通过才能「开始服务」。

**完工留证（照片 / 签名 / 收费）**

- 照片：调系统相机拍原图（`FileProvider` 输出 `content://`，不引 camera 插件），回到 Dart 侧用 `dart:ui` 把「工单号 + 拍摄时间 + 坐标 + 地址」烧进画面左下角，拍完先预览再上传，避免废片入库；安装前 / 安装后 / 现场分栏，可看大图、可删。
- 签名：全屏手写板，笔迹走二次贝塞尔平滑后导出透明 PNG，连同客户姓名、IP、UA、设备号一起落库；重新签署覆盖原签名并在时间轴留痕。
- 收费：上门费 + 材料费分列；材料费按配件核销自动累计，领过料的工单不允许手改（否则与库存账对不上）；现金必须填收款人，扫码走后端收款网关，两种方式都以 `PAID` 为完成标志。
- 三项齐全后 `evidence.completable=true` 才能提交完工；点「提交完工」若被拦，弹窗按缺失项直接跳到对应采集页。

## 三、部署

```bash
# 1) 先构建管理后台静态产物（Nginx 直接挂载该目录）
cd admin && pnpm install && pnpm build && cd ..

# 2) 配置密钥并起全栈
cd deploy
cp .env.example .env             # 填 MYSQL_ROOT_PASSWORD、JWT_SECRET（≥32 字符）
docker compose up -d --build
# 访问 http://<服务器IP>/  后台默认账号 admin / Admin@123（首次登录请改密）
```

> 部署细节（HTTPS、数据卷、备份、APK 下载入口、常见故障）见 `deploy/README.md`；
> M7 阶段的部署改造、同构联调过程与验证清单见 `docs/13-M7部署与联调说明.md`；
> 演示前想回到干净状态用 `bash scripts/reset-demo.sh`（清空数据卷后重新初始化并自动冒烟），
> 部署自检用 `bash scripts/smoke-test.sh http://127.0.0.1`（15 项）。
>
> 已有数据库升级到回访投诉版本时，先执行 `backend/src/main/resources/db/20261126_revisit_complaint_upgrade.sql`；新初始化的数据库直接使用 `schema.sql`+`data.sql`，compose 已按 01/02 顺序挂载。

## 四、目录约定

```
backend/   服务端（Spring Boot 3.3，含 schema.sql / data.sql）
admin/     管理后台（React + AntD）
app/       师傅端（Flutter for Android）
deploy/    docker-compose、Nginx 配置、后端 Dockerfile、部署说明
release/   师傅端 APK 发布目录（Nginx /download/ 直接对外）
docs/      计划、数据模型、接口清单、各阶段实现说明
scripts/   环境脚本（dev-env / start-infra）
assets/    演示素材：7 张截图 + 5 分钟录屏 + 封面帧 + 派工段 GIF（README 顶部直接展示）
```

四个子目录同属一个 Git 仓库（`main`），三端各自的历史提交在合并时保留。

## 五、安全与合规约定

- 仓库内**不出现任何明文密钥**：数据库密码、JWT 密钥、Android keystore 密码统一走环境变量或 `key.properties`（已 gitignore，仅提交 `.example`）。
- 上传文件做类型与大小白名单；所有查询参数化；接口按角色鉴权，师傅端只能访问本人名下工单。
- 电子签名为**手写签名图像留证**，不等同 CA 数字证书签名（详见交付说明）。

## 六、验收与交付

验收按 `docs/15-验收对照表.md` 逐条打勾：12 条要求各给出「怎么点 / 判什么算通过 / 对应接口与表 / 演示录屏时间点」，不需要读源码即可判定。

**交付内容**

| 项 | 位置 |
|---|---|
| 三端源码（含提交历史） | `backend/` `admin/` `app/`，同一仓库 `main` |
| 师傅端安装包 | `release/app-arm64-v8a-release.apk`（备用 `app-armeabi-v7a-release.apk`），部署后亦可从 `/download/` 下载 |
| 数据库脚本与演示数据 | `backend/src/main/resources/db/schema.sql`、`data.sql`（10 工单 / 20 师傅 / 15 配件） |
| 文档 | `docs/`：接口清单、数据模型、各阶段实现说明、部署联调记录、演示脚本、验收对照表 |
| 部署 | `deploy/` + 本文第三节，`docker compose up -d --build` 一条命令 |
| 自检 | `scripts/smoke-test.sh`（15 项）、`scripts/reset-demo.sh`（演示复位） |

**提交材料包**：`bash scripts/make-deliverables.sh` 一条命令产出 `deliverables/intematrix-dispatch-v<版本>-<日期>/` 与同名 `.zip`，内含源码 bundle（完整 git 历史）、源码快照、两个 APK、签名文件、全部文档、数据库脚本和逐文件 SHA-256 清单；包内说明见 `docs/16-提交材料清单.md`。生成物不入库（`deliverables/` 已在 `.gitignore`）。

**售后约定**

- **含 1 轮修改**：验收意见范围内的调整，范围以 `docs/15` 的 12 条验收项为基线；超出基线的新需求另议。
- **7 天免费修 bug**：交付（验收通过）之日起 7 个自然日内，非需求变更导致的功能报错、数据错乱、无法启动等问题免费修复，含远程排查。
- 响应：工作时间内 24 小时内回复，联系方式见交付邮件。

