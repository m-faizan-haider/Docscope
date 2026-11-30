@echo off
title Stop DocScope
color 0c
cls

echo ==================================================================
echo   Stopping DocScope Services...
echo ==================================================================
echo.

cd /d "%~dp0"

echo Stopping containers...
docker compose -f docscope\docker-compose.yml stop

echo Stopping web server on port 3000...
for /f "tokens=5" %%a in ('netstat -aon ^| findstr :3000 ^| findstr LISTENING') do taskkill /f /pid %%a >nul 2>&1

echo.
echo [OK] All DocScope services stopped cleanly.
pause
