@echo off
title DocScope - Sovereign AI Document Intelligence Platform
color 0b
cls

echo ==================================================================
echo   DocScope - Sovereign AI Document Intelligence Platform
echo   Khwaja Fareed UEIT - Final Year Project (100%% Offline Mode)
echo ==================================================================
echo.

cd /d "%~dp0"

echo [1/3] Starting backend database, vector store, and local AI...
docker compose -f docscope\docker-compose.yml up -d
if %errorlevel% neq 0 (
    echo [!] Error: Docker Desktop is not running. Please start Docker Desktop first.
    pause
    exit /b %errorlevel%
)

echo.
echo [2/3] Launching DocScope in your browser...
start http://localhost:3000

echo.
echo [3/3] Starting Unified Web and API Reverse Proxy...
echo.
python docscope\frontend\serve.py

pause
