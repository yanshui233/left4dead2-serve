<#
.SYNOPSIS
  一键把 L4D2 专用服务器部署到阿里云 ECS（幂等，可反复执行）。

.DESCRIPTION
  默认把本机 server\deploy.sh 上传到 ECS 执行——国内 ECS 访问 GitHub raw
  会被直接 reset，所以不依赖 GitHub。加 -Remote 才走 GitHub raw 拉脚本。
  推荐用密钥（-i）；用密码时优先 pscp/plink（PuTTY），没装则回退系统
  scp/ssh，会在终端里提示输一次密码。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\up.ps1

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\up.ps1 -Remote
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [switch]$Remote,
    [string]$ScriptUrl = 'https://raw.githubusercontent.com/yanshui233/left4dead2-serve/main/server/deploy.sh'
)

$ErrorActionPreference = 'Stop'

# 兜底解析脚本目录：某些调用方式下 $PSScriptRoot 在 param 默认值里为空
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Definition }
if (-not $ConfigPath) { $ConfigPath = Join-Path $here 'config.ps1' }

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    Write-Host "[x] 找不到配置文件: $ConfigPath" -ForegroundColor Red
    Write-Host "    先执行: Copy-Item .\config.example.ps1 .\config.ps1  然后填写 IP / 密码" -ForegroundColor Yellow
    exit 1
}
. $ConfigPath

$suser   = if ($Config.SshUser) { $Config.SshUser } else { 'root' }
$sshPort = if ($Config.SshPort) { $Config.SshPort } else { 22 }
$port    = if ($Config.Port)    { $Config.Port }    else { 27015 }
$target  = "$suser@$($Config.ServerIP)"

$localDeploy = Join-Path (Split-Path $here -Parent) 'server\deploy.sh'
$stage = $null

if ($Remote) {
    Write-Host "[*] 从 GitHub 拉取: $ScriptUrl" -ForegroundColor Cyan
    Write-Host "    （国内 ECS 常被 reset，失败就改回默认的本地上传）" -ForegroundColor DarkGray
}
else {
    if (-not (Test-Path -LiteralPath $localDeploy)) {
        Write-Host "[x] 找不到本地脚本: $localDeploy" -ForegroundColor Red
        Write-Host "    git clone 完整仓库，或加 -Remote 走 GitHub" -ForegroundColor Yellow
        exit 1
    }
    # 传上去之前强制转 LF，避免 Windows 编辑后带回 CRLF 把脚本跑炸
    $text = [IO.File]::ReadAllText($localDeploy, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
    $stage = Join-Path $env:TEMP 'l4d2-deploy.sh'
    [IO.File]::WriteAllText($stage, $text, (New-Object Text.UTF8Encoding($false)))
    Write-Host "[*] 使用本地脚本上传: $localDeploy" -ForegroundColor Cyan
}

# ---- 环境变量参数 ----
$envs = "SERVER_NAME='$($Config.ServerName)' SRCDS_PORT=$port"
if ($Config.MaxPlayers) { $envs += " MAXPLAYERS=$($Config.MaxPlayers)" }
if ($Config.StartMap)   { $envs += " START_MAP=$($Config.StartMap)" }
if ($Config.Difficulty) { $envs += " DIFFICULTY='$($Config.Difficulty)'" }
if ($Config.SvPassword) { $envs += " SV_PASSWORD='$($Config.SvPassword)'" }
if ($Config.WorkshopCollection) { $envs += " WORKSHOP_COLLECTION=$($Config.WorkshopCollection)" }

if ($Remote) { $remote = "set -e; curl -fsSL '$ScriptUrl' -o /root/l4d2-deploy.sh; $envs bash /root/l4d2-deploy.sh" }
else         { $remote = "$envs bash /root/l4d2-deploy.sh" }

Write-Host "[*] 目标: $target   游戏端口: $port" -ForegroundColor Cyan
Write-Host "[*] 首次部署要拉约 5 GB 镜像 + 装插件（10 分钟左右），窗口别关" -ForegroundColor Cyan

# ---- 上传本地脚本 ----
if (-not $Remote) {
    if ($Config.KeyPath) {
        & scp -i $Config.KeyPath -P "$sshPort" -o StrictHostKeyChecking=accept-new $stage "${target}:/root/l4d2-deploy.sh"
    }
    elseif ($Config.Password) {
        if (Get-Command pscp -ErrorAction SilentlyContinue) {
            & pscp -P "$sshPort" -pw $Config.Password $stage "${target}:/root/l4d2-deploy.sh"
        }
        else {
            Write-Host "[*] 没装 pscp，改用系统 scp（会提示输一次服务器密码）" -ForegroundColor Yellow
            & scp -P "$sshPort" -o StrictHostKeyChecking=accept-new $stage "${target}:/root/l4d2-deploy.sh"
        }
    }
    else { Write-Host "[x] KeyPath / Password 都为空" -ForegroundColor Red; exit 1 }
    if ($LASTEXITCODE -ne 0) { Write-Host "[x] 上传失败（退出码 $LASTEXITCODE）" -ForegroundColor Red; exit 1 }
    Write-Host "[+] 上传完成" -ForegroundColor Green
}

# ---- 远端执行 ----
if ($Config.KeyPath) {
    if (-not (Test-Path -LiteralPath $Config.KeyPath)) {
        Write-Host "[x] 私钥不存在: $($Config.KeyPath)" -ForegroundColor Red; exit 1
    }
    Write-Host "[*] 认证: 密钥" -ForegroundColor Green
    & ssh -i $Config.KeyPath -p "$sshPort" `
        -o StrictHostKeyChecking=accept-new `
        -o ServerAliveInterval=30 -o ServerAliveCountMax=40 `
        $target $remote
}
elseif ($Config.Password) {
    if (Get-Command plink -ErrorAction SilentlyContinue) {
        Write-Host "[*] 认证: 密码（plink，首次会问主机指纹，输 y）" -ForegroundColor Green
        & plink -ssh -P "$sshPort" -pw $Config.Password $target $remote
    }
    else {
        Write-Host "[*] 没装 plink，改用系统 ssh（会提示输一次服务器密码）" -ForegroundColor Yellow
        & ssh -p "$sshPort" -o StrictHostKeyChecking=accept-new `
            -o ServerAliveInterval=30 -o ServerAliveCountMax=40 $target $remote
    }
}
else { Write-Host "[x] KeyPath / Password 都为空" -ForegroundColor Red; exit 1 }

Write-Host ""
if ($LASTEXITCODE -eq 0) {
    Write-Host "[+] 部署完成。进游戏按 ~ 执行:" -ForegroundColor Green
    Write-Host "    connect $($Config.ServerIP):$port" -ForegroundColor White
    Write-Host "    连不上先查阿里云安全组是否放行 $port TCP+UDP" -ForegroundColor Yellow
} else {
    Write-Host "[x] 远端执行失败（退出码 $LASTEXITCODE）" -ForegroundColor Red
}
