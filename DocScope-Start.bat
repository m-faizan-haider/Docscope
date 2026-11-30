@echo off
title DocScope Enterprise - Sovereign Intelligence
color 0B
echo ===================================================================
echo             DOCSCOPE SOVEREIGN DOCUMENT INTELLIGENCE
echo                Air-Gapped Enterprise Edition
echo ===================================================================
echo.
echo [1/3] Verifying background Docker services...

REM Check if docker command exists on this computer
where docker >nul 2>&1
if %ERRORLEVEL% NEQ 0 goto NO_DOCKER

REM Check if Docker daemon is running
docker info >nul 2>&1
if %ERRORLEVEL% EQU 0 goto DOCKER_READY

echo [*] Docker service is stopped. Starting Docker Desktop daemon...
if exist "C:\Program Files\Docker\Docker\Docker Desktop.exe" (
    start "" "C:\Program Files\Docker\Docker\Docker Desktop.exe"
)
echo [*] Waiting for Docker engine to initialize...
set RETRIES=0

:WAIT_DOCKER
timeout /t 3 /nobreak >nul
docker info >nul 2>&1
if %ERRORLEVEL% EQU 0 goto DOCKER_READY
set /a RETRIES+=1
if %RETRIES% GEQ 25 goto DOCKER_TIMEOUT
goto WAIT_DOCKER

:DOCKER_TIMEOUT
echo.
echo ===================================================================
echo   [!] Docker engine took too long to start.
echo   Please open Docker Desktop from your Start menu and try again.
echo ===================================================================
echo.
pause
exit /b 1

:NO_DOCKER
echo.
echo ===================================================================
echo   [!] DOCKER DESKTOP NOT DETECTED ON THIS COMPUTER
echo ===================================================================
echo   DocScope requires Docker Desktop to run its air-gapped databases.
echo   Opening official free Docker Desktop download in your browser...
echo.
start "" "https://docs.docker.com/desktop/setup/install/windows-install/"
echo   Please install Docker Desktop, restart your computer,
echo   and double-click DocScope-Start.bat again.
echo ===================================================================
echo.
pause
exit /b 1

:DOCKER_READY
echo [OK] Docker engine is active and ready.
echo.
echo [2/3] Initializing DocScope AI vector vaults and database...
cd /d "%~dp0docscope"
docker compose up -d

echo.
echo [3/3] Starting DocScope Web Portal...
netstat -ano | find "3000" | find "LISTENING" >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    start "DocScope Web" /MIN python "%~dp0docscope\frontend\serve.py"
    timeout /t 2 /nobreak >nul
)

start "" "http://localhost:3000"

echo.
echo ===================================================================
echo   SUCCESS! DocScope is now running securely.
echo   Web Portal URL: http://localhost:3000
echo   API Health URL: http://localhost:8080
echo.
echo   Sign in using your configured administrator or owner account.
echo.
echo   To stop DocScope when done, simply run "DocScope-Stop.bat".
echo ===================================================================
echo.
pause
exit
