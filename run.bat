@echo off
setlocal EnableExtensions
title OpenLoad - Beta
cd /d "%~dp0"
echo.
echo  =========================================
echo             OPENLOAD - BETA 0.2.0
echo  =========================================
echo.
echo [UPDATE] Check GitHub for updates?
choice /C YN /N /M "Download and install updates? [Y/N] "
if errorlevel 2 goto skip_update
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0updater.ps1"
if errorlevel 1 echo [WARN] Update did not complete. Starting the installed version.
:skip_update
if not exist ".venv\Scripts\python.exe" (
  echo [SETUP] Creating Python environment...
  py -3 -m venv .venv
  if errorlevel 1 (echo [ERROR] Install Python 3.11+ and enable Add Python to PATH.& pause& exit /b 1)
)
echo [SETUP] Installing dependencies...
".venv\Scripts\python.exe" -m pip install --upgrade pip
".venv\Scripts\python.exe" -m pip install -r requirements.txt
if errorlevel 1 (echo [ERROR] Dependency installation failed.& pause& exit /b 1)
echo.
echo [OPENLOAD] Starting server...
echo [LOCAL] http://127.0.0.1:8000
for /f "delims=" %%H in ('hostname') do set HOSTNAME=%%H
echo [NETWORK] http://%HOSTNAME%:8000
echo Keep this window open while using OpenLoad.
".venv\Scripts\python.exe" app.py
echo [OPENLOAD] Server stopped.
pause
exit /b 0
