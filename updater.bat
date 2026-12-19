@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist "updater.ps1" (echo [ERROR] updater.ps1 is missing.& pause& exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0updater.ps1"
if errorlevel 1 (echo [ERROR] Update failed. See message above.& pause& exit /b 1)
echo [SUCCESS] OpenLoad is up to date.
pause
