@echo off
chcp 65001 >nul
setlocal
title OmniForge - Stop

echo ============================================================
echo   OmniForge - Stop
echo ============================================================
echo.

set "HERE=%~dp0"

echo [1/3] Stopping AI backends and WSL holder ...
wsl.exe -d Ubuntu -- bash /home/alxai/ai-manager.sh stop >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%_stop-helpers.ps1"

echo.
echo [2/3] Stopping Label Studio container ...
wsl.exe -d Ubuntu -- docker stop label-studio >nul 2>&1
echo   done

echo.
echo [3/3] Releasing WSL keepalive ...
powershell -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='wsl.exe'\" | Where-Object { $_.CommandLine -like '*sleep 86400*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }" 2>nul
echo   done

echo.
echo ============================================================
echo   All stopped.
echo ============================================================
ping -n 4 127.0.0.1 >nul
