# 手动验证：wsl sleep 到底能不能顶住容器
Write-Host "=== 1. 起 holder ==="
$h = Start-Process -FilePath 'wsl.exe' -ArgumentList @('-d','Ubuntu','--','sleep','86400') -WindowStyle Hidden -PassThru
Write-Host "holder PID=$($h.Id)"

Start-Sleep -Seconds 5
Write-Host "=== 2. holder 是否存活 ==="
if (Get-Process -Id $h.Id -ErrorAction SilentlyContinue) { Write-Host "存活" } else { Write-Host "已退出 ExitCode=$($h.ExitCode)" }

Write-Host "=== 3. 拉容器 ==="
wsl -d Ubuntu -- docker start label-studio 2>&1 | Out-Null

Write-Host "=== 4. 每秒检查 60 秒 ==="
for ($i = 1; $i -le 60; $i++) {
    Start-Sleep -Seconds 1
    $alive = [bool](Get-Process -Id $h.Id -ErrorAction SilentlyContinue)
    if ($i % 10 -eq 0) {
        try {
            $r = Invoke-WebRequest 'http://localhost:18080/' -TimeoutSec 3 -UseBasicParsing
            $code = $r.StatusCode
        } catch { $code = "ERR" }
        Write-Host "T+${i}s holder=$alive http=$code"
    }
    if (-not $alive) { Write-Host "holder 在 T+${i}s 退出"; break }
}
Write-Host "=== 完成 ==="
