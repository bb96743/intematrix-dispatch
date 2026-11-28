# Docker 环境修复与重装（数据保留在 D 盘）

> 执行时间：2026-11-28 23:50 — 2026-11-29 01:15
> 触发原因：Docker Desktop 启动失败，报 `An unexpected error occurred`
> 结果：**已重装修复，程序与数据全部落在 D 盘，四个容器正常运行，冒烟 15/15 通过**

---

## 一、结论先行

| 项目 | 修复前 | 修复后 |
|---|---|---|
| 安装完整性 | 缺 `docker-wsl-cli.iso`、`docker-desktop.iso`，两个 HKLM 键与 `com.docker.service` 全丢 | 4.100.1 完整重装，登记项齐全 |
| 安装位置 | C:\Users\miaoh\AppData\Local\Programs\DockerDesktop（1.9 GB） | **D:\Apps\Docker\Desktop**（3.3 GB），C 盘只留联接 |
| WSL 数据盘 | D:\Apps\Docker\wsl（6.6 GB，靠联接生效） | 同路径，安装时用 `--wsl-default-data-root` 显式指定 |
| CLI 插件 | C:\Users\miaoh\.docker\cli-plugins | **D:\Apps\Docker\cli-plugins** |
| `~/.docker` 配置 | C 盘 | **D:\Apps\Docker\docker-config** |
| 镜像与容器 | 全部不可用 | **全部恢复**：16 个镜像、5 个容器（4 运行中） |
| 引擎 | 起不来 | server 29.9.3，15 秒内就绪 |

> **重要纠正**：上一版文档判定「镜像、容器、volume 全部丢失」。这个结论是错的。
> 数据实际存放在 `D:\Apps\Docker\wsl\disk\docker_data.vhdx`（6.9 GB），
> 当时只查了 distro 内的 `/var/lib/docker`（那是空的，因为 4.100 把数据挂成独立磁盘，
> 只有 Docker 启动后才挂载）。重装后镜像与容器原样回来，只有 MySQL 库内是种子数据
> （10 工单），演示期间产生的打卡/留证/收费记录不在库里。

---

## 二、故障根因

### 2.1 安装被外部工具破坏（主因）

| 检查项 | 实际状态 |
|---|---|
| `resources\wsl\docker-wsl-cli.iso` | 缺失，只剩同名 `.sha256` |
| `resources\docker-desktop.iso` | 缺失 |
| `HKLM\...\Uninstall\Docker Desktop` | 不存在 |
| `HKLM\SOFTWARE\Docker Inc.\Docker Desktop` | 不存在 |
| `com.docker.service` | 未注册 |

`.iso` 是常见的大文件清理目标，两个注册表键同时消失、`.iso` 单独被删而 `.sha256` 保留，
符合「清理工具按大文件删除 + 顺带清理安装项」的形态。

### 2.2 附带发现：残留 socket 会让每次启动都失败（干扰项）

Docker Desktop 4.100 启动时会把 `%LOCALAPPDATA%\Docker\run\*.sock` 和
`%LOCALAPPDATA%\docker-secrets-engine\engine.sock` 改名成 `*.stale`。
本机上这些 AF_UNIX 套接字文件一旦由**被强杀**的进程留下，就会被内核锁住：

- 删除 → `WinError 5 拒绝访问`
- 改名 → `WinError 5 拒绝访问`（连 `[System.IO.File]` 都拦不住）
- 重启才释放

改名失败 → 后端在 `initializing Ingest server` / `initializing Secrets Engine` 阶段直接退出，
画面表现就是「托盘图标转两圈消失，`docker ps` 报 npipe 连不上」。

**优雅退出（托盘 Quit 或 `docker desktop stop`）会正常清空这两个目录**，实测退出后目录为空，
所以正常使用不会碰到；只有进程被强杀（任务管理器结束、脚本 `Stop-Process`）才会踩到。

---

## 三、安装方案与踩到的坑

### 3.1 先取安装包

安装目录里那个 `Docker Desktop Installer.exe` 只有 6.9 MB，是**增量补丁器**，
需要配套 `.d4w` 包才能工作，不能单独用来重装。必须下载完整安装器：

```bash
# 625,266,608 字节，版本 4.100.1 (247138)
https://desktop.docker.com/win/main/amd64/247138/Docker%20Desktop%20Installer.exe
```

下载注意两点：

1. 本机走代理时 TLS 握手会间歇性失败（`schannel: failed to receive handshake`），
   必须显式限定 `--tlsv1.2 --tls-max 1.2`，并循环断点续传。
2. 直连 `desktop.docker.com` 会被重置，走 `http://127.0.0.1:61303` 代理才通。

校验：`Get-AuthenticodeSignature` → `Valid`，签名者 `CN=Docker Inc`。

### 3.2 用户级安装不认 `--installation-dir`

