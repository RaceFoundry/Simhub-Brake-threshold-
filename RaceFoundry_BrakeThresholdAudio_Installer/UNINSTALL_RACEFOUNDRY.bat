@echo off
setlocal
cd /d "%~dp0"
title RaceFoundry Brake Threshold Audio Uninstaller

echo ============================================================
echo   RACEFOUNDRY BRAKE THRESHOLD AUDIO - UNINSTALL
echo ============================================================
echo.

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Uninstaller.ps1"

echo.
pause
