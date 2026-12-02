# Label Studio 常驻守护 v3（2026-11-30 修复版）
#
# 关键教训：
#   v1/v2 用 Invoke-WebRequest 探测，被环境中失效的代理(127.0.0.1:65532)干扰，
#   导致服务明明活着却一直判成 DOWN，进而反复重启容器 —— 自己把自己搞挂。
#   改成 TcpClient 直连，完全绕开代理。
#
# 用法：powershell -ExecutionPolicy Bypass -File "ls-daemon.ps1"

$ErrorActionPreference = 'Continue'
$LOG   = Join-Path $PSScriptRoot 'ls-daemon.log'
$PORT  = 18080
$HOSTA = '127.0.0.1'

function Write-Log($msg) {
    Add-Content -Path $LOG -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $msg" -Encoding UTF8
}

# --- 用 TcpClient 直连判断服务是否活着（绕开代理）---
function Test-LabelStudio {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $c.Connect($HOSTA, $PORT)
        $s = $c.GetStream()
        $req = "GET /user/login/ HTTP/1.1`r`nHost: ${HOSTA}:${PORT}`r`nConnection: close`r`n`r`n"
        $b = [Text.Encoding]::ASCII.GetBytes($req)
        $s.Write($b, 0, $b.Length); $s.Flush()
        $sr = New-Object System.IO.StreamReader($s)
        $resp = $sr.ReadToEnd()
        $c.Close()
        return ($resp -match '^HTTP/1\.[01] (200|302)')
    } catch {
        return $false
    }
}

# --- 持有 WSL 会话，防止虚拟机被回收 ---
function Start-Holder {
    $null = Start-Process -FilePath 'wsl.exe' `
        -ArgumentList '-d','Ubuntu','--','sleep','86400' `
        -WindowStyle Hidden -PassThru
    Write-Log "启动 WSL 常驻会话"
}
function Test-Holder {
    $h = Get-CimInstance Win32_Process -Filter "Name='wsl.exe'" -ErrorAction SilentlyContinue |
         Where-Object { $_.CommandLine -like '*sleep 86400*' }
    return [bool]$h
}

Write-Log "=== daemon v3 启动（TcpClient 探测，绕开代理）==="

if (-not (Test-Holder)) { Start-Holder; Start-Sleep -Seconds 4 }

$downStreak = 0
while ($true) {
    if (Test-LabelStudio) {
        if ($downStreak -gt 0) { Write-Log "服务已恢复" }
        $downStreak = 0
    } else {
        $downStreak++
        Write-Log "服务不可达 (连续 $downStreak 次)"

        if (-not (Test-Holder)) { Write-Log "  holder 丢失，重建"; Start-Holder; Start-Sleep -Seconds 3 }

        $cs = (wsl -d Ubuntu -- docker inspect -f '{{.State.Running}}' label-studio 2>&1) -join ''
        if ($cs -notmatch 'true') {
            Write-Log "  容器未运行，拉起"
            wsl -d Ubuntu -- docker start label-studio 2>&1 | Out-Null
            Start-Sleep -Seconds 20
        } else {
            Write-Log "  容器显示 running 但端口不通，等待自愈"
            Start-Sleep -Seconds 20
        }
    }
    Start-Sleep -Seconds 15
}
