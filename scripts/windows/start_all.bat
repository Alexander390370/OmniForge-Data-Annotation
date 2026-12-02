@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
title OmniForge Annotation System Launcher

echo ============================================================
echo   OmniForge Data Annotation System - Launcher
echo ============================================================
echo.

set "HERE=%~dp0"
set "PROBE=%HERE%probe.ps1"

REM ---------- 1. check WSL ----------
echo [1/7] Checking WSL ...
wsl -l -q >nul 2>&1
if errorlevel 1 (
    echo   [X] WSL not available
    goto :error
)
echo   [OK] WSL available

REM ---------- 2. start Windows Ollama ----------
echo.
echo [2/7] Starting Windows Ollama ...
tasklist /FI "IMAGENAME eq ollama.exe" 2>nul | find /I "ollama.exe" >nul
if errorlevel 1 (
    echo   launching ollama serve ...
    start "" /B "%LOCALAPPDATA%\Programs\Ollama\ollama.exe" serve
    ping -n 8 127.0.0.1 >nul
) else (
    echo   [OK] Ollama already running
)

REM probe Ollama with raw TCP so a stale http_proxy cannot break it
powershell -NoProfile -Command "try{$c=New-Object Net.Sockets.TcpClient;$c.Connect('127.0.0.1',11434);$c.Close();exit 0}catch{exit 1}"
if errorlevel 1 (
    echo   [X] Ollama port 11434 not reachable
    goto :error
)
echo   [OK] Ollama reachable

REM ---------- 3. hold WSL VM alive (must be BEFORE container work) ----------
echo.
echo [3/7] Holding WSL VM alive ...
powershell -NoProfile -Command "$e = Get-CimInstance Win32_Process -Filter \"Name='wsl.exe'\" | Where-Object { $_.CommandLine -like '*sleep 86400*' }; if ($e) { Write-Host ('  [OK] holder already running PID=' + ($e.ProcessId -join ',')) } else { $p = Start-Process -FilePath 'wsl.exe' -ArgumentList '-d','Ubuntu','--','sleep','86400' -WindowStyle Hidden -PassThru; Write-Host ('  [OK] holder started PID=' + $p.Id) }"
ping -n 5 127.0.0.1 >nul

REM ---------- 4. ensure Label Studio container ----------
echo.
echo [4/7] Ensuring Label Studio container ...
set "STATE="
for /f "delims=" %%i in ('wsl -d Ubuntu -- docker inspect -f "{{.State.Running}}" label-studio 2^>nul') do set STATE=%%i
if "!STATE!"=="true" (
    echo   [OK] Container already running
) else (
    if "!STATE!"=="false" (
        echo   container exists but stopped, starting ...
        wsl -d Ubuntu -- docker start label-studio >nul 2>&1
    ) else (
        echo   container not found, creating on port 18082 ...
        wsl -d Ubuntu -- docker run -d --name label-studio -p 18082:8080 ^
            -v /home/alxai/label_studio_data:/label-studio/data ^
            heartexlabs/label-studio:latest >nul
        if errorlevel 1 (
            echo   [X] Container create failed
            echo       try: wsl -d Ubuntu -- sudo service docker start
            goto :error
        )
    )
)

REM ---------- 4b. verify port forward (netsh portproxy, kernel-level) ----------
REM WSL containers have no listening socket on Windows. Instead of a user-mode
REM forwarder (slow: 8s/timeout), we use netsh portproxy which runs in kernel.
REM Rules are stored in registry, so they survive reboots - just verify here.
echo.
echo [4b] Checking port forward rules ...
powershell -NoProfile -Command "$r = netsh interface portproxy show v4tov4 2>$null | Select-String '18080'; if ($r) { Write-Host ('  [OK] ' + @($r).Count + ' forward rule(s) present') } else { Write-Host '  [WARN] no 18080 forward rule - run 2-ZEROTIER-setup.bat as admin' }"

REM ---------- 5. start daemon (self-healing) ----------
echo.
echo [5/7] Starting watchdog daemon ...
powershell -NoProfile -Command "$e = Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" | Where-Object { $_.CommandLine -like '*ls-daemon.ps1*' }; if ($e) { Write-Host '  [OK] daemon already running' } else { Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-File','%HERE%ls-daemon.ps1' | Out-Null; Write-Host '  [OK] daemon started' }"

REM ---------- 6. wait for HTTP ready (raw TCP probe, 120s) ----------
echo.
echo [6/7] Waiting for Label Studio (max 120s) ...
set /a TRY=0
:wait_ls
set /a TRY+=1
powershell -NoProfile -ExecutionPolicy Bypass -File "%PROBE%" >nul 2>&1
if not errorlevel 1 goto :ls_ready
if !TRY! GEQ 120 (
    echo   [X] Not ready in 120s, last 20 log lines:
    wsl -d Ubuntu -- docker logs --tail 20 label-studio
    goto :error
)
ping -n 2 127.0.0.1 >nul
goto :wait_ls

:ls_ready
echo   [OK] Label Studio ready (took about !TRY!s)

REM ---------- done ----------
echo.
echo   ------------------------------------------------------------
echo     Local     : http://localhost:18080
powershell -NoProfile -Command "Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceAlias -like '*ZeroTier*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { Write-Host ('    ZeroTier  : http://' + $_.IPAddress + ':18080') }"
for /f "delims=" %%i in ('powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%_getip.ps1"') do set LANIP=%%i
echo     LAN (WiFi): http://!LANIP!:18080
echo   ------------------------------------------------------------
echo.
echo   AI pre-annotation backends (mutually exclusive, one GPU):
echo     switch-backend.ps1 text    -^> Qwopus3.5-4B  :8400
echo     switch-backend.ps1 image   -^> yolo26m        :9091
echo     switch-backend.ps1 audio   -^> whisper-large  :9092
echo     switch-backend.ps1 status  -^> show current state
echo.
echo   To stop everything: run stop_all_fixed.bat
echo.

echo [7/7] Done - both Local and LAN are live now.
start "" http://localhost:18080
echo Browser opened. Window can be closed.
ping -n 6 127.0.0.1 >nul
goto :eof

:error
echo.
echo ============================================================
echo   Startup failed.
echo ============================================================
pause
exit /b 1
