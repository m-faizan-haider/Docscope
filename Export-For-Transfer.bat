@echo off
setlocal EnableDelayedExpansion
title DocScope - Export Data & Models for Transfer

echo ===================================================================
echo   DocScope Enterprise - Export Data, Users ^& Models for Transfer
echo ===================================================================
echo.
echo This exports your database, university documents, embeddings, and
echo Ollama AI models into "%~dp0transfer_bundle\" so you can copy the
echo folder to Mubeen's laptop without re-uploading or re-downloading!
echo.

docker info >nul 2>&1
if errorlevel 1 (
    echo [!] Docker Desktop is not running. Start Docker Desktop first.
    pause
    exit /b 1
)

set "BUNDLE=%~dp0transfer_bundle"
if not exist "%BUNDLE%" mkdir "%BUNDLE%"

echo [1/3] Stopping DocScope containers safely for a clean backup...
cd /d "%~dp0docscope"
docker compose stop

echo.
echo [2/3] Copying docscope\.env...
if exist "%~dp0docscope\.env" (
    copy /Y "%~dp0docscope\.env" "%BUNDLE%\.env" >nul
    echo [OK] Copied .env
) else (
    echo [WARN] docscope\.env not found!
)

echo.
echo [3/3] Exporting Docker volumes (this may take 1-2 minutes)...
for %%V in (docscope_pgdata docscope_chromadata docscope_uploads docscope_ollama_models) do (
    echo   Exporting %%V...
    docker run --rm -v %%V:/data -v "%BUNDLE%":/backup alpine tar czf /backup/%%V.tar.gz -C /data .
    if errorlevel 1 (
        echo [!] Failed to export %%V
    ) else (
        echo   [OK] %%V.tar.gz created
    )
)

echo.
echo ===================================================================
echo   EXPORT COMPLETE!
echo   Bundle folder: %BUNDLE%
echo.
echo   Copy the DocScope folder (including transfer_bundle\) to Mubeen's
echo   laptop, run Import-On-New-Laptop.bat once, then DocScope-Start.bat.
echo ===================================================================
pause
endlocal
