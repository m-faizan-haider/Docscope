@echo off
setlocal EnableDelayedExpansion

title DocScope One-Click Launcher
echo ============================================================
echo   DocScope Enterprise - One-Click Launcher (Web + Mobile)
echo ============================================================
echo.

set "ROOT_DIR=D:\DocScope_Module1_v2"
set "COMPOSE_FILE=%ROOT_DIR%\docscope\docker-compose.yml"
set "FRONTEND_DIR=%ROOT_DIR%\docscope\frontend"
set "APK_PATH=%ROOT_DIR%\docscope_flutter\docscope_flutter\build\app\outputs\flutter-apk\app-release.apk"
set "APP_ID=com.example.docscope"

:: 1. Ensure Docker Desktop + backend containers are running
echo [1/4] Checking Docker backend...
docker info >nul 2>&1
if errorlevel 1 (
    echo Starting Docker Desktop...
    start "" "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    :wait_docker
    timeout /t 3 /nobreak >nul
    docker info >nul 2>&1
    if errorlevel 1 goto wait_docker
)
docker compose -f "%COMPOSE_FILE%" up -d
if errorlevel 1 (
    echo [WARN] docker compose up returned an error. Check Docker Desktop.
)

:: 2. Ensure web frontend server (port 3000) is running
echo.
echo [2/4] Checking Web Portal (http://localhost:3000)...
powershell -NoProfile -Command "try { $c = New-Object Net.Sockets.TcpClient('127.0.0.1', 3000); $c.Close(); exit 0 } catch { exit 1 }"
if errorlevel 1 (
    echo Starting serve.py on port 3000...
    start "DocScope Web Server (Port 3000)" /MIN cmd /c "cd /d %FRONTEND_DIR% && python serve.py"
    timeout /t 2 /nobreak >nul
) else (
    echo Web server is already running on port 3000.
)

:: 3. Open Web Portal in default browser
echo.
echo [3/4] Opening Web Portal in browser...
start "" "http://localhost:3000"

:: 4. Check for USB-connected Android phone (optional)
echo.
echo [4/4] Checking for connected Android phone...
set "ADB_EXE="
if exist "E:\downloads\Android\Sdk\platform-tools\adb.exe" set "ADB_EXE=E:\downloads\Android\Sdk\platform-tools\adb.exe"
if not defined ADB_EXE if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB_EXE=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined ADB_EXE (
    where adb >nul 2>&1 && set "ADB_EXE=adb"
)

if not defined ADB_EXE (
    echo [INFO] adb.exe not found - skipping phone setup. Browser is ready!
    goto done
)

"%ADB_EXE%" get-state 2>nul | findstr /i "device" >nul
if errorlevel 1 (
    echo [INFO] No Android phone connected via USB - Browser mode only!
    goto done
)

echo Phone detected! Setting up USB port forwarding (8080)...
"%ADB_EXE%" reverse tcp:8080 tcp:8080
"%ADB_EXE%" reverse tcp:3000 tcp:3000

"%ADB_EXE%" shell pm path %APP_ID% 2>nul | findstr /i "package:" >nul
if errorlevel 1 (
    if exist "%APK_PATH%" (
        echo Installing DocScope APK onto phone...
        "%ADB_EXE%" install -r "%APK_PATH%"
    ) else (
        echo [WARN] APK not found at %APK_PATH%
        goto done
    )
)

echo Launching DocScope app on phone...
"%ADB_EXE%" shell monkey -p %APP_ID% -c android.intent.category.LAUNCHER 1 >nul 2>&1
echo Phone app is ready! (Server Address: http://localhost:8080)

:done
echo.
echo ============================================================
echo   Ready! Web: http://localhost:3000  ^|  API: :8080
echo ============================================================
timeout /t 4 /nobreak >nul
endlocal
