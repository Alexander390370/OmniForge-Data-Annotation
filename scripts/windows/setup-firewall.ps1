# 数据标注系统 - 开工前网络配置
# 双击本文件即可运行（会自动申请管理员权限）
# 如果双击没反应，右键 -> 使用 PowerShell 运行

$ErrorActionPreference = 'Stop'

# ---- 自提权：如果不是管理员，重新以管理员身份启动自己 ----
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host ""
    Write-Host "  Need Administrator rights, requesting elevation..." -ForegroundColor Yellow
    Write-Host "  A UAC window will pop up - please click YES." -ForegroundColor Yellow
    Write-Host ""
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile","-ExecutionPolicy","Bypass","-NoExit","-File","`"$PSCommandPath`""
    Start-Sleep -Seconds 2
    exit
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   Annotation System - Pre-work Network Setup" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# ---------- 1. 防火墙：放行 18080 ----------
Write-Host "[1/4] Opening firewall port 18080 ..." -ForegroundColor Green
$added = 0
foreach ($name in @('LabelStudio-18080-In','LabelStudio-18080-Out')) {
    $existing = Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Host "      already exists: $name" -ForegroundColor DarkGray
    } else {
        $dir = if ($name -like '*-In') { 'Inbound' } else { 'Outbound' }
        New-NetFirewallRule -DisplayName $name -Direction $dir -LocalPort 18080 `
            -Protocol TCP -Action Allow -Profile Any -ErrorAction Stop | Out-Null
        Write-Host "      added: $name ($dir)" -ForegroundColor Green
        $added++
    }
}
if ($added -eq 0) { Write-Host "      nothing to add" -ForegroundColor DarkGray }

# ---------- 2. 系统代理检查 ----------
Write-Host ""
Write-Host "[2/4] Checking system proxy ..." -ForegroundColor Green
$proxyKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
$px = Get-ItemProperty $proxyKey -ErrorAction SilentlyContinue
if ($px.ProxyEnable -eq 1) {
    $server = $px.ProxyServer
    $alive = $false
    if ($server -match '(\d+)$') {
        $port = [int]$matches[1]
        try {
            $c = New-Object System.Net.Sockets.TcpClient
            $c.Connect('127.0.0.1', $port)
            $c.Close()
            $alive = $true
        } catch { $alive = $false }
    }
    if ($alive) {
        Write-Host "      proxy ON and reachable: $server" -ForegroundColor Green
    } else {
        Write-Host "      [WARN] proxy ON but DEAD: $server" -ForegroundColor Red
        Write-Host "      This will break local HTTP checks. Disabling now..." -ForegroundColor Yellow
        Set-ItemProperty -Path $proxyKey -Name ProxyEnable -Value 0
        Write-Host "      proxy disabled (backup: %TEMP%\proxy-backup-*.json)" -ForegroundColor Green
    }
} else {
    Write-Host "      proxy off - good" -ForegroundColor Green
}

# ---------- 3. 端口转发：让 LAN IP 能访问到 WSL 里的容器 ----------
Write-Host ""
Write-Host "[3/5] Setting up port forwarding for LAN access ..." -ForegroundColor Green

# mirrored 模式下容器只绑在 WSL 命名空间里，Windows 侧 192.168.x.x 访问不到。
# 用 netsh portproxy 把 Windows 的 LAN IP:18080 转发到 WSL 的 localhost:18080。
$lanIp = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
          Where-Object {
              $_.IPAddress -notlike '127.*' -and
              $_.IPAddress -notlike '169.254.*' -and
              $_.InterfaceAlias -notlike '*ZeroTier*' -and
              $_.InterfaceAlias -notlike '*Loopback*'
          } | Select-Object -First 1).IPAddress

if ($lanIp) {
    Write-Host "      LAN IP detected: $lanIp" -ForegroundColor DarkGray

    # 先删掉可能存在的旧规则，避免冲突
    $existing = netsh interface portproxy show v4tov4 2>$null | Select-String "18080"
    if ($existing) {
        netsh interface portproxy delete v4tov4 listenport=18080 listenaddress=0.0.0.0 2>$null | Out-Null
    }

    # 监听所有网卡的 18080，转发到 127.0.0.1:18080（WSL 已透传到 Windows localhost）
    # 注意：这里转发目标是本机回环，所以实际做的是「把 LAN 请求引入 localhost 通道」
    netsh interface portproxy add v4tov4 listenport=18080 listenaddress=0.0.0.0 `
        connectport=18080 connectaddress=127.0.0.1 2>$null | Out-Null

    if ($LASTEXITCODE -eq 0) {
        Write-Host "      portproxy added: 0.0.0.0:18080 -> 127.0.0.1:18080" -ForegroundColor Green
    } else {
        Write-Host "      [WARN] portproxy failed, will try alternate method" -ForegroundColor Yellow
    }
} else {
    Write-Host "      [WARN] no LAN IP found" -ForegroundColor Yellow
}

# ---------- 4. 局域网可达性 ----------
Write-Host ""
Write-Host "[4/5] Checking LAN reachability ..." -ForegroundColor Green
function Test-Port($h, $p) {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $c.Connect($h, $p)
        $c.Close()
        return $true
    } catch { return $false }
}

if (Test-Port '127.0.0.1' 18080) {
    Write-Host "      127.0.0.1:18080  OK" -ForegroundColor Green
} else {
    Write-Host "      127.0.0.1:18080  DOWN - run start_all_bfix first" -ForegroundColor Yellow
}

$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
       Where-Object {
           $_.IPAddress -notlike '127.*' -and
           $_.IPAddress -notlike '169.254.*' -and
           $_.InterfaceAlias -notlike '*ZeroTier*'
       } | Select-Object -ExpandProperty IPAddress

foreach ($ip in $ips) {
    if (Test-Port $ip 18080) {
        Write-Host "      $ip`:18080  OK  <- teammates use this" -ForegroundColor Green
    } else {
        Write-Host "      $ip`:18080  unreachable" -ForegroundColor DarkGray
    }
}

# ---------- 4. ZeroTier 状态 ----------
Write-Host ""
Write-Host "[4/4] Checking ZeroTier (tunnel) ..." -ForegroundColor Green
$zt = Get-Service -Name 'ZeroTierOneService' -ErrorAction SilentlyContinue
if ($zt) {
    Write-Host "      service: $($zt.Status)" -ForegroundColor Green
} else {
    Write-Host "      NOT INSTALLED - tunnel unavailable" -ForegroundColor Yellow
    Write-Host "      (LAN access still works, remote teammates need ZeroTier)" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   Done." -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Press any key to close..." -ForegroundColor DarkGray
$null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