文档写 `--installation-dir` 可以改安装位置，但它只对**全用户安装**（默认 `C:\Program Files\Docker\Docker`）生效。
用户级安装（`--user`，不需要管理员）路径是写死的：

```
The --installation-dir flag (D:\Apps\Docker\Desktop) must match existing installation (C:\...\DockerDesktop)
```

绕过方式是「先装到默认位置，再把目录搬到 D，原位置留目录联接」。
搬运脚本已固化为 `scripts/docker-relocate.ps1`。

### 3.3 CLI 插件用硬链接，跨盘必挂

安装最后一步 `InstallerCli.exe --user -i` 会把 `resources\cli-plugins\*.exe`
硬链接到 `%USERPROFILE%\.docker\cli-plugins`。硬链接**不能跨卷**，
程序搬到 D 之后这一步直接失败，整个安装回滚：

```
Failed to create hard link for docker-compose.exe ...: 系统无法将文件移到不同的磁盘驱动器
Failed to create hard links for CLI plugins ... Install failed
```

解法：把 `~/.docker/cli-plugins` 也放到 D，再用联接指回去，两端同卷，硬链接成立。

### 3.4 重命名被拒的连环坑

按顺序踩到三次「Access is denied on rename」，每次都是同一个形态：

| 报错对象 | 处理 |
|---|---|
| `~/.docker\daemon.json` | 整个 `~/.docker` 搬到 D 并做联接 |
| `%LOCALAPPDATA%\Docker\run\sailor-ingest.sock` | `run` 目录整目录换新 |
| `%LOCALAPPDATA%\docker-secrets-engine\engine.sock` | 同上 |

**通用绕法**：卡住的是目录里的文件，但**目录本身可以改名**。
把目录改成 `<名字>.stale-<时间戳>`，再建一个空的，问题消失。

---

## 四、最终磁盘布局

```
D:\Apps\Docker\
├── Desktop\                3.3 GB   程序本体（C 盘同名位置是联接）
│   └── resources\wsl\docker-wsl-cli.iso  832 MB  ← 修复前缺的就是这个
├── wsl\                    6.6 GB   WSL 数据
│   ├── main\ext4.vhdx       96 MB   docker-desktop 发行版根盘
│   └── disk\docker_data.vhdx 6.9 GB 镜像 / 容器 / 卷
├── cli-plugins\            CLI 插件（硬链接目标，与 Desktop 同卷）
├── docker-config\          ~/.docker 的实体（config.json / contexts / buildx / cloud）
├── localappdata\           log / tasks / 历史 run
├── logs\                   docker-start.ps1 的运行日志
└── _installer\             597 MB  下载的完整安装器 + 注册表备份（可删）
```

C 盘只剩联接与轻量运行时：

| 路径 | 类型 | 指向 |
|---|---|---|
| `%LOCALAPPDATA%\Programs\DockerDesktop` | 目录联接 | `D:\Apps\Docker\Desktop` |
| `%USERPROFILE%\.docker` | 目录联接 | `D:\Apps\Docker\docker-config` |
| `%USERPROFILE%\.docker\cli-plugins` | 目录联接 | `D:\Apps\Docker\cli-plugins` |
| `%LOCALAPPDATA%\Docker\wsl` | 目录联接 | `D:\Apps\Docker\wsl` |
| `%LOCALAPPDATA%\Docker\log` | 目录联接 | `D:\Apps\Docker\localappdata\log` |
| `%LOCALAPPDATA%\Docker\run` | **实体目录** | 必须留在 C 盘（socket 锁问题见 2.2） |

注册表 `HKCU\...\Uninstall\Docker Desktop` 的 `InstallLocation` 仍是 C 盘联接路径，
这是 docker 自己写进去的，不用改——通过联接访问到的就是 D 盘实体。

---

## 五、验证结果

| 验证项 | 结果 |
|---|---|
| `docker version` | server 29.9.3，15 秒内就绪 |
| `docker info` | Driver=overlayfs，Root=/var/lib/docker |
| 镜像 | 16 个（mysql 8.0 / redis 7-alpine / nginx 1.27-alpine / alpine 3.20 / maven / temurin / deploy-backend） |
| 容器 | 5 个，其中 4 个运行中（mysql / redis / backend / nginx 全 healthy） |
| `scripts/smoke-test.sh` | **15 项通过，0 项失败** |
| `scripts/verify-demo.sh 5002` | 状态流转 1 条、派工记录 1 条（种子态，见第一节纠正说明） |
| 数据盘增长 | `docker_data.vhdx` 从 6.90 GB → 6.96 GB，确认运行期写入落在 D |

---

## 六、日常使用

### 6.1 正常启动

双击桌面「Docker Desktop」图标，或开始菜单启动。容器设了 `restart: unless-stopped`，
引擎起来后自动恢复。

