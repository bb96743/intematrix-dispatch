<#
.SYNOPSIS
    启动 Docker Desktop，并在启动前清掉会阻塞引擎的运行时残留。

.DESCRIPTION
    背景：本机（Windows 11 26300 + Docker Desktop 4.100.1）存在一个可稳定复现的问题——
    Docker 退出后，它留下的 AF_UNIX 套接字文件会被内核锁住，既不能删除也不能改名
    （WinError 5 拒绝访问），重启才释放。涉及两个目录：

      %LOCALAPPDATA%\Docker\run\
          sailor-ingest.sock / userAnalyticsOtlpHttp.sock / dockerInference / dockerEthernetVfkit
      %LOCALAPPDATA%\docker-secrets-engine\
          engine.sock

    Docker Desktop 每次启动都会把这些旧文件改名成 *.stale。改名失败 → 后端在
    "initializing Ingest server" 或 "initializing Secrets Engine" 阶段直接退出，
    表现为：托盘图标转两圈消失、`docker ps` 报 npipe 连不上。

    绕法：整目录换新。卡住的是目录里的文件，目录本身可以改名，改成
    run.stale-<时间戳> 后重建空目录，Docker 即可正常启动。

.PARAMETER DataRoot
    Docker 数据根目录，默认 D:\Apps\Docker。

.PARAMETER TimeoutSec
    等待引擎就绪的最长秒数，默认 300。

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File scripts\docker-start.ps1
#>
[CmdletBinding()]
param(
    [string]$DataRoot = 'D:\Apps\Docker',
    [int]$TimeoutSec = 300
)

$ErrorActionPreference = 'Stop'

# 本机环境同时存在 HTTPS_PROXY 与 https_proxy，Start-Process 会报
# "字典中的关键字已添加"，所以统一改成直接调用 + 重定向日志。
$logDir = Join-Path $DataRoot 'logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("docker-start-{0}.log" -f (Get-Date -Format 'yyyyMMdd'))

function Say($m) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m
    Write-Host $line
    Add-Content -Path $logFile -Value $line -Encoding utf8
}

$dockerExe = Join-Path $DataRoot 'Desktop\Docker Desktop.exe'
$dockerCli = Join-Path $DataRoot 'Desktop\resources\bin\docker.exe'
if (-not (Test-Path $dockerExe)) { throw "找不到 Docker Desktop：$dockerExe" }

# 1) 已在运行则只做健康检查
$running = (Get-Process -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^com\.docker\.backend' } | Measure-Object).Count

if ($running -gt 0) {
    Say "后端已在运行，直接检查引擎"
} else {
    # 2) 逐目录换新（内容非空才换，避免堆积空备份）
    $targets = @(
        (Join-Path $env:LOCALAPPDATA 'Docker\run'),
        (Join-Path $env:LOCALAPPDATA 'docker-secrets-engine')
    )
    $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
    foreach ($dir in $targets) {
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null; continue }
        $items = Get-ChildItem $dir -Force -ErrorAction SilentlyContinue
        if (-not $items) { continue }
        $bak = "$dir.stale-$ts"
        try {
            [System.IO.Directory]::Move($dir, $bak)
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
            Say ("{0}（{1} 项）-> {2}" -f (Split-Path $dir -Leaf), $items.Count, (Split-Path $bak -Leaf))
        } catch {
            Say ("跳过 {0}：{1}" -f $dir, $_.Exception.Message)
        }
    }

    # 3) 启动（GUI 程序用调用运算符即可，PowerShell 不会等待其退出）
    Say "启动 Docker Desktop"
    & $dockerExe
    Say "已下发启动指令"
}

# 4) 等引擎
Say "等待引擎就绪（最长 $TimeoutSec 秒）"
$deadline = (Get-Date).AddSeconds($TimeoutSec)
$oldEap = $ErrorActionPreference
while ((Get-Date) -lt $deadline) {
    # docker CLI 在引擎未就绪时会往 stderr 输出并返回非 0；
    # PS 5.1 在 EAP=Stop 下对原生命令的 stderr 重定向会抛异常，这里必须放宽
    $ErrorActionPreference = 'Continue'
    $v = & $dockerCli version --format '{{.Server.Version}}' 2>&1
    $ErrorActionPreference = $oldEap
    if ($LASTEXITCODE -eq 0 -and $v -match '^\d+\.\d+') {
        Write-Host "[+] 引擎就绪：server $v" -ForegroundColor Green
        Add-Content -Path $logFile -Value ("[{0}] 引擎就绪 server {1}" -f (Get-Date -Format 'HH:mm:ss'), $v) -Encoding utf8
        & $dockerCli ps --format 'table {{.Names}}\t{{.Status}}'
        exit 0
    }
    Start-Sleep -Seconds 3
}

Write-Host "[!] 超时未就绪，查看日志：" -ForegroundColor Yellow
Write-Host "    Get-Content `"$env:LOCALAPPDATA\Docker\log\host\com.docker.backend.exe.log`" -Tail 40"
exit 1
