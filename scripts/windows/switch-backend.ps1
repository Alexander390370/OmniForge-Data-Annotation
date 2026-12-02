# AI 后端切换（统一入口）
# 用法: switch-backend.ps1 text|vision|all|stop|status

param(
    [Parameter(Position = 0)]
    [string]$Action = 'status'
)

$ErrorActionPreference = 'Continue'

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   AI Backend Manager" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# 直接调 WSL 里的 ai-manager.sh
$result = & wsl.exe -d Ubuntu -- bash /home/alxai/ai-manager.sh $Action 2>&1 |
    Where-Object { $_ -notmatch 'Failed to translate' }

$result | ForEach-Object {
    $line = $_
    if ($line -match 'RUNNING|ready|OK') {
        Write-Host $line -ForegroundColor Green
    } elseif ($line -match 'FAIL|TIMEOUT|stopped|error') {
        Write-Host $line -ForegroundColor DarkGray
    } elseif ($line -match '^\[|===') {
        Write-Host $line -ForegroundColor Cyan
    } else {
        Write-Host $line
    }
}

Write-Host ""
if ($Action -eq 'status') {
    Write-Host "  Commands:" -ForegroundColor DarkGray
    Write-Host "    .\switch-backend.ps1 text     # Qwopus3.5-4B (:8400) 独占" -ForegroundColor DarkGray
    Write-Host "    .\switch-backend.ps1 vision   # yolo26m + whisper 共存" -ForegroundColor DarkGray
    Write-Host "    .\switch-backend.ps1 stop     # 全停" -ForegroundColor DarkGray
    Write-Host ""
}
