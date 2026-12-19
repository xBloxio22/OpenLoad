@echo off
setlocal EnableExtensions
title OpenLoad - Beta
cd /d "%~dp0"
echo.
echo  =========================================
echo             OPENLOAD - BETA 0.2.0
echo  =========================================
echo.
if exist ".git" (
  echo [UPDATE] Check GitHub for updates?
  choice /C YN /N /M "Download and install updates? [Y/N] "
  if errorlevel 2 goto skip_update
  call :update
)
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
:update
where git >nul 2>nul || (echo [WARN] Git is missing. Skipping updates.& exit /b 0)
if not exist backups mkdir backups
powershell -NoProfile -ExecutionPolicy Bypass -Command "$stamp=Get-Date -Format yyyyMMdd-HHmmss; $files=Get-ChildItem -Force | Where-Object { $_.Name -notin @('.git','.venv','backups','downloads','data','__pycache__') }; Compress-Archive -Path $files.FullName -DestinationPath ('backups\OpenLoad-'+$stamp+'.zip') -Force"
git fetch origin || (echo [WARN] Fetch failed; continuing with installed version.& exit /b 0)
for /f "delims=" %%C in ('git rev-parse HEAD') do set CURRENT=%%C
for /f "delims=" %%C in ('git rev-parse origin/main') do set REMOTE=%%C
if not defined REMOTE exit /b 0
if /I "%CURRENT%"=="%REMOTE%" (echo [UPDATE] Already up to date.& exit /b 0)
for /f "delims=" %%S in ('git status --porcelain') do (echo [WARN] Local edits detected. Update skipped.& exit /b 0)
git pull --ff-only
if errorlevel 1 echo [WARN] Update failed. Backup is in backups.
exit /b 0
