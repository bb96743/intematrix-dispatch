<#
.SYNOPSIS
    把 Docker Desktop 的「用户级安装目录」搬到 D 盘，并在原位置留目录联接。

.DESCRIPTION
    Docker Desktop 4.100 的用户级安装固定写到 %LOCALAPPDATA%\Programs\DockerDesktop，
    安装器不认 --installation-dir（该参数只对全用户安装生效）。
    本脚本把该目录整体搬到 D 盘，再用 junction 把原路径指回去，
    Docker 与注册表里记录的路径都无需改动。

    适用场景：
      1. 首次安装后腾出 C 盘空间；
      2. Docker Desktop 自动更新后又把文件写回 C 盘时，重跑一次即可。

.NOTES
    运行前必须完全退出 Docker Desktop，脚本会检查进程。
    跨盘移动后 ~/.docker/cli-plugins 里的硬链接会失效（变成 C 盘上的独立副本），
    脚本会清空该目录并调用 InstallerCli 重建。
#>
[CmdletBinding()]
param(
    [string]$InstallDir = 'D:\Apps\Docker\Desktop',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

function Write-Step($msg) { Write-Host "[*] $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[+] $msg" -ForegroundColor Green }
function Write-Warn2($msg){ Write-Host "[!] $msg" -ForegroundColor Yellow }

$src = Join-Path $env:LOCALAPPDATA 'Programs\DockerDesktop'

# 1) 进程检查
$procs = Get-Process -ErrorAction SilentlyContinue |
         Where-Object { $_.Name -match '^(Docker Desktop|com\.docker|docker|dockerd|vpnkit)' }
if ($procs) {
    $procs | Select-Object Name, Id | Format-Table -AutoSize | Out-String | Write-Host
    throw "Docker Desktop 仍在运行，请先完全退出（托盘图标 → Quit Docker Desktop）后重跑。"
}

# 2) 现状判断
$item = Get-Item $src -Force -ErrorAction SilentlyContinue
if (-not $item) { throw "安装目录不存在：$src（可能尚未安装或已被卸载）" }

if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    $target = (Get-Item $src -Force).Target
    Write-Ok "已经是目录联接，指向 $target，无需搬迁。"
    exit 0
}

$sizeGB = [math]::Round((Get-ChildItem $src -Recurse -Force -File -ErrorAction SilentlyContinue |
                         Measure-Object Length -Sum).Sum / 1GB, 2)
Write-Step "待搬迁：$src（$sizeGB GB）-> $InstallDir"

# 3) 目标目录准备
if (Test-Path $InstallDir) {
    $leftover = Get-ChildItem $InstallDir -Force -ErrorAction SilentlyContinue
    if ($leftover -and -not $Force) {
        throw "目标目录非空：$InstallDir。确认可覆盖后加 -Force 重跑。"
    }
    if ($leftover) { Remove-Item $InstallDir -Recurse -Force }
} else {
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
}

# 4) 跨盘搬迁（Move-Item 跨卷即复制后删除）
Write-Step "复制文件（1.9 GB 左右，预计 1-3 分钟）..."
Move-Item -Path $src -Destination $InstallDir
Write-Ok "已移动"

# 5) 重建目录联接
Write-Step "创建目录联接：$src -> $InstallDir"
$null = cmd /c mklink /J "$src" "$InstallDir" 2>&1
if ($LASTEXITCODE -ne 0) { throw "mklink 失败（退出码 $LASTEXITCODE）。" }
$check = Get-Item $src -Force
if (-not ($check.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw "联接未生效，请手动检查 $src"
}
Write-Ok "联接已建立，Docker 仍按原路径访问"

# 6) 重建 CLI 插件（跨盘后原硬链接失效）
$plugins = Join-Path $env:USERPROFILE '.docker\cli-plugins'
if (Test-Path $plugins) {
    Write-Step "重建 CLI 插件：$plugins"
    Get-ChildItem $plugins -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}
$installerCli = Join-Path $InstallDir 'InstallerCli.exe'
if (Test-Path $installerCli) {
    & $installerCli --user -i | Out-Null
    Write-Ok "CLI 插件已重建"
} else {
    Write-Warn2 "未找到 InstallerCli.exe，跳过插件重建（docker 命令可能需要重装后修复）"
}

# 7) 结果
Write-Host ''
Write-Host '搬迁完成：' -ForegroundColor Green
Write-Host ("  安装目录（联接）: {0}" -f $src)
Write-Host ("  实际存放位置    : {0}" -f $InstallDir)
Write-Host ("  WSL 数据盘      : {0}" -f 'D:\Apps\Docker\wsl（安装时由 --wsl-default-data-root 指定）')
Write-Host ''
Write-Host '下一步：重新启动 Docker Desktop，然后执行 docker version 验证。' -ForegroundColor Cyan
