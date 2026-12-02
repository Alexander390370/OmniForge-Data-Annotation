# 显示当前所有可用的访问地址（自动检测 IP）
# 用法: show-urls.ps1

$ErrorActionPreference = 'Continue'

function Test-Port($h, $p, $timeoutMs = 3000) {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ar = $c.BeginConnect($h, $p, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne($timeoutMs)) {
            $c.EndConnect($ar)
            $c.Close()
            return $true
        }
        return $false
    } catch {
        return $false
    }
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   Label Studio 访问地址" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# 本机
if (Test-Port '127.0.0.1' 18080) {
    Write-Host "  [本机]     http://localhost:18080" -ForegroundColor Green
} else {
    Write-Host "  [本机]     服务未启动，请先运行 start_all_修复版.bat" -ForegroundColor Red
}

# 局域网
Write-Host ""
Write-Host "  --- 局域网（同一 WiFi，无需装任何东西）---" -ForegroundColor Yellow
$lanIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
          Where-Object {
              $_.IPAddress -notlike '127.*' -and
              $_.IPAddress -notlike '169.254.*' -and
              $_.InterfaceAlias -notlike '*ZeroTier*'
          }

if (-not $lanIps) {
    Write-Host "    未检测到局域网 IP" -ForegroundColor DarkGray
} else {
    foreach ($ip in $lanIps) {
        $ok = Test-Port $ip.IPAddress 18080
        if ($ok) {
            Write-Host ("    http://{0}:18080   ({1})" -f $ip.IPAddress, $ip.InterfaceAlias) -ForegroundColor Green
        } else {
            Write-Host ("    {0}  不可达" -f $ip.IPAddress) -ForegroundColor DarkGray
        }
    }
}

# ZeroTier
Write-Host ""
Write-Host "  --- ZeroTier（异地访问，对方需装客户端）---" -ForegroundColor Yellow
$ztIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
         Where-Object { $_.InterfaceAlias -like '*ZeroTier*' -and $_.IPAddress -notlike '169.254.*' }

if (-not $ztIps) {
    Write-Host "    未连接 ZeroTier 网络" -ForegroundColor DarkGray
} else {
    foreach ($ip in $ztIps) {
        $ok = Test-Port $ip.IPAddress 18080
        $nwid = ''
        if ($ip.InterfaceAlias -match '\[(\w+)\]') { $nwid = $matches[1] }
        if ($ok) {
            Write-Host ("    http://{0}:18080   (网络 {1})" -f $ip.IPAddress, $nwid) -ForegroundColor Green
        } else {
            Write-Host ("    {0}  不可达" -f $ip.IPAddress) -ForegroundColor DarkGray
        }
    }
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  提示：局域网 IP 会随网络环境变化，每次开工前跑一次本脚本" -ForegroundColor DarkGray
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
