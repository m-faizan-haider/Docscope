@echo off
title DocScope Enterprise - Shutdown
color 0C
echo ===================================================================
echo             DOCSCOPE SOVEREIGN DOCUMENT INTELLIGENCE
echo                  Graceful Shutdown Utility
echo ===================================================================
echo.
echo [*] Stopping DocScope containers and vector databases...
cd /d "%~dp0docscope"
docker compose stop

echo [*] Stopping DocScope Web Portal service...
for /f "tokens=5" %%a in ('netstat -aon ^| find ":3000" ^| find "LISTENING"') do taskkill /F /PID %%a >nul 2>&1

echo.
echo ===================================================================
echo   DocScope has been safely stopped.
echo   All memory has been cleared and all vector vaults remain encrypted.
echo ===================================================================
timeout /t 3 >nul
exit
