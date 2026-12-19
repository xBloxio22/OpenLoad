$ErrorActionPreference = "Stop"
$Repo = "xBloxio22/OpenLoad"
$Root = (Resolve-Path $PSScriptRoot).Path
$Preserve = @(".git", ".venv", "backups", "downloads", "data", "__pycache__")
$Temp = Join-Path $env:TEMP ("OpenLoad-update-" + [guid]::NewGuid().ToString("N"))
$BackupDir = Join-Path $Root "backups"
function Stop-Update($Message) { Write-Host "[UPDATE] $Message" -ForegroundColor Red; exit 1 }
try {
    Write-Host "[UPDATE] Checking GitHub..."
    $headers = @{ "User-Agent" = "OpenLoad-Updater"; "Accept" = "application/vnd.github+json" }
    $branch = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/branches/main" -Headers $headers -TimeoutSec 20
    $latest = $branch.commit.sha
    if (-not $latest) { Stop-Update "GitHub did not return the latest commit." }

    $isGit = Test-Path (Join-Path $Root ".git")
    if ($isGit) {
        $git = Get-Command git -ErrorAction SilentlyContinue
        if (-not $git) { Stop-Update "Git is missing. Install Git for Windows, or use the ZIP installation." }
        $status = & git -C $Root status --porcelain
        if ($LASTEXITCODE -ne 0) { Stop-Update "Could not inspect the Git working tree." }
        if ($status) { Stop-Update "Local source changes detected. Commit or back them up before updating." }
        $current = (& git -C $Root rev-parse HEAD).Trim()
        if ($current -eq $latest) { Write-Host "[UPDATE] Already up to date."; exit 0 }
    } else {
        $marker = Join-Path $Root ".openload.commit"
        $current = if (Test-Path $marker) { (Get-Content $marker -Raw).Trim() } else { "" }
        if ($current -eq $latest) { Write-Host "[UPDATE] Already up to date."; exit 0 }
    }

    if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir | Out-Null }
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $backup = Join-Path $BackupDir "OpenLoad-$stamp.zip"
    $backupItems = Get-ChildItem -LiteralPath $Root -Force | Where-Object { $_.Name -notin $Preserve -and $_.FullName -ne $backup }
    if ($backupItems.Count -gt 0) { Compress-Archive -LiteralPath $backupItems.FullName -DestinationPath $backup -Force }
    Write-Host "[UPDATE] Backup created: $backup"

    if ($isGit) {
        Write-Host "[UPDATE] Updating Git clone..."
        & git -C $Root fetch origin
        if ($LASTEXITCODE -ne 0) { Stop-Update "Git fetch failed. Your backup is safe." }
        & git -C $Root pull --ff-only origin main
        if ($LASTEXITCODE -ne 0) { Stop-Update "Git pull failed. Your backup is safe." }
    } else {
        Write-Host "[UPDATE] Updating ZIP installation (Git is not required)..."
        New-Item -ItemType Directory -Path $Temp | Out-Null
        $archive = Join-Path $Temp "source.zip"
        Invoke-WebRequest -Uri "https://api.github.com/repos/$Repo/zipball/main" -Headers $headers -OutFile $archive -TimeoutSec 90
        Expand-Archive -LiteralPath $archive -DestinationPath $Temp -Force
        $source = Get-ChildItem -LiteralPath $Temp -Directory | Where-Object { $_.Name -ne "source" } | Select-Object -First 1
        if (-not $source) { Stop-Update "Could not find the extracted project folder." }
        $copyArgs = @($source.FullName, $Root, "/E", "/R:2", "/W:2", "/XD", ".git", ".venv", "backups", "downloads", "data", "__pycache__", "/XF", ".openload.commit")
        & robocopy @copyArgs
        if ($LASTEXITCODE -ge 8) { Stop-Update "File copy failed (robocopy code $LASTEXITCODE). Your backup is safe." }
        Set-Content -LiteralPath (Join-Path $Root ".openload.commit") -Value $latest -NoNewline
    }
    Write-Host "[UPDATE] Successfully updated to $($latest.Substring(0,7))." -ForegroundColor Green
    exit 0
} catch {
    Write-Host "[UPDATE] Update failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "[UPDATE] Your existing files and backup have been left in place."
    exit 1
} finally {
    if (Test-Path $Temp) { Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue }
}