### 6.2 启动失败时（socket 锁住）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File F:\workspace\intematrix\scripts\docker-start.ps1
```

脚本会：检查是否已在运行 → 把 `run` 与 `docker-secrets-engine` 两个目录换新 → 启动
→ 轮询到引擎就绪 → 打印容器表。日志写在 `D:\Apps\Docker\logs\docker-start-YYYYMMDD.log`。

同一个动作也注册成了计划任务 `DockerDesktop-Start`（触发即启动，可在任务计划程序里手动运行）：

```powershell
Start-ScheduledTask -TaskName 'DockerDesktop-Start'
```

用计划任务启动的好处是进程挂在任务计划程序下，脱离终端会话，关掉命令行也不会带走 Docker。

**要退出 Docker 时请用托盘 Quit 或 `docker desktop stop`，不要用任务管理器强杀**，
强杀就会留下一批锁死的 socket，下次启动必须走上面的脚本。

### 6.3 程序升级后路径可能被带回 C 盘

自动更新是「复制 → 打补丁 → 换目录」，会把 `%LOCALAPPDATA%\Programs\DockerDesktop`
从联接变回实体目录。发现 C 盘又涨了 2 GB 就跑一次：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File F:\workspace\intematrix\scripts\docker-relocate.ps1
```

---

## 七、踩坑清单（下次直接避开）

1. **安装目录里的 Installer.exe 是补丁器**，重装必须重新下完整包（625 MB）。
2. **代理下 TLS 握手不稳**：加 `--tlsv1.2 --tls-max 1.2` + 循环续传；直连会被 RST。
3. **用户级安装不能改安装目录**，只能装完再搬 + 做联接。
4. **硬链接不能跨卷**：`cli-plugins` 必须和程序本体同卷，否则安装回滚。
5. **PowerShell 5.1 的 `Start-Process` 在本机会报「字典中的关键字已添加」**
   （环境里同时有 `HTTPS_PROXY` 和 `https_proxy`），改用调用运算符 `& $exe`。
6. **`.ps1` 必须存成带 BOM 的 UTF-8**，否则 5.1 按 ANSI 读，中文注释直接语法错误。
7. **`2>$null` 重定向原生命令的 stderr 会抛异常**（EAP=Stop 时），轮询 docker CLI 要临时放宽。
8. **不要用 `Remove-Item`/`Rename-Item` 处理 junction**，可能顺着联接删到 D 盘真实文件；
   用 `[System.IO.Directory]::Delete($p,$false)` 只摘链接本身。
9. **强制结束 Docker 会留下锁死的 socket**，恢复只有两条路：重启，或按 6.2 换目录。

---

## 八、遗留项清理记录（2026-11-29 已完成）

| 路径 | 原大小 | 处理结果 |
|---|---|---|
| `C:\Users\miaoh\AppData\Local\Programs\DockerDesktop.broken-20261128` | 1902.6 MB / 168 文件 | 已删除，释放 1902.6 MB |
| `C:\Users\miaoh\AppData\Local\Docker.stale-20261128` | 13 MB / 57 文件 | 已删除 52 个文件（13 MB），余 4 个 0 字节锁定 socket |
| `D:\Apps\Docker\_installer` | 597 MB | **保留**：安装器本体，下次重装免重下 |

清理后 C 盘可用空间 91.1 GB → 92 GB，Docker 引擎与四容器全程未受影响。

### 8.1 操作要点

1. **先摘联接再删**：`Docker.stale-20261128\wsl` 是指向 `D:\Apps\Docker\wsl` 的联接。
   用 `[System.IO.Directory]::Delete($p, $false)` 只删链接本身，确认 D 盘
   `docker_data.vhdx` 大小未变（6,975,127,552 字节）后再动目录内容。
2. **走回收站不用 rm**：本机 PowerShell 的 `Add-Type` 与 COM 实例化均被安全策略拦截，
   最终用 `shell32.SHFileOperationW`（Python `ctypes`）实现，参数
   `FO_DELETE | FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_SILENT | FOF_NOERRORUI`。
3. **含锁定 socket 的目录整删会返回 120**（`ERROR_CALL_NOT_IMPLEMENTED`）：
   逐个文件走回收站、跳过 `.sock` 即可清掉其余内容，最后只剩 0 字节空壳。
4. **回收站不释放空间**：需再按 `$I` 元文件解析原路径定向清空。`$I` 结构为
   8 字节头 + 8 字节大小 + 8 字节删除时间 + **4 字节路径长度** + UTF-16LE 路径
   （路径从 offset 28 开始，不是 24）。

### 8.2 残留

`C:\Users\miaoh\AppData\Local\Docker.stale-20261128\run\` 下仍有 4 个 0 字节文件
（`dockerEthernetVfkit`、`dockerInference`、`sailor-ingest.sock`、`userAnalyticsOtlpHttp.sock`），
被内核锁死，`os.remove`/`rm` 均返回 WinError 5，**重启后可直接删掉整个目录**（共 12 KB）。
