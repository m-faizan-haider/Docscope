@echo off
setlocal EnableDelayedExpansion
title DocScope - Import Data & Models on New Laptop

echo ===================================================================
echo   DocScope Enterprise - Import Data, Users ^& Models on New Laptop
echo ===================================================================
echo.

docker info >nul 2>&1
if errorlevel 1 (
    echo [!] Docker Desktop is not running. Start Docker Desktop first.
    pause
    exit /b 1
)

set "BUNDLE=%~dp0transfer_bundle"
if not exist "%BUNDLE%" (
    echo [!] transfer_bundle\ folder not found next to this script!
    echo     Run Export-For-Transfer.bat on the source laptop first.
    pause
    exit /b 1
)

echo [1/2] Restoring docscope\.env...
if exist "%BUNDLE%\.env" (
    copy /Y "%BUNDLE%\.env" "%~dp0docscope\.env" >nul
    echo [OK] Restored docscope\.env
) else (
    echo [WARN] %BUNDLE%\.env not found; DocScope-Start.bat will use .env.example.
)

echo.
echo [2/2] Importing Docker volumes...
for %%V in (docscope_pgdata docscope_chromadata docscope_uploads docscope_ollama_models) do (
    if exist "%BUNDLE%\%%V.tar.gz" (
        echo   Importing %%V...
        docker volume create %%V >nul
        docker run --rm -v %%V:/data -v "%BUNDLE%":/backup alpine sh -c "rm -rf /data/* /data/.[!.]* /data/..?* 2>/dev/null; tar xzf /backup/%%V.tar.gz -C /data"
        if errorlevel 1 (
            echo [!] Failed to import %%V
        ) else (
            echo   [OK] %%V restored
        )
    ) else (
        echo [WARN] Missing %BUNDLE%\%%V.tar.gz - skipping.
    )
)

echo.
echo ===================================================================
echo   IMPORT COMPLETE!
echo   Double-click DocScope-Start.bat now to launch DocScope.
echo ===================================================================
pause
endlocal
