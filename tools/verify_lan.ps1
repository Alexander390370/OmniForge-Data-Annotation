# 验证局域网直连（不用 ZeroTier）
# 这是"以前不需要那么麻烦"的可能原因

$ErrorActionPreference = 'Continue'

Write-Host "=== 本机所有网卡 ===" -ForegroundColor Cyan
Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notlike '127.*' } |
    Select-Object IPAddress, InterfaceAlias, PrefixLength |
    Format-Table -AutoSize | Out-String

Write-Host "=== 非 ZeroTier 网卡的局域网 IP 测试 ===" -ForegroundColor Cyan
$lanIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
          Where-Object {
              $_.IPAddress -notlike '127.*' -and
              $_.IPAddress -notlike '169.254.*' -and
              $_.InterfaceAlias -notlike '*ZeroTier*'
          } | Select-Object -ExpandProperty IPAddress

if (-not $lanIps) {
    Write-Host "  没有非 ZeroTier 的局域网 IP" -ForegroundColor Yellow
}

foreach ($ip in $lanIps) {
    Write-Host ""
    Write-Host "--- $ip ---" -ForegroundColor Yellow

    # TCP 测试
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ar = $c.BeginConnect($ip, 18080, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(5000)) {
            $c.EndConnect($ar)
            $c.Close()
            $sw.Stop()
            Write-Host ("  TCP   OK  {0}ms" -f [math]::Round($sw.Elapsed.TotalMilliseconds, 0)) -ForegroundColor Green
        } else {
            Write-Host "  TCP   TIMEOUT" -ForegroundColor Red
        }
    } catch {
        Write-Host "  TCP   FAIL: $($_.Exception.Message)" -ForegroundColor Red
    }

    # HTTP 测试
    try {
        $r = Invoke-WebRequest "http://${ip}:18080/" -TimeoutSec 10 -UseBasicParsing
        Write-Host ("  HTTP  {0}  {1} bytes" -f $r.StatusCode, $r.RawContentLength) -ForegroundColor Green
    } catch {
        Write-Host "  HTTP  FAIL" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "=== 防火墙对 18080 的规则 ===" -ForegroundColor Cyan
Get-NetFirewallRule -DisplayName "*18080*" -ErrorAction SilentlyContinue |
    Select-Object DisplayName, Enabled, Direction, Action, Profile |
    Format-Table -AutoSize | Out-String

Write-Host "=== 18080 监听地址 ===" -ForegroundColor Cyan
Get-NetTCPConnection -LocalPort 18080 -State Listen -ErrorAction SilentlyContinue |
    Select-Object LocalAddress, LocalPort |
    Format-Table -AutoSize | Out-String
