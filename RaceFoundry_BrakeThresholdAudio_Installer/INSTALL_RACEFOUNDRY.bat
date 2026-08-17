@echo off
setlocal
cd /d "%~dp0"
title RaceFoundry Brake Threshold Audio Installer

echo ============================================================
echo   RACEFOUNDRY BRAKE THRESHOLD AUDIO
echo ============================================================
echo.
echo Launching installer...
echo.

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Installer.ps1"

echo.
echo Installer closed.
pause
