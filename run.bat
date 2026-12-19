@echo off
setlocal EnableExtensions
title OpenLoad - Beta
cd /d "%~dp0"

echo.
echo  =========================================
echo             OPENLOAD - BETA
echo  =========================================
echo.

if not exist ".git" (
  echo [INFO] This folder is not a Git checkout.
  echo        The built-in updater works after you clone your GitHub repo.
) else (
  echo [UPDATE] Check GitHub for updates?
  choice /C YN /N /M "Download and install updates? [Y/N] "
  if errorlevel 2 goto :skip_update
  call :update
)
:skip_update

if not exist ".venv\Scripts\python.exe" (
  echo [SETUP] Creating Python environment...
  py -3 -m venv .venv
  if errorlevel 1 (
    echo [ERROR] Python 3 was not found. Install Python 3.11+ and enable Add Python to PATH.
    pause
    exit /b 1
  )
)
echo [SETUP] Installing/updating dependencies...
".venv\Scripts\python.exe" -m pip install --upgrade pip
".venv\Scripts\python.exe" -m pip install -r requirements.txt
if errorlevel 1 (
  echo [ERROR] Dependency installation failed.
  pause
  exit /b 1
)

echo.
echo [OPENLOAD] Starting server...
echo [LOCAL]  http://127.0.0.1:8000
for /f "delims=" %%H in ('hostname') do set HOSTNAME=%%H
echo [NETWORK] http://%HOSTNAME%:8000
echo [NETWORK] Find your IPv4 address with ipconfig if hostname does not work.
echo.
echo Keep this window open while using OpenLoad.
".venv\Scripts\python.exe" app.py
echo.
echo [OPENLOAD] Server stopped.
pause
exit /b 0

:update
where git >nul 2>nul
if errorlevel 1 (
  echo [WARN] Git is not installed; skipping updater.
  exit /b 0
)
for /f "delims=" %%C in ('git rev-parse HEAD 2^>nul') do set CURRENT_COMMIT=%%C
if not defined CURRENT_COMMIT (
  echo [WARN] Could not read current Git commit; skipping updater.
  exit /b 0
)
if not exist "backups" mkdir backups
echo [UPDATE] Creating backup...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$stamp=Get-Date -Format yyyyMMdd-HHmmss; $files=Get-ChildItem -Force | Where-Object { $_.Name -notin @('.git','.venv','backups','downloads','__pycache__') }; Compress-Archive -Path $files.FullName -DestinationPath ('backups\OpenLoad-'+$stamp+'.zip') -Force"
if errorlevel 1 echo [WARN] Backup could not be created; continuing only if Git can update.
git fetch origin
if errorlevel 1 (
  echo [WARN] Git fetch failed. Check your internet connection and remote.
  exit /b 0
)
for /f "delims=" %%C in ('git rev-parse origin/HEAD 2^>nul') do set REMOTE_COMMIT=%%C
if not defined REMOTE_COMMIT for /f "delims=" %%C in ('git rev-parse origin/main 2^>nul') do set REMOTE_COMMIT=%%C
if not defined REMOTE_COMMIT (
  echo [WARN] Could not identify the remote branch. Set origin/HEAD or use main.
  exit /b 0
)
if /I "%CURRENT_COMMIT%"=="%REMOTE_COMMIT%" (
  echo [UPDATE] Already up to date.
  exit /b 0
)
git status --porcelain
if not errorlevel 1 (
  for /f "delims=" %%S in ('git status --porcelain') do (
    echo [WARN] Local changes detected. Update skipped to protect your edits.
    exit /b 0
  )
)
git pull --ff-only
if errorlevel 1 (
  echo [WARN] Update failed. Your backup is in the backups folder.
  exit /b 0
)
for /f "delims=" %%C in ('git rev-parse HEAD') do >".openload.commit" echo %%C
echo [UPDATE] OpenLoad updated successfully.
exit /b 0
