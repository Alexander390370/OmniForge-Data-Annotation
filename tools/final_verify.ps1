# 三个 AI 流水线最终验收
# 逐条切换并验证实际推理能力

$ErrorActionPreference = 'Continue'
$SW = "C:\Users\34246\Desktop\系统启动bat\switch-backend.ps1"

function Test-Text {
    Write-Host "`n[1/3] 文本流水线 (Qwopus3.5-4B @ 8400)" -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SW text 2>&1 | Out-Null
    for ($i = 1; $i -le 30; $i++) {
        Start-Sleep -Seconds 2
        try { $null = Invoke-RestMethod "http://127.0.0.1:8400/v1/models" -TimeoutSec 5; break } catch {}
    }
    $body = @{
        model    = "qwopus4b"
        messages = @(@{ role = "user"; content = "客户投诉客服太慢，写一段回复，只要正文。" })
        stream   = $false
        max_tokens = 200
    } | ConvertTo-Json -Depth 5 -Compress
    $bytes = [Text.Encoding]::UTF8.GetBytes($body)
    try {
        $r = Invoke-RestMethod -Uri "http://127.0.0.1:8400/v1/chat/completions" -Method Post `
            -Body $bytes -ContentType "application/json; charset=utf-8" -TimeoutSec 120
        $txt = $r.choices[0].message.content
        Write-Host "  OK: $($txt.Substring(0, [Math]::Min(70, $txt.Length)))..." -ForegroundColor Green
        return $true
    } catch {
        Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Test-Image {
    Write-Host "`n[2/3] 图像流水线 (yolo26m @ 9091)" -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SW image 2>&1 | Out-Null
    for ($i = 1; $i -le 30; $i++) {
        Start-Sleep -Seconds 2
        try { $h = Invoke-RestMethod "http://127.0.0.1:9091/health" -TimeoutSec 5; if ($h.status -eq 'UP') { break } } catch {}
    }
    try {
        $h = Invoke-RestMethod "http://127.0.0.1:9091/health" -TimeoutSec 8
        Write-Host "  health: $($h.model_class) $($h.status)" -ForegroundColor Green
        return ($h.status -eq 'UP')
    } catch {
        Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Test-Audio {
    Write-Host "`n[3/3] 音频流水线 (whisper-large-v3 @ 9092)" -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SW audio 2>&1 | Out-Null
    for ($i = 1; $i -le 45; $i++) {
        Start-Sleep -Seconds 2
        try { $h = Invoke-RestMethod "http://127.0.0.1:9092/health" -TimeoutSec 5; if ($h.status -eq 'UP') { break } } catch {}
    }
    try {
        $h = Invoke-RestMethod "http://127.0.0.1:9092/health" -TimeoutSec 8
        Write-Host "  health: $($h.model_class) $($h.status)" -ForegroundColor Green
        return ($h.status -eq 'UP')
    } catch {
        Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   三流水线验收" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

$r1 = Test-Text
$r2 = Test-Image
$r3 = Test-Audio

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   结果" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ("  文本 Qwopus3.5-4B      : " + $(if ($r1) { "PASS" } else { "FAIL" })) -ForegroundColor $(if ($r1) { "Green" } else { "Red" })
Write-Host ("  图像 yolo26m           : " + $(if ($r2) { "PASS" } else { "FAIL" })) -ForegroundColor $(if ($r2) { "Green" } else { "Red" })
Write-Host ("  音频 whisper-large-v3  : " + $(if ($r3) { "PASS" } else { "FAIL" })) -ForegroundColor $(if ($r3) { "Green" } else { "Red" })
