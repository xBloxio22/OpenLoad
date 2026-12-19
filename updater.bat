@echo off
setlocal
title OpenLoad - Updater
cd /d "%~dp0"
if not exist ".git" (
  echo [ERROR] Clone the OpenLoad GitHub repository first.
  pause
  exit /b 1
)
where git >nul 2>nul || (echo [ERROR] Install Git for Windows first.& pause & exit /b 1)
if not exist "backups" mkdir backups
echo [OpenLoad] Creating backup...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$stamp=Get-Date -Format yyyyMMdd-HHmmss; $files=Get-ChildItem -Force | Where-Object { $_.Name -notin @('.git','.venv','backups','downloads','__pycache__') }; Compress-Archive -Path $files.FullName -DestinationPath ('backups\OpenLoad-'+$stamp+'.zip') -Force"
git fetch origin || (echo [ERROR] Fetch failed.& pause & exit /b 1)
git status --porcelain
for /f "delims=" %%S in ('git status --porcelain') do (
  echo [ERROR] Local changes detected. Commit or back them up before updating.
  pause
  exit /b 1
)
git pull --ff-only || (echo [ERROR] Update failed. Check your remote branch.& pause & exit /b 1)
for /f "delims=" %%C in ('git rev-parse HEAD') do >".openload.commit" echo %%C
echo [SUCCESS] OpenLoad is up to date.
pause
