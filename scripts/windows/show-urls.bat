@echo off
chcp 65001 >nul
title Show Access URLs

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0show-urls.ps1"

echo Press any key to close...
pause >nul
