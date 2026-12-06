# 验证：Windows 本机连自己的 LAN IP 是否被 hairpin 阻止
# 如果是，说明之前"局域网不通"是测试方法的假阴性，不能代表别的电脑也连不上

Write-Host "=== 测试方法 ==="
Write-Host "在 0.0.0.0:18081 起一个纯 Windows 监听，然后从同一台机器连 <你的局域网IP>:18081"
Write-Host ""

$lanIp = if ($env:TEST_LAN_IP) { $env:TEST_LAN_IP } else { (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { # 验证：Windows 本机连自己的 LAN IP 是否被 hairpin 阻止
# 如果是，说明之前"局域网不通"是测试方法的假阴性，不能代表别的电脑也连不上

Write-Host "=== 测试方法 ==="
Write-Host "在 0.0.0.0:18081 起一个纯 Windows 监听，然后从同一台机器连 <你的局域网IP>:18081"
Write-Host ""

$lanIp = '<你的局域网IP>'
$port = 18081

try {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port)
    $listener.Start(5)
    Write-Host "[1] listener started on 0.0.0.0:$port" -ForegroundColor Green
} catch {
    Write-Host "[1] cannot bind: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# 后台接受一个连接
$acceptJob = Start-ThreadJob -ArgumentList $listener -ScriptBlock {
    param($l)
    try {
        $c = $l.AcceptTcpClient()
        $c.Close()
        return 'accepted'
    } catch { return 'error' }
}

Start-Sleep -Milliseconds 300

# 从本机连自己的 LAN IP
try {
    $c = New-Object System.Net.Sockets.TcpClient
    $c.Connect($lanIp, $port)
    Write-Host "[2] 本机 -> ${lanIp}:${port}  连接成功" -ForegroundColor Green
    Write-Host "    => hairpin 正常，说明之前 18080 的不通是真的不通" -ForegroundColor Yellow
    $c.Close()
} catch {
    Write-Host "[2] 本机 -> ${lanIp}:${port}  连接失败" -ForegroundColor Red
    Write-Host "    => hairpin 被阻止，说明之前 18080 的测试是假阴性！" -ForegroundColor Green
    Write-Host "    => 别的电脑很可能能连上" -ForegroundColor Green
}

Start-Sleep -Milliseconds 300
$listener.Stop()
try { Receive-Job $acceptJob -ErrorAction SilentlyContinue | Out-Null } catch {}
Remove-Job $acceptJob -Force -ErrorAction SilentlyContinue
Write-Host ""
Write-Host "=== 测试结束 ==="
.InterfaceAlias -notmatch 'Loopback|WSL|vEthernet' -and # 验证：Windows 本机连自己的 LAN IP 是否被 hairpin 阻止
# 如果是，说明之前"局域网不通"是测试方法的假阴性，不能代表别的电脑也连不上

Write-Host "=== 测试方法 ==="
Write-Host "在 0.0.0.0:18081 起一个纯 Windows 监听，然后从同一台机器连 <你的局域网IP>:18081"
Write-Host ""

$lanIp = '<你的局域网IP>'
$port = 18081

try {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port)
    $listener.Start(5)
    Write-Host "[1] listener started on 0.0.0.0:$port" -ForegroundColor Green
} catch {
    Write-Host "[1] cannot bind: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# 后台接受一个连接
$acceptJob = Start-ThreadJob -ArgumentList $listener -ScriptBlock {
    param($l)
    try {
        $c = $l.AcceptTcpClient()
        $c.Close()
        return 'accepted'
    } catch { return 'error' }
}

Start-Sleep -Milliseconds 300

# 从本机连自己的 LAN IP
try {
    $c = New-Object System.Net.Sockets.TcpClient
    $c.Connect($lanIp, $port)
    Write-Host "[2] 本机 -> ${lanIp}:${port}  连接成功" -ForegroundColor Green
    Write-Host "    => hairpin 正常，说明之前 18080 的不通是真的不通" -ForegroundColor Yellow
    $c.Close()
} catch {
    Write-Host "[2] 本机 -> ${lanIp}:${port}  连接失败" -ForegroundColor Red
    Write-Host "    => hairpin 被阻止，说明之前 18080 的测试是假阴性！" -ForegroundColor Green
    Write-Host "    => 别的电脑很可能能连上" -ForegroundColor Green
}

Start-Sleep -Milliseconds 300
$listener.Stop()
try { Receive-Job $acceptJob -ErrorAction SilentlyContinue | Out-Null } catch {}
Remove-Job $acceptJob -Force -ErrorAction SilentlyContinue
Write-Host ""
Write-Host "=== 测试结束 ==="
.IPAddress -match '^192\.168\.' } | Select-Object -First 1).IPAddress }
$port = 18081

try {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port)
    $listener.Start(5)
    Write-Host "[1] listener started on 0.0.0.0:$port" -ForegroundColor Green
} catch {
    Write-Host "[1] cannot bind: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# 后台接受一个连接
$acceptJob = Start-ThreadJob -ArgumentList $listener -ScriptBlock {
    param($l)
    try {
        $c = $l.AcceptTcpClient()
        $c.Close()
        return 'accepted'
    } catch { return 'error' }
}

Start-Sleep -Milliseconds 300

# 从本机连自己的 LAN IP
try {
    $c = New-Object System.Net.Sockets.TcpClient
    $c.Connect($lanIp, $port)
    Write-Host "[2] 本机 -> ${lanIp}:${port}  连接成功" -ForegroundColor Green
    Write-Host "    => hairpin 正常，说明之前 18080 的不通是真的不通" -ForegroundColor Yellow
    $c.Close()
} catch {
    Write-Host "[2] 本机 -> ${lanIp}:${port}  连接失败" -ForegroundColor Red
    Write-Host "    => hairpin 被阻止，说明之前 18080 的测试是假阴性！" -ForegroundColor Green
    Write-Host "    => 别的电脑很可能能连上" -ForegroundColor Green
}

Start-Sleep -Milliseconds 300
$listener.Stop()
try { Receive-Job $acceptJob -ErrorAction SilentlyContinue | Out-Null } catch {}
Remove-Job $acceptJob -Force -ErrorAction SilentlyContinue
Write-Host ""
Write-Host "=== 测试结束 ==="

