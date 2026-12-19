@echo off
setlocal
cd /d "%~dp0"
if not exist .git (echo [ERROR] Clone the GitHub repository first.& pause& exit /b 1)
where git >nul 2>nul || (echo [ERROR] Install Git for Windows.& pause& exit /b 1)
if not exist backups mkdir backups
powershell -NoProfile -ExecutionPolicy Bypass -Command "$stamp=Get-Date -Format yyyyMMdd-HHmmss; $files=Get-ChildItem -Force | Where-Object { $_.Name -notin @('.git','.venv','backups','downloads','data','__pycache__') }; Compress-Archive -Path $files.FullName -DestinationPath ('backups\OpenLoad-'+$stamp+'.zip') -Force"
git fetch origin || (echo [ERROR] Fetch failed.& pause& exit /b 1)
for /f "delims=" %%S in ('git status --porcelain') do (echo [ERROR] Local edits detected. Commit or back them up first.& pause& exit /b 1)
git pull --ff-only || (echo [ERROR] Update failed.& pause& exit /b 1)
echo [SUCCESS] OpenLoad updated.
pause
