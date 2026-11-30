@echo off
title Create DocScope Desktop Shortcut
color 0A
echo ===================================================================
echo        Creating Desktop Shortcut for DocScope Enterprise...
echo ===================================================================
echo.

set SCRIPT_DIR=%~dp0
set VBS_TARGET=%SCRIPT_DIR%DocScope-Start-Silent.vbs
set DESKTOP_DIR=%USERPROFILE%\Desktop
set SHORTCUT_PATH=%DESKTOP_DIR%\DocScope Enterprise.lnk

powershell -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('%SHORTCUT_PATH%'); $s.TargetPath = 'wscript.exe'; $s.Arguments = '\"%VBS_TARGET%\"'; $s.WorkingDirectory = '%SCRIPT_DIR%'; $s.Description = 'DocScope Air-Gapped AI Document Intelligence'; $s.Save()"

if exist "%SHORTCUT_PATH%" (
    echo [OK] Shortcut created successfully on your Windows Desktop!
    echo Look for "DocScope Enterprise" on your desktop.
) else (
    echo [!] Could not create shortcut automatically. You can double-click "DocScope-Start.bat" directly.
)

echo.
pause
exit
