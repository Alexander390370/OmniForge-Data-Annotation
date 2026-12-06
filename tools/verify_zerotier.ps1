# 验证 ZeroTier 工作组可达性
# 测试本机通过每个 ZeroTier IP 能否访问标注平台

$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
       Where-Object { $_.InterfaceAlias -like '*ZeroTier*' -and $_.IPAddress -notlike '169.254.*' } |
       Select-Object -ExpandProperty IPAddress

Write-Host "=== ZeroTier IP 逐个测试（本机视角）===" -ForegroundColor Cyan
foreach ($ip in $ips) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ar = $c.BeginConnect($ip, 18080, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(4000)) {
            $c.EndConnect($ar)
            $c.Close()
            $sw.Stop()
            Write-Host ("  {0,-16} TCP OK  {1}ms" -f $ip, [math]::Round($sw.Elapsed.TotalMilliseconds, 0)) -ForegroundColor Green
        } else {
            Write-Host ("  {0,-16} TIMEOUT" -f $ip) -ForegroundColor Red
        }
    } catch {
        Write-Host ("  {0,-16} FAIL: {1}" -f $ip, $_.Exception.Message.Substring(0, [Math]::Min(40, $_.Exception.Message.Length))) -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "=== HTTP 验证 ===" -ForegroundColor Cyan
foreach ($ip in $ips) {
    try {
        $r = Invoke-WebRequest "http://${ip}:18080/" -TimeoutSec 8 -UseBasicParsing
        Write-Host ("  {0,-16} HTTP {1}  {2} bytes" -f $ip, $r.StatusCode, $r.RawContentLength) -ForegroundColor Green
    } catch {
        Write-Host ("  {0,-16} HTTP FAIL" -f $ip) -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "=== ZeroTier 服务状态 ===" -ForegroundColor Cyan
$svc = Get-Service ZeroTierOneService -ErrorAction SilentlyContinue
Write-Host "  service: $($svc.Status)  startType: $($svc.StartType)"
Write-Host "  networks: $(($ips | Measure-Object).Count) connected"
