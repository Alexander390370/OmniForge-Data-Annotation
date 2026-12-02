@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
title AI Backend Manager

if not "%~1"=="" (
    set "ACTION=%~1"
    goto :run
)

:menu
cls
echo ============================================================
echo   AI Backend Manager
echo ============================================================
echo.
echo   [1] text    - Qwopus3.5-4B  (:8400)   exclusive, 6.6GB
echo   [2] vision  - yolo26m + whisper (:9091 + :9092)  coexist
echo   [3] all     - try everything (may OOM)
echo   [4] stop    - stop all backends
echo   [5] status  - show current status
echo   [0] exit
echo.
set "ACTION="
set /p CHOICE="Choose [0-5]: "
if "%CHOICE%"=="1" set "ACTION=text"
if "%CHOICE%"=="2" set "ACTION=vision"
if "%CHOICE%"=="3" set "ACTION=all"
if "%CHOICE%"=="4" set "ACTION=stop"
if "%CHOICE%"=="5" set "ACTION=status"
if "%CHOICE%"=="0" exit /b 0
if not defined ACTION goto :menu

:run
echo.
echo ------------------------------------------------------------
wsl.exe -d Ubuntu -- bash /home/alxai/ai-manager.sh %ACTION%
echo ------------------------------------------------------------
echo.
if "%~1"=="" (
    echo Press any key to return to menu...
    pause >nul
    goto :menu
)
